---
layout: default
---

{% assign all_photos = site.data.photos %}
{% assign recent_photos = all_photos | slice: 0, 20 %}

<!-- Tags Navigation -->
{% assign raw_tags = "" | split: "" %}
{% for p in all_photos %}
  {% for t in p.tags %}
    {% assign raw_tags = raw_tags | push: t %}
  {% endfor %}
{% endfor %}
{% assign unique_tags = raw_tags | uniq | sort %}

{% if unique_tags.size > 0 %}
<div class="flex flex-wrap items-center gap-x-5 gap-y-2 pb-8 mb-8 border-b border-[#E9E6E1] text-xs tracking-wider">
  <span class="text-[#2C2A29] font-medium">Latest 20</span>
  <span class="text-[#E9E6E1]">|</span>
  {% for tag in unique_tags %}
    {% assign slug = tag | strip | downcase | replace: ' ', '-' %}
    <a href="{{ '/tags/' | append: slug | append: '/' | relative_url }}" class="text-[#847F7A] hover:text-[#2C2A29] transition">
      #{{ tag }}
    </a>
  {% endfor %}
</div>
{% endif %}

<!-- Masonry Gallery (Latest 20) -->
{% include photo_grid.html photos=recent_photos %}

<!-- Monthly Archive Links -->
{% assign year_months = all_photos | map: "year_month" | uniq %}
{% if year_months.size > 0 %}
<section id="archive" class="mt-20 pt-12 border-t border-[#E9E6E1]">
  <h2 class="font-serif-en text-2xl tracking-wide mb-6">Archive</h2>
  <div class="flex flex-wrap gap-3">
    {% for ym in year_months %}
      {% assign count = all_photos | where: "year_month", ym | size %}
      <a href="{{ '/archives/' | append: ym | append: '/' | relative_url }}"
         class="px-4 py-2 border border-[#E9E6E1] text-xs tracking-widest text-[#847F7A] hover:border-[#2C2A29] hover:text-[#2C2A29] transition">
        {{ ym | replace: '-', '.' }} <span class="opacity-60 ml-1">({{ count }})</span>
      </a>
    {% endfor %}
  </div>
</section>
{% endif %}
