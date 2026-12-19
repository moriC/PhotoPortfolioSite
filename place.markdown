---
layout: default
title: Places
permalink: /places/
---

{% assign grouped_places = site.data.places %}

<div class="pb-8 mb-12 border-b border-[#E9E6E1]">
  <p class="text-[11px] uppercase tracking-widest text-[#847F7A]">Browse by Location</p>
  <h1 class="font-serif-en text-3xl tracking-wide mt-1">Places</h1>
</div>

{% if grouped_places.size > 0 %}
<div class="space-y-16">
  {% for group in grouped_places %}
    <section>
      <h2 class="font-serif-jp text-lg font-light tracking-widest text-[#2C2A29] pb-3 mb-6 border-b border-[#E9E6E1]">
        {{ group.prefecture }}
      </h2>
      <div class="grid grid-cols-1 sm:grid-cols-2 md:grid-cols-3 gap-8">
        {% for item in group.cities %}
          {% assign place_photos = site.data.photos | where: "location", item.full_name %}
          {% assign cover = place_photos.first %}

          <a href="{{ '/places/' | append: item.slug | append: '/' | relative_url }}" class="group block">
            <div class="aspect-[3/2] overflow-hidden bg-[#EFEDE9] mb-3">
              {% if cover %}
              <img
                src="{{ cover.thumb | relative_url }}"
                alt="{{ item.full_name | escape }}"
                loading="lazy"
                class="w-full h-full object-cover transition duration-700 ease-out group-hover:scale-[1.03]"
              >
              {% endif %}
            </div>
            <div class="flex items-baseline justify-between text-xs tracking-wider">
              <span class="font-serif-jp text-base font-light text-[#2C2A29] group-hover:opacity-70 transition">{{ item.city }}</span>
              <span class="text-[#847F7A]">{{ place_photos.size }} {% if place_photos.size == 1 %}photo{% else %}photos{% endif %}</span>
            </div>
          </a>
        {% endfor %}
      </div>
    </section>
  {% endfor %}
</div>
{% else %}
<p class="text-sm text-[#847F7A]">No location data yet.</p>
{% endif %}
