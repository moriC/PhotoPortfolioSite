# Photo Portfolio (Jekyll)

[Ruby](https://www.ruby-lang.org/ja/) と静的サイトジェネレータ [Jekyll](https://jekyllrb.com/) で構築した、ミニマルな写真ポートフォリオサイトです。

元画像（JPEG）を配置してスクリプトを実行するだけで、AVIF 画像への変換・EXIF / GPS 情報の抽出・年月別／タグ別／撮影エリア別ページの自動生成・ビルド・`rsync` デプロイまで一気通貫で行えます。

個人情報・サーバー接続情報・写真データ・位置情報キャッシュはすべて Git 管理対象外に分離されているため、そのまま fork して自分のポートフォリオサイトとして利用できます。

## 主な特徴

* **自動画像最適化**：[ImageMagick](https://imagemagick.org/) を使い、元 JPEG からサムネイル（最大 `1000x1000`・quality `75`）とフルサイズ（最大 `2400x2400`・quality `85`）の **AVIF** を生成します（EXIF の向き自動補正・メタデータ除去付き）。

* **EXIF・GPS 自動抽出**：[ExifTool](https://exiftool.org/) で撮影日時・カメラ・焦点距離・絞り・シャッタースピード・ISO・GPS・タグ・タイトルを抽出し、[HeartRails Geo API](https://geoapi.heartrails.com/)（逆ジオコーディング）で都道府県・市区町村を自動取得します（結果は `_data/geo_cache.json` にキャッシュ）。

* **自動ページ生成**：年月別アーカイブ（`/archives/YYYY-MM/`）、タグ別ページ（`/tags/<slug>/`）、撮影エリア別ページ（`/places/<slug>/`）を自動生成・更新します。

* **ギャラリー UI**：[Tailwind CSS](https://tailwindcss.com/)（CDN）によるMasonry Grid、LightBox、LFI Gallery Selection 専用ページ、About ページ（プロフィール・機材・SNS アイコン付きリンク）を備えています。

* **設定・データの安全な分離**：公開用設定（`_config.yml`）とローカル設定（`_config.local.yml`）、デプロイ設定（`.env.deploy`）を分離。`_plugins/load_local_config.rb` により、`bundle exec jekyll server` を引数なしで実行しても `_config.local.yml` が自動で読み込まれます。

## 動作環境・必要なツール

* **[Ruby](https://www.ruby-lang.org/ja/)** / **[Bundler](https://bundler.io/)**

* **[Jekyll](https://jekyllrb.com/)** `~> 4.4.1`（`Gemfile` で管理）

* **[ImageMagick](https://imagemagick.org/)**（`magick` コマンド / AVIF 出力に対応していること）

* **[ExifTool](https://exiftool.org/)**（`exiftool` コマンド）

* **rsync** / **ssh**（サーバーへデプロイする場合）

## インストール・セットアップ

### 1. リポジトリを取得して依存関係をインストール

```bash
git clone https://github.com/<your-username>/<your-repo>.git
cd <your-repo>
bundle install
```

### 2. ローカル設定ファイルを作成

サンプルファイルをコピーして、自分の環境に合わせて編集します。

**以下のコピー先ファイルは `.gitignore` 対象のため Git 管理外です。**

```bash
cp _config.local.yml.example _config.local.yml
cp .env.deploy.example .env.deploy
```

### 3. 作業ディレクトリを作成（任意）

スクリプト実行時に自動で作成されますが、事前に用意する場合は以下を実行します。

```bash
mkdir -p source_photos assets/images/thumbs assets/images/full _data archives places tags
```

## サイトの設定方法

### `_config.local.yml`（サイト情報・About・SNS・計測タグ）

`_config.yml` のデフォルト値をローカル環境で上書きします。

| キー | 説明 |
| :--- | :--- |
| `title` | サイトタイトル（ヘッダー・OGP に表示） |
| `email` | 連絡先メールアドレス（必要に応じて設定） |
| `description` | サイトの説明文（`<meta name="description">` / OGP） |
| `url` | 本番サイトの URL（例: `https://example.com`） |
| `cloudflare_beacon_token` | Cloudflare Web Analytics のトークン（空文字なら非表示） |
| `google_analytics` | GA4 の測定 ID（例: `G-XXXXXXXXXX`。空文字なら非表示） |
| `about.bio` | About ページのプロフィール文（改行は `<br>` に変換） |
| `about.gear` | About ページに表示する機材リスト（配列） |
| `social.*` | Instagram / X / GitHub / LFI / Facebook / Threads / YouTube / Bluesky / note のフル URL（空文字は非表示） |
| `social_extra` | 上記以外のカスタムリンク（`label` と `url` の配列） |

> `_config.yml` / `_config.local.yml` を変更した際は、起動中の `jekyll server` を再起動してください。

### `.env.deploy`（デプロイ先・SSH 設定）

`scripts/deploy.sh` が読み込む接続情報です。

```bash
REMOTE_DEST="user@example.com:~/public_html/"
SSH_CMD="ssh -p 22"
```

### `_data/place_slugs.yml`（撮影エリアの英語slug辞書）

47 都道府県と東京 23 区は自動変換されます。それ以外の市区町村は、写真処理時に `_data/place_slugs.yml` へ未設定キーが追記されるので、ローマ字（市区町村のみ）を記入してスクリプトを再実行してください。

```yaml
"神奈川県 鎌倉市": "kamakura"   # -> /places/kanagawa-kamakura/
"茨城県 鹿嶋市": "kashima"      # -> /places/ibaraki-kashima/
```

## 使い方（コマンド一覧）

### ローカル確認・ビルド

```bash
# ローカル開発サーバーを起動（_config.local.yml を自動で重ね読み）
bundle exec jekyll server

# Rakefile 経由での起動・本番ビルド
bundle exec rake server
bundle exec rake build
```

### 写真の追加・差し替え・削除・初期化

```bash
# 1. source_photos/ に JPEG を置いてから処理を実行
#    （AVIF変換・EXIF/GPS抽出・ページ生成。完了後、元のJPEGは自動削除されます）
bundle exec ruby scripts/process_photos.rb

# 2. 既存写真の差し替え（同じIDのJPEGを指定）
bundle exec ruby scripts/replace_photo.rb /path/to/L1099999.jpg
#    別名ファイルで差し替える場合（--delete を付けると元JPEGも削除）
bundle exec ruby scripts/replace_photo.rb L1099999 /path/to/new.jpg --delete

# 3. 写真の削除（--force で確認プロンプトをスキップ）
bundle exec ruby scripts/delete_photo.rb L1099999
bundle exec ruby scripts/delete_photo.rb L1099999 L2099999 --force

# 4. 変換済み画像・生成ページ・photos.yml / places.yml を初期化
#    （source_photos/・geo_cache.json・place_slugs.yml は保持）
bundle exec ruby scripts/reset_photos.rb
```

### デプロイ

```bash
# 事前確認（テスト実行・本番ビルド・rsync のドライラン。写真処理はスキップ）
scripts/deploy.sh --dry-run

# 本番デプロイ（テスト → 写真処理 → 本番ビルド → rsync 同期）
scripts/deploy.sh
```

`scripts/deploy.sh` は以下の安全ガードを備えています。

* `.env.deploy` / `_config.local.yml` が存在しない場合は中止
* `_site/index.html` が生成されていない場合は同期を中止（全削除事故の防止）
* `_site/` に `.env.deploy` や `_config.local.yml` が混入している場合は中止
* サーバー直下の `/.htaccess`・`/.well-known/`・`/cgi-bin/` は `--delete` 対象から保護

### テスト・コード品質・リポジトリ監査

```bash
# Minitest を実行
bundle exec rake test

# リポジトリ内の整合性・孤立画像・_site/ 混入・未追跡ファイルを読み取り専用で確認
bundle exec ruby scripts/audit_repo.rb

# RuboCop（導入済みの場合）
bundle exec rubocop
```

## フォルダ構成

```text
.
├── _config.yml                  # 公開用の Jekyll 基本設定（実値は書かない）
├── _config.local.yml.example    # ローカル設定のひな形（コピーして _config.local.yml を作成）
├── .env.deploy.example          # デプロイ設定のひな形（コピーして .env.deploy を作成）
├── _includes/                   # 共通パーツ（OGP・解析タグ・グリッド・ライトボックス）
├── _layouts/                    # レイアウト（default / archive / place / tag）
├── _plugins/
│   └── load_local_config.rb     # _config.local.yml を自動マージするプラグイン
├── _data/                       # 自動生成データ・キャッシュ（Git管理外）
│   ├── photos.yml
│   ├── places.yml
│   ├── place_slugs.yml
│   └── geo_cache.json
├── assets/images/               # 変換済み AVIF（Git管理外）
│   ├── thumbs/
│   └── full/
├── source_photos/               # 処理前の元 JPEG 置き場（Git管理外）
├── archives/                    # 自動生成される年月別ページ（Git管理外）
├── places/                      # 自動生成される撮影エリア別ページ（Git管理外）
├── tags/                        # 自動生成されるタグ別ページ（Git管理外）
├── scripts/
│   ├── process_photos.rb        # JPEG→AVIF変換・EXIF/GPS抽出・ページ生成
│   ├── replace_photo.rb         # 既存写真の差し替え
│   ├── delete_photo.rb          # 写真と関連データの削除
│   ├── reset_photos.rb          # 生成物とメタデータの初期化
│   ├── audit_repo.rb            # リポジトリ監査スクリプト（読み取り専用）
│   ├── deploy.sh                # テスト・ビルド・rsync デプロイ
│   └── lib/                     # 共通ライブラリ（page_generator / photo_store / place_helper）
├── test/                        # Minitest テスト群
├── index.markdown               # トップページ（最新20枚・タグ・アーカイブリンク）
├── archive.markdown             # 年月別アーカイブ一覧
├── place.markdown               # 撮影エリア別一覧
├── selection.markdown           # LFI Gallery Selection ページ
├── about.markdown               # About ページ（プロフィール・機材・SNSアイコン）
├── 404.html                     # 404 ページ
├── Gemfile                      # Ruby 依存パッケージ
├── Rakefile                     # test / server / build タスク
└── .rubocop.yml                 # RuboCop 設定
```

## Fork して使う場合の注意点

1. **個人データ・接続情報をコミットしない**

   `.env.deploy`・`_config.local.yml`・`source_photos/`・`assets/images/`・`_data/` 内のデータ・`archives/`・`places/`・`tags/` は `.gitignore` で除外されています。初回 push 前には `git add -n .` で登録対象を確認し、必要であれば GitHub の **Secret scanning / Push protection** を有効にしてください。

2. **GitHub Pages 標準ビルドでの制約**

   このリポジトリは WEBサーバ などへの `rsync` デプロイを前提としており、`_plugins/load_local_config.rb` を使用しています。GitHub Pages の標準ビルド（Safe モード）ではカスタムプラグインが無効になるため、GitHub Actions 等で自前ビルドするか、`--config _config.yml,_config.local.yml` を明示してビルドしてください。

3. **逆ジオコーディングの仕様**

   `process_photos.rb` / `replace_photo.rb` は日本の都道府県・市区町村取得に [HeartRails Geo API](https://geoapi.heartrails.com/) を使用しています（海外の位置情報は取得できないため、必要に応じて `_data/photos.yml` で手動編集するかスクリプトを差し替えてください）。

4. **元 JPEG の自動削除に注意**

   `scripts/process_photos.rb` は `DELETE_SOURCE = true` の設定により、**正常に処理が完了すると `source_photos/` 内の元 JPEG を自動削除**します。元ファイルを残したい場合はバックアップを取ってから実行するか、同定数を `false` に変更してください。

5. **サーバー固有ファイルの保護**

   `scripts/deploy.sh` は `rsync --delete` を使用します。サーバー直下に消したくないファイルやディレクトリがある場合は、`RSYNC_OPTS` の `--exclude` に追加し、必ず先に `scripts/deploy.sh --dry-run` で確認してください。

## ライセンス

このリポジトリのソースコードは [MIT License](./LICENSE) の下で公開されています。

> ※ 写真データ（本リポジトリには含まれません）はライセンスの対象外であり、無断転載・再配布を禁じます。
