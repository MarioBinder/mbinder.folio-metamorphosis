<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="128" height="128" viewBox="0 0 128 128">
  <title>Metamorphosis</title>
  <defs>
    <linearGradient id="segment-fill" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="segment" d="M68.7 10.2a54 54 0 0 1 39.5 22.8L88.6 46.8a30 30 0 0 0-22-12.7z"/>
  </defs>
  <g fill="url(#segment-fill)">
    <use xlink:href="#segment"/>
    <use xlink:href="#segment" transform="rotate(60 64 64)"/>
    <use xlink:href="#segment" transform="rotate(120 64 64)"/>
    <use xlink:href="#segment" transform="rotate(180 64 64)"/>
    <use xlink:href="#segment" transform="rotate(240 64 64)"/>
    <use xlink:href="#segment" transform="rotate(300 64 64)"/>
  </g>
  <circle cx="64" cy="64" r="13" fill="{{ icon_paper }}"/>
</svg>
