---
layout: default
title: About
permalink: /about/
---

{% assign about_bio = site.about.bio | default: "" | strip %}
{% assign about_gear = site.about.gear %}

{% capture social_links_html %}
  {% assign url = site.social.instagram | default: "" | strip %}
  {% if url != "" %}
    <li>
      <a href="{{ url | escape }}" class="group inline-flex items-center gap-2" target="_blank" rel="noopener noreferrer">
        <svg class="w-4 h-4 shrink-0" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
          <rect x="2" y="2" width="20" height="20" rx="5" ry="5"></rect>
          <circle cx="12" cy="12" r="4"></circle>
          <circle cx="17.5" cy="6.5" r="0.8" fill="currentColor" stroke="none"></circle>
        </svg>
        <span class="group-hover:underline">Instagram</span>
      </a>
    </li>
  {% endif %}
  {% assign url = site.social.x | default: "" | strip %}
  {% if url != "" %}
    <li>
      <a href="{{ url | escape }}" class="group inline-flex items-center gap-2" target="_blank" rel="noopener noreferrer">
        <svg class="w-4 h-4 shrink-0" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">
          <path d="M18.244 2.25h3.308l-7.227 8.26 8.502 11.24H16.17l-5.214-6.817L4.99 21.75H1.68l7.73-8.835L1.254 2.25H8.08l4.713 6.231zm-1.161 17.52h1.833L7.084 4.126H5.117z"></path>
        </svg>
        <span class="group-hover:underline">X</span>
      </a>
    </li>
  {% endif %}
  {% assign url = site.social.github | default: "" | strip %}
  {% if url != "" %}
    <li>
      <a href="{{ url | escape }}" class="group inline-flex items-center gap-2" target="_blank" rel="noopener noreferrer">
        <svg class="w-4 h-4 shrink-0" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">
          <path d="M12 .297c-6.63 0-12 5.373-12 12 0 5.303 3.438 9.8 8.205 11.385.6.113.82-.258.82-.577 0-.285-.01-1.04-.015-2.04-3.338.724-4.042-1.61-4.042-1.61C4.422 18.07 3.633 17.7 3.633 17.7c-1.087-.744.084-.729.084-.729 1.205.084 1.838 1.236 1.838 1.236 1.07 1.835 2.809 1.305 3.495.998.108-.776.417-1.305.76-1.605-2.665-.3-5.466-1.332-5.466-5.93 0-1.31.465-2.38 1.235-3.22-.135-.303-.54-1.523.105-3.176 0 0 1.005-.322 3.3 1.23.96-.267 1.98-.399 3-.405 1.02.006 2.04.138 3 .405 2.28-1.552 3.285-1.23 3.285-1.23.645 1.653.24 2.873.12 3.176.765.84 1.23 1.91 1.23 3.22 0 4.61-2.805 5.625-5.475 5.92.42.36.81 1.096.81 2.22 0 1.606-.015 2.896-.015 3.286 0 .315.21.69.825.57C20.565 22.092 24 17.592 24 12.297c0-6.627-5.373-12-12-12"></path>
        </svg>
        <span class="group-hover:underline">GitHub</span>
      </a>
    </li>
  {% endif %}
  {% assign url = site.social.lfi | default: "" | strip %}
  {% if url != "" %}
    <li>
      <a href="{{ url | escape }}" class="group inline-flex items-center gap-2" target="_blank" rel="noopener noreferrer">
        <svg class="w-4 h-4 shrink-0" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
          <path d="M14.5 4h-5L7 7H4a2 2 0 0 0-2 2v9a2 2 0 0 0 2 2h16a2 2 0 0 0 2-2V9a2 2 0 0 0-2-2h-3l-2.5-3z"></path>
          <circle cx="12" cy="13" r="3"></circle>
        </svg>
        <span class="group-hover:underline">LFI Gallery</span>
      </a>
    </li>
  {% endif %}
  {% assign url = site.social.facebook | default: "" | strip %}
  {% if url != "" %}
    <li>
      <a href="{{ url | escape }}" class="group inline-flex items-center gap-2" target="_blank" rel="noopener noreferrer">
        <svg class="w-4 h-4 shrink-0" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">
          <path d="M24 12.073c0-6.627-5.373-12-12-12s-12 5.373-12 12c0 5.99 4.388 10.954 10.125 11.854v-8.385H7.078v-3.47h3.047V9.43c0-3.007 1.792-4.669 4.533-4.669 1.312 0 2.686.235 2.686.235v2.953H15.83c-1.491 0-1.956.925-1.956 1.874v2.25h3.328l-.532 3.47h-2.796v8.385C19.612 23.027 24 18.062 24 12.073z"></path>
        </svg>
        <span class="group-hover:underline">Facebook</span>
      </a>
    </li>
  {% endif %}
  {% assign url = site.social.threads | default: "" | strip %}
  {% if url != "" %}
    <li>
      <a href="{{ url | escape }}" class="group inline-flex items-center gap-2" target="_blank" rel="noopener noreferrer">
        <svg class="w-4 h-4 shrink-0" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
          <circle cx="12" cy="12" r="4"></circle>
          <path d="M16 8v5a3 3 0 0 0 6 0v-1a10 10 0 1 0-4 8"></path>
        </svg>
        <span class="group-hover:underline">Threads</span>
      </a>
    </li>
  {% endif %}
  {% assign url = site.social.youtube | default: "" | strip %}
  {% if url != "" %}
    <li>
      <a href="{{ url | escape }}" class="group inline-flex items-center gap-2" target="_blank" rel="noopener noreferrer">
        <svg class="w-4 h-4 shrink-0" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">
          <path d="M23.498 6.186a3.016 3.016 0 0 0-2.122-2.136C19.505 3.545 12 3.545 12 3.545s-7.505 0-9.377.505A3.017 3.017 0 0 0 .502 6.186C0 8.07 0 12 0 12s0 3.93.502 5.814a3.016 3.016 0 0 0 2.122 2.136c1.871.505 9.376.505 9.376.505s7.505 0 9.377-.505a3.015 3.015 0 0 0 2.122-2.136C24 15.93 24 12 24 12s0-3.93-.502-5.814zM9.545 15.568V8.432L15.818 12l-6.273 3.568z"></path>
        </svg>
        <span class="group-hover:underline">YouTube</span>
      </a>
    </li>
  {% endif %}
  {% assign url = site.social.bluesky | default: "" | strip %}
  {% if url != "" %}
    <li>
      <a href="{{ url | escape }}" class="group inline-flex items-center gap-2" target="_blank" rel="noopener noreferrer">
        <svg class="w-4 h-4 shrink-0" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">
          <path d="M12 10.8c-1.087-2.114-4.046-6.053-6.798-7.995C2.566.944 1.561 1.266.902 1.565.139 1.908 0 3.08 0 3.768c0 .69.378 5.65.624 6.479.815 2.736 3.713 3.66 6.383 3.364.136-.02.275-.039.415-.056-.138.022-.276.04-.415.056-3.912.58-7.387 2.005-2.83 7.078 5.013 5.19 6.87-1.113 7.823-4.308.953 3.195 2.05 9.271 7.733 4.308 4.267-4.308 1.172-6.498-2.74-7.078a8.741 8.741 0 0 1-.415-.056c.14.017.279.036.415.056 2.67.297 5.568-.628 6.383-3.364.246-.828.624-5.79.624-6.478 0-.69-.139-1.861-.902-2.206-.659-.298-1.664-.62-4.3 1.24C16.046 4.748 13.087 8.687 12 10.8Z"></path>
        </svg>
        <span class="group-hover:underline">Bluesky</span>
      </a>
    </li>
  {% endif %}
  {% assign url = site.social.note | default: "" | strip %}
  {% if url != "" %}
    <li>
      <a href="{{ url | escape }}" class="group inline-flex items-center gap-2" target="_blank" rel="noopener noreferrer">
        <svg class="w-4 h-4 shrink-0" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
          <rect x="3" y="3" width="18" height="18" rx="4"></rect>
          <path d="M9 16V8.5m0 2.5a3 3 0 0 1 6 0v5"></path>
        </svg>
        <span class="group-hover:underline">note</span>
      </a>
    </li>
  {% endif %}
  {% for link in site.social_extra %}
    {% assign extra_label = link.label | default: "" | strip %}
    {% assign extra_url = link.url | default: "" | strip %}
    {% if extra_label != "" and extra_url != "" %}
      <li>
        <a href="{{ extra_url | escape }}" class="group inline-flex items-center gap-2" target="_blank" rel="noopener noreferrer">
          <svg class="w-4 h-4 shrink-0" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
            <circle cx="12" cy="12" r="9"></circle>
            <path d="M3 12h18"></path>
            <path d="M12 3a14 14 0 0 1 0 18"></path>
            <path d="M12 3a14 14 0 0 0 0 18"></path>
          </svg>
          <span class="group-hover:underline">{{ extra_label | escape }}</span>
        </a>
      </li>
    {% endif %}
  {% endfor %}
{% endcapture %}
{% assign social_links_html = social_links_html | strip %}

{% assign has_gear = false %}
{% if about_gear and about_gear.size > 0 %}
  {% assign has_gear = true %}
{% endif %}

<section class="max-w-2xl mx-auto py-12 space-y-12">
  <div class="space-y-4">
    <h1 class="font-serif-en text-3xl tracking-wide">About</h1>
    {% if about_bio != "" %}
    <div class="font-serif-jp text-sm leading-8 text-[#57534E] [&_a]:underline [&_a]:underline-offset-4 [&_a]:decoration-[#D6D1C9] [&_a]:transition [&_a:hover]:text-[#2C2A29] [&_a:hover]:decoration-[#2C2A29]">
      {{ about_bio | newline_to_br | markdownify }}
    </div>
    {% endif %}
  </div>

  {% if has_gear or social_links_html != "" %}
  <div class="pt-8 border-t border-[#E9E6E1] grid grid-cols-1 sm:grid-cols-2 gap-8 text-xs tracking-wider">
    {% if has_gear %}
    <div class="space-y-2">
      <h2 class="uppercase text-[#847F7A] mb-3">Gear</h2>
      {% for item in about_gear %}
      <p>{{ item | escape }}</p>
      {% endfor %}
    </div>
    {% endif %}

    {% if social_links_html != "" %}
    <div class="space-y-2">
      <h2 class="uppercase text-[#847F7A] mb-3">Links</h2>
      <ul class="space-y-2.5">
        {{ social_links_html }}
      </ul>
    </div>
    {% endif %}
  </div>
  {% endif %}
</section>
