// Shared helpers for the showcase pages.
//   field(el, opts)   fills el with wallpaper shapes (seeded, so every render is the same)
//   inlineLogo(el)    puts ../logo/voidline-logo.svg inline, so its layers can be animated
//   window.seek(t)    shows moment t (seconds) of every CSS animation on the page
// The page sets window.sceneReady = true once fonts, images and the logo are in.
const COLOURS = ["var(--violet)", "var(--lilac)", "var(--pink)", "var(--teal)", "var(--gold)"];
const SHAPES = ["cookie9", "cookie4", "clover", "sunny", "cookie6", "gem", "circle", "burst", "diamond"];

function rng(seed) {
  return () => {
    seed = (seed * 1664525 + 1013904223) >>> 0;
    return seed / 4294967296;
  };
}

// A grid of shapes like the "Tiles" wallpaper: denser and bigger towards `towards`
// (0 = left, 1 = right). Each shape gets --d, its distance from `from` (0..1), for staggering.
function field(el, { w, h, pitch = 80, seed = 7, towards = 1, density = .9, from = [1, .5], size = [14, 46] }) {
  const r = rng(seed);
  for (let y = pitch / 2; y < h; y += pitch) {
    for (let x = pitch / 2; x < w; x += pitch) {
      const u = x / w;
      const bias = towards === 1 ? u : towards === 0 ? 1 - u : 1;
      const p = Math.pow(bias, 1.6) * density;
      if (r() > p) continue;
      const i = document.createElement("i");
      const s = size[0] + (size[1] - size[0]) * (.35 + .65 * bias) * r();
      const dx = x / w - from[0], dy = y / h - from[1];
      i.style.cssText = `left:${x}px;top:${y}px;--s:${s.toFixed(0)}px;--c:${COLOURS[Math.floor(r() * COLOURS.length)]};` +
        `--shape:var(--shape-${SHAPES[Math.floor(r() * SHAPES.length)]});--o:${(.35 + .55 * r() * (.4 + .6 * bias)).toFixed(2)};` +
        `--d:${Math.min(1, Math.hypot(dx, dy) / 1.2).toFixed(3)};--r:${Math.floor(r() * 4) * 90 + 45}deg;--k:${r().toFixed(3)}`;
      el.appendChild(i);
    }
  }
}

function inlineLogo(el) {
  return new Promise((res, rej) => {
    const x = new XMLHttpRequest();
    x.open("GET", "../logo/voidline-logo.svg");
    x.onload = () => {
      el.innerHTML = x.responseText.replace(/<\?xml[^>]*>/, "").replace(/<!--[\s\S]*?-->/g, "");

      for (const e of el.querySelectorAll("#orbit-back ellipse, #orbit-front ellipse")) e.setAttribute("pathLength", "1");
      res();
    };
    x.onerror = rej;
    x.send();
  });
}

window.seek = (t) => {
  for (const a of document.getAnimations()) {
    a.pause();
    a.currentTime = t * 1000;
  }
};

async function ready(...waits) {
  await Promise.all([document.fonts.ready, ...waits,
    ...[...document.images].map((im) => im.decode().catch(() => {}))]);
  window.seek(Number(new URLSearchParams(location.search).get("t") ?? 0));
  window.sceneReady = true;
}

window.Scene = { field, inlineLogo, ready };
