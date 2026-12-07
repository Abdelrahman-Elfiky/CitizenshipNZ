// Generates the CitizenshipNZ launcher icons. Pure Node, no dependencies: node tools/make_icons.js
//
// Source: the official Citizenship NZ kiwi logo (tools/brand-src/kiwi-logo-2048.png, transparent silhouette).
// The logo is used exactly as provided: black bird on a pure white background (no recolouring, gradients or filters).
//
// Outputs
//  - Android adaptive icon layers (108dp canvas, content inside the 66dp safe zone):
//      mipmap-*/ic_launcher_background.png, ic_launcher_foreground.png, ic_launcher_monochrome.png
//      mipmap-anydpi-v26/ic_launcher.xml (+ _round)
//  - Android legacy icons (API < 26): mipmap-*/ic_launcher.png (rounded-square composite)
//  - iOS: every size in AppIcon.appiconset/Contents.json (opaque, full-bleed composite)
const fs = require('fs');
const path = require('path');
const zlib = require('zlib');

const ROOT = path.join(__dirname, '..');

// ---------- PNG writer ----------
const CRC = (() => {
  const t = [];
  for (let n = 0; n < 256; n++) {
    let c = n;
    for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
    t[n] = c >>> 0;
  }
  return t;
})();
const crc32 = (buf) => {
  let c = 0xffffffff;
  for (const b of buf) c = CRC[(c ^ b) & 0xff] ^ (c >>> 8);
  return (c ^ 0xffffffff) >>> 0;
};
function chunk(type, data) {
  const len = Buffer.alloc(4);
  len.writeUInt32BE(data.length);
  const td = Buffer.concat([Buffer.from(type), data]);
  const crc = Buffer.alloc(4);
  crc.writeUInt32BE(crc32(td));
  return Buffer.concat([len, td, crc]);
}
// `opaque` writes RGB with no alpha channel: the App Store rejects iOS icons that have one.
function png(size, rgba, opaque = false) {
  const bpp = opaque ? 3 : 4;
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(size, 0);
  ihdr.writeUInt32BE(size, 4);
  ihdr[8] = 8;
  ihdr[9] = opaque ? 2 : 6;
  const raw = Buffer.alloc((size * bpp + 1) * size);
  for (let y = 0; y < size; y++) {
    raw[y * (size * bpp + 1)] = 0;
    for (let x = 0; x < size; x++) rgba.copy(raw, y * (size * bpp + 1) + 1 + x * bpp, (y * size + x) * 4, (y * size + x) * 4 + bpp);
  }
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ihdr), chunk('IDAT', zlib.deflateSync(raw, { level: 9 })), chunk('IEND', Buffer.alloc(0))]);
}

const mix = (a, b, t) => a.map((v, i) => Math.round(v + (b[i] - v) * t));
const hex = (h) => [parseInt(h.slice(1, 3), 16), parseInt(h.slice(3, 5), 16), parseInt(h.slice(5, 7), 16)];

// ---------- PNG reader (8-bit RGBA, non-interlaced) -> alpha mask of the logo ----------
function readAlpha(file) {
  const buf = fs.readFileSync(file);
  let o = 8, w = 0, h = 0, ct = 6;
  const idat = [];
  while (o < buf.length) {
    const len = buf.readUInt32BE(o), type = buf.toString('ascii', o + 4, o + 8), d = buf.subarray(o + 8, o + 8 + len);
    if (type === 'IHDR') { w = d.readUInt32BE(0); h = d.readUInt32BE(4); ct = d[9]; }
    if (type === 'IDAT') idat.push(d);
    o += 12 + len;
  }
  if (ct !== 6) throw new Error('expected RGBA png');
  const raw = zlib.inflateSync(Buffer.concat(idat)), bpp = 4, stride = w * bpp;
  const out = Buffer.alloc(h * stride);
  for (let y = 0; y < h; y++) {
    const f = raw[y * (stride + 1)];
    for (let x = 0; x < stride; x++) {
      const cur = raw[y * (stride + 1) + 1 + x];
      const L = x >= bpp ? out[y * stride + x - bpp] : 0, U = y ? out[(y - 1) * stride + x] : 0, UL = x >= bpp && y ? out[(y - 1) * stride + x - bpp] : 0;
      let v = cur;
      if (f === 1) v += L; else if (f === 2) v += U; else if (f === 3) v += (L + U) >> 1;
      else if (f === 4) { const p = L + U - UL, pa = Math.abs(p - L), pb = Math.abs(p - U), pc = Math.abs(p - UL); v += pa <= pb && pa <= pc ? L : pb <= pc ? U : UL; }
      out[y * stride + x] = v & 255;
    }
  }
  const alpha = new Uint8Array(w * h);
  for (let i = 0; i < w * h; i++) { const lum = 0.299 * out[i * 4] + 0.587 * out[i * 4 + 1] + 0.114 * out[i * 4 + 2]; alpha[i] = Math.round(out[i * 4 + 3] * (255 - lum) / 255); } // ink: black bird = 1, white eye = 0, transparent = 0
  return { w, h, alpha };
}

// Crop to the logo's bounding box, centre it in a square and box-downsample to N x N.
const N = 768;
const MASK = (() => {
  const { w, h, alpha } = readAlpha(path.join(ROOT, 'tools/brand-src/kiwi-logo-2048.png'));
  let x0 = w, x1 = 0, y0 = h, y1 = 0;
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) if (alpha[y * w + x] > 24) { x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y); }
  const side = Math.max(x1 - x0, y1 - y0) + 1, cx = (x0 + x1) / 2, cy = (y0 + y1) / 2, sx = cx - side / 2, sy = cy - side / 2;
  const m = new Float32Array(N * N), step = side / N;
  for (let j = 0; j < N; j++) for (let i = 0; i < N; i++) {
    let sum = 0, cnt = 0;
    for (let yy = Math.floor(sy + j * step); yy < Math.ceil(sy + (j + 1) * step); yy++) for (let xx = Math.floor(sx + i * step); xx < Math.ceil(sx + (i + 1) * step); xx++) {
      cnt++;
      if (xx >= 0 && yy >= 0 && xx < w && yy < h) sum += alpha[yy * w + xx];
    }
    m[j * N + i] = cnt ? sum / cnt / 255 : 0;
  }
  return m;
})();
function maskAt(u, v) {
  if (u < 0 || v < 0 || u > 1 || v > 1) return 0;
  const x = u * (N - 1), y = v * (N - 1), i = Math.floor(x), j = Math.floor(y), fx = x - i, fy = y - j;
  const g = (a, b) => MASK[Math.min(N - 1, b) * N + Math.min(N - 1, a)];
  return (g(i, j) * (1 - fx) + g(i + 1, j) * fx) * (1 - fy) + (g(i, j + 1) * (1 - fx) + g(i + 1, j + 1) * fx) * fy;
}

const BRAND = hex('#3B5BF6'), NAVY = hex('#0B1B33');
const SILVER_HI = hex('#FFFFFF'), SILVER_LO = hex('#C9D3EA');
// Fit the logo by its smallest enclosing circle, so the whole silhouette sits inside the adaptive-icon safe zone
// (a 66dp circle in the 108dp canvas, radius 0.3056) while being as large as that circle allows.
const ENCLOSE = (() => {
  const pts = [];
  for (let j = 0; j < N; j += 2) for (let i = 0; i < N; i += 2) if (MASK[j * N + i] > 0.5) pts.push([i / (N - 1), j / (N - 1)]);
  let cx = pts.reduce((a, p) => a + p[0], 0) / pts.length, cy = pts.reduce((a, p) => a + p[1], 0) / pts.length;
  for (let it = 1; it <= 4000; it++) {
    let far = pts[0], fd = -1;
    for (const p of pts) { const d = Math.hypot(p[0] - cx, p[1] - cy); if (d > fd) { fd = d; far = p; } }
    cx += (far[0] - cx) / (it + 1);
    cy += (far[1] - cy) / (it + 1);
  }
  let r = 0;
  for (const p of pts) r = Math.max(r, Math.hypot(p[0] - cx, p[1] - cy));
  return { cx, cy, r };
})();
const SAFE_RADIUS = 0.3; // canvas fraction: inside the 33dp safe-zone radius on round masks (do not enlarge)
const K = SAFE_RADIUS / ENCLOSE.r; // canvas units per mask unit at zoom 1

/** [r,g,b,a(0..1)] of the logo layer at a point of the unit square, or null. */
function foreground(px, py) {
  const a = maskAt(ENCLOSE.cx + (px - 0.5) / K, ENCLOSE.cy + (py - 0.5) / K);
  if (a <= 0) return null;
  return [0, 0, 0, a]; // the original logo colour: pure black, unmodified
}

function background() {
  return [255, 255, 255]; // the original logo background: pure white
}

/**
 * mode: 'bg' | 'fg' | 'mono' | 'full'.  zoom enlarges the artwork about the centre (legacy / iOS icons have no adaptive
 * safe-zone). rounded: transparent rounded-square corners (legacy Android only).
 */
function rrDist(px, py, c) {
  const cx = (c.x0 + c.x1) / 2, cy = (c.y0 + c.y1) / 2, hw = (c.x1 - c.x0) / 2, hh = (c.y1 - c.y0) / 2;
  const qx = Math.abs(px - cx) - (hw - c.r), qy = Math.abs(py - cy) - (hh - c.r);
  return Math.hypot(Math.max(qx, 0), Math.max(qy, 0)) + Math.min(Math.max(qx, qy), 0) - c.r;
}
function render(size, mode, { zoom = 1, rounded = false, opaque = false } = {}) {
  const SS = size >= 256 ? 2 : 3;
  const out = Buffer.alloc(size * size * 4);
  for (let y = 0; y < size; y++) {
    for (let x = 0; x < size; x++) {
      let r = 0, g = 0, b = 0, a = 0;
      for (let sy = 0; sy < SS; sy++) {
        for (let sx = 0; sx < SS; sx++) {
          const u = (x + (sx + 0.5) / SS) / size, v = (y + (sy + 0.5) / SS) / size;
          if (rounded && rrDist(u, v, { x0: 0.02, x1: 0.98, y0: 0.02, y1: 0.98, r: 0.2 }) > 0) continue;
          const fu = (u - 0.5) / zoom + 0.5, fv = (v - 0.5) / zoom + 0.5;
          let col = null, al = 1;
          if (mode === 'bg') col = background(u, v);
          else if (mode === 'fg' || mode === 'mono') {
            const f = foreground(fu, fv);
            if (f) { col = mode === 'mono' ? [255, 255, 255] : f; al = f[3]; }
          } else {
            const f = foreground(fu, fv), bg = background(u, v);
            col = f ? mix(bg, f, f[3]) : bg;
          }
          if (!col) continue;
          r += col[0] * al; g += col[1] * al; b += col[2] * al; a += al;
        }
      }
      const n = SS * SS, i = (y * size + x) * 4;
      if (a > 0) {
        out[i] = Math.round(r / a);
        out[i + 1] = Math.round(g / a);
        out[i + 2] = Math.round(b / a);
      }
      out[i + 3] = Math.round((255 * a) / n);
    }
  }
  return png(size, out, opaque);
}

// ---------- Android ----------
const dens = { mdpi: 1, hdpi: 1.5, xhdpi: 2, xxhdpi: 3, xxxhdpi: 4 };
const res = path.join(ROOT, 'android/app/src/main/res');
for (const [d, k] of Object.entries(dens)) {
  const dir = path.join(res, `mipmap-${d}`);
  fs.mkdirSync(dir, { recursive: true });
  const adaptive = Math.round(108 * k), legacy = Math.round(48 * k);
  fs.writeFileSync(path.join(dir, 'ic_launcher_background.png'), render(adaptive, 'bg'));
  fs.writeFileSync(path.join(dir, 'ic_launcher_foreground.png'), render(adaptive, 'fg', { zoom: 1 }));
  fs.writeFileSync(path.join(dir, 'ic_launcher_monochrome.png'), render(adaptive, 'mono', { zoom: 1 }));
  fs.writeFileSync(path.join(dir, 'ic_launcher.png'), render(legacy, 'full', { zoom: 1.5, rounded: true }));
}
const any = path.join(res, 'mipmap-anydpi-v26');
fs.mkdirSync(any, { recursive: true });
const xml = `<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@mipmap/ic_launcher_background"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
    <monochrome android:drawable="@mipmap/ic_launcher_monochrome"/>
</adaptive-icon>
`;
fs.writeFileSync(path.join(any, 'ic_launcher.xml'), xml);
fs.writeFileSync(path.join(any, 'ic_launcher_round.xml'), xml);

// ---------- iOS ----------
const dir = path.join(ROOT, 'ios/Runner/Assets.xcassets/AppIcon.appiconset');
const contents = JSON.parse(fs.readFileSync(path.join(dir, 'Contents.json'), 'utf8'));
const cache = {};
for (const img of contents.images) {
  const px = Math.round(parseFloat(img.size.split('x')[0]) * parseFloat(img.scale));
  cache[px] ??= render(px, 'full', { zoom: 1.5, opaque: true });
  fs.writeFileSync(path.join(dir, img.filename), cache[px]);
}
// preview for docs
fs.mkdirSync(path.join(ROOT, 'docs'), { recursive: true });
fs.writeFileSync(path.join(ROOT, 'docs', 'app_icon_preview.png'), render(512, 'full', { zoom: 1.5, rounded: true }));
console.log('icons written');

// ---------- Website branding (docs/brand): favicon set from the same logo ----------
const brand = path.join(ROOT, 'docs', 'brand');
fs.mkdirSync(brand, { recursive: true });
const f16 = render(16, 'full', { zoom: 1.6, rounded: true }), f32 = render(32, 'full', { zoom: 1.6, rounded: true });
fs.writeFileSync(path.join(brand, 'favicon-32.png'), f32);
fs.writeFileSync(path.join(brand, 'apple-touch-icon-180.png'), render(180, 'full', { zoom: 1.5 }));
fs.writeFileSync(path.join(brand, 'icon-192.png'), render(192, 'full', { zoom: 1.5, rounded: true }));
fs.writeFileSync(path.join(brand, 'icon-512.png'), render(512, 'full', { zoom: 1.5, rounded: true }));
// favicon.ico containing 16 and 32 px PNG images
const icoImgs = [f16, f32], hdr = Buffer.alloc(6 + 16 * icoImgs.length);
hdr.writeUInt16LE(1, 2);
hdr.writeUInt16LE(icoImgs.length, 4);
let off = hdr.length;
icoImgs.forEach((img, i) => {
  const sz = i === 0 ? 16 : 32, e = 6 + 16 * i;
  hdr[e] = sz; hdr[e + 1] = sz; hdr.writeUInt16LE(1, e + 4); hdr.writeUInt16LE(32, e + 6); hdr.writeUInt32LE(img.length, e + 8); hdr.writeUInt32LE(off, e + 12);
  off += img.length;
});
fs.writeFileSync(path.join(brand, 'favicon.ico'), Buffer.concat([hdr, ...icoImgs]));
// SVG favicon: the official logo path, white on the brand gradient
const svgSrc = fs.readFileSync(path.join(brand, 'kiwi-logo.svg'), 'utf8').replace(/<\?xml[^>]*>/, '');
const inner = svgSrc.replace(/<svg[^>]*>/, '').replace('</svg>', '');
fs.writeFileSync(path.join(brand, 'favicon.svg'), `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64"><rect width="64" height="64" rx="14" fill="#fff"/><g transform="translate(0.4 2.7) scale(1.3)">${inner}</g></svg>\n`);
console.log('website branding written to docs/brand');
