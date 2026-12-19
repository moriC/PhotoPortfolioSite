---
layout: default
title: LFI Selection
permalink: /selection/
---

{% assign selection_photos = site.data.photos | where_exp: "item", "item.lfi_selection != nil and item.lfi_selection != ''" %}

<div class="pb-8 mb-14 border-b border-[#E9E6E1]">
  <p class="text-[11px] uppercase tracking-widest text-[#847F7A]">Leica Fotografie International</p>
  <h1 class="font-serif-en text-3xl tracking-wide mt-1">LFI Gallery Selection</h1>
</div>

{% if selection_photos.size > 0 %}
<div class="max-w-4xl mx-auto space-y-24 pb-8">
  {% for photo in selection_photos %}
  {% assign display_location = photo.location_en | default: photo.location %}
  <article
      class="photo-card group cursor-pointer flex flex-col items-center"
      data-index="{{ forloop.index0 }}"
      data-full="{{ photo.full | relative_url }}"
      data-title="{{ photo.title | escape }}"
      data-date="{{ photo.date_label }}"
      data-exif="{{ photo.exif | escape }}"
      data-location="{{ display_location | escape }}"
      data-selection="Leica LFI Gallery Selection - {{ photo.lfi_selection | escape }}"
      data-lfi-url="{{ photo.lfi_url | escape }}"
      data-tags="{{ photo.tags | join: ',' | escape }}"
      data-place="{{ photo.location | escape }}"
    >
      <!-- Photo Frame -->
      <div class="w-full overflow-hidden bg-[#EFEDE9]">
        <img
          src="{{ photo.full | relative_url }}"
          alt="{{ photo.title | escape }}"
          loading="lazy"
          class="w-full max-h-[75vh] object-contain mx-auto block transition duration-700 ease-out group-hover:scale-[1.01]"
        >
      </div>
  
      <!-- Print-style Caption -->
      <div class="mt-6 text-center space-y-1.5">
        <h2 class="font-serif-en text-2xl tracking-wide text-[#2C2A29]" style="font-variant-numeric: lining-nums;">
          {{ photo.title }}
        </h2>
        {% if photo.lfi_url and photo.lfi_url != "" %}
        <p class="text-xs tracking-wider text-[#57534E]">
          <a
            href="{{ photo.lfi_url }}"
            target="_blank"
            rel="noopener noreferrer"
            onclick="event.stopPropagation();"
            class="inline-flex items-center gap-1 hover:text-[#2C2A29] underline underline-offset-4 decoration-[#D6D1C9] hover:decoration-[#2C2A29] transition"
          >
            <span>Leica LFI Gallery Selection - {{ photo.lfi_selection }}</span>
            <span class="text-[10px]">&#8599;</span>
          </a>
        </p>
        {% else %}
        <p class="text-xs tracking-wider text-[#57534E]">
          Leica LFI Gallery Selection - {{ photo.lfi_selection }}
        </p>
        {% endif %}
        <p class="text-[11px] tracking-wider text-[#847F7A] pt-0.5">
          {{ photo.exif }}
        </p>
        <p class="text-[11px] tracking-wider text-[#847F7A]">
          {% if display_location and display_location != "" %}{{ display_location }} &middot; {% endif %}{{ photo.date_label }}
        </p>
      </div>
  </article>
  {% endfor %}
</div>
{% else %}
<p class="text-sm text-[#847F7A]">No selected works yet.</p>
{% endif %}
