#!/usr/bin/env bash
set -euo pipefail

# どのディレクトリから実行してもプロジェクトルート基準で動かす
cd "$(dirname "$0")/.."

ENV_FILE=".env.deploy"
LOCAL_CONFIG="_config.local.yml"
CONFIG_FILES="_config.yml,${LOCAL_CONFIG}"

DRY_RUN=false
if [[ $# -gt 1 ]]; then
  echo "使い方: $0 [--dry-run | -n]" >&2
  exit 1
fi

case "${1:-}" in
  "")
    ;;
  --dry-run|-n)
    DRY_RUN=true
    echo "=== DRY RUN モード（サーバーへの反映・削除は行いません） ==="
    ;;
  *)
    echo "エラー: 不明なオプションです -> $1" >&2
    echo "使い方: $0 [--dry-run | -n]" >&2
    exit 1
    ;;
esac

if [[ ! -f "$ENV_FILE" ]]; then
  echo "エラー: ${ENV_FILE} が見つかりません。.env.deploy.example をコピーして設定してください。" >&2
  exit 1
fi

if [[ ! -f "$LOCAL_CONFIG" ]]; then
  echo "エラー: ${LOCAL_CONFIG} が見つかりません。_config.local.yml.example をコピーして設定してください。" >&2
  exit 1
fi

# 接続情報・環境変数を読み込み（子プロセスの process_photos.rb にも渡す）
set -a
# shellcheck source=/dev/null
source "$ENV_FILE"
set +a

: "${REMOTE_DEST:?エラー: ${ENV_FILE} で REMOTE_DEST を設定してください}"
: "${SSH_CMD:?エラー: ${ENV_FILE} で SSH_CMD を設定してください}"

echo "0. Running tests..."
bundle exec rake test

if [[ "$DRY_RUN" == false ]]; then
  echo "1. Processing photos & generating pages..."
  bundle exec ruby scripts/process_photos.rb
else
  # テスト実行で source_photos/ の元JPGが処理・削除されないようスキップ
  echo "1. [DRY RUN] Skipped process_photos.rb"
fi

echo "2. Building Jekyll site..."
JEKYLL_ENV=production bundle exec jekyll build --config "$CONFIG_FILES"

# ビルド失敗や空出力の状態で全削除が走るのを防ぐガード
if [[ ! -d "_site" || ! -f "_site/index.html" ]]; then
  echo "エラー: _site/index.html が見つからないため同期を中止しました。" >&2
  exit 1
fi

# ローカル設定ファイルの誤公開を防ぐガード
if [[ -e "_site/${ENV_FILE}" || -e "_site/${LOCAL_CONFIG}" ]]; then
  echo "エラー: _site/ にローカル設定ファイルが含まれています。_config.yml の exclude を確認してください。" >&2
  exit 1
fi

RSYNC_OPTS=(
  -avz
  --delete
  # ルート直下のサーバー固有ファイルを保護（環境に合わせて増減）
  --exclude="/.htaccess"
  --exclude="/.well-known/"
  --exclude="/cgi-bin/"
  -e "$SSH_CMD"
)

if [[ "$DRY_RUN" == true ]]; then
  RSYNC_OPTS+=(--dry-run --itemize-changes)
fi

echo "3. Syncing to web server..."
# _site/ の末尾スラッシュ（/）は必須
rsync "${RSYNC_OPTS[@]}" _site/ "$REMOTE_DEST"

echo "Done!"
