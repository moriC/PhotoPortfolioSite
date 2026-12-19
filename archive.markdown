---
layout: default
title: Archive
permalink: /archives/
---

{% assign all_photos = site.data.photos %}
{% assign year_months = all_photos | map: "year_month" | uniq %}

<div class="pb-8 mb-10 border-b border-[#E9E6E1]">
  <p class="text-[11px] uppercase tracking-widest text-[#847F7A]">Browse by Month</p>
  <h1 class="font-serif-en text-3xl tracking-wide mt-1">Archive</h1>
</div>

{% if year_months.size > 0 %}
<div class="grid grid-cols-1 sm:grid-cols-2 md:grid-cols-3 gap-8">
  {% for ym in year_months %}
    {% assign month_photos = all_photos | where: "year_month", ym %}
    {% assign cover = month_photos.first %}
    <a href="{{ '/archives/' | append: ym | append: '/' | relative_url }}" class="group block">
      <div class="aspect-[3/2] overflow-hidden bg-[#EFEDE9] mb-3">
        {% if cover %}
        <img
          src="{{ cover.thumb | relative_url }}"
          alt="{{ ym | replace: '-', '.' }}"
          loading="lazy"
          class="w-full h-full object-cover transition duration-700 ease-out group-hover:scale-[1.03]"
        >
        {% endif %}
      </div>
      <div class="flex items-baseline justify-between text-xs tracking-widest">
        <span class="font-serif-en text-lg text-[#2C2A29] group-hover:opacity-70 transition" style="font-variant-numeric: lining-nums;">{{ ym | replace: '-', '.' }}</span>
        <span class="text-[#847F7A]">{{ month_photos.size }} {% if month_photos.size == 1 %}photo{% else %}photos{% endif %}</span>
      </div>
    </a>
  {% endfor %}
</div>
{% else %}
<p class="text-sm text-[#847F7A]">No archives yet.</p>
{% endif %}
