// Builds the in-app logo asset from the full-resolution source: node tools/make_logo_asset.js
//   tools/brand-src/kiwi-logo-2048.png (source of truth, not bundled)  ->  assets/brand/kiwi-logo-512.png (bundled)
// The logo is shown at most ~100 dp wide (about 300 px on a 3x screen), so 512 px is sharp everywhere while being a
// fraction of the size of the 2048 px original. The artwork is not altered: a plain box-filter downscale, black bird,
// white eye, transparent background. No recolouring.
const fs = require('fs');
const path = require('path');
const zlib = require('zlib');

const ROOT = path.join(__dirname, '..');
const SRC = path.join(__dirname, 'brand-src', 'kiwi-logo-2048.png');
const DST = path.join(ROOT, 'assets', 'brand', 'kiwi-logo-512.png');
const OUT = 512;

const CRC = (() => {
  const t = [];
  for (let n = 0; n < 256; n++) {
    let c = n;
    for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
    t[n] = c >>> 0;
  }
  return t;
})();
const crc32 = (b) => {
  let c = 0xffffffff;
  for (const x of b) c = CRC[(c ^ x) & 0xff] ^ (c >>> 8);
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
function encode(size, rgba) {
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(size, 0);
  ihdr.writeUInt32BE(size, 4);
  ihdr[8] = 8;
  ihdr[9] = 6;
  const raw = Buffer.alloc((size * 4 + 1) * size);
  for (let y = 0; y < size; y++) {
    raw[y * (size * 4 + 1)] = 0;
    rgba.copy(raw, y * (size * 4 + 1) + 1, y * size * 4, (y + 1) * size * 4);
  }
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ihdr), chunk('IDAT', zlib.deflateSync(raw, { level: 9 })), chunk('IEND', Buffer.alloc(0))]);
}
function decode(file) {
  const buf = fs.readFileSync(file);
  let o = 8, w = 0, h = 0;
  const idat = [];
  while (o < buf.length) {
    const len = buf.readUInt32BE(o), type = buf.toString('ascii', o + 4, o + 8), d = buf.subarray(o + 8, o + 8 + len);
    if (type === 'IHDR') { w = d.readUInt32BE(0); h = d.readUInt32BE(4); }
    if (type === 'IDAT') idat.push(d);
    o += 12 + len;
  }
  const raw = zlib.inflateSync(Buffer.concat(idat)), bpp = 4, stride = w * bpp, out = Buffer.alloc(h * stride);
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
  return { w, h, px: out };
}

const { w, h, px } = decode(SRC);
if (w !== h) throw new Error('expected a square source');
function downscale(OUT) {
  const k = w / OUT, out = Buffer.alloc(OUT * OUT * 4);
for (let y = 0; y < OUT; y++) {
  for (let x = 0; x < OUT; x++) {
    let r = 0, g = 0, b = 0, a = 0, n = 0;
    for (let yy = Math.floor(y * k); yy < Math.floor((y + 1) * k); yy++) {
      for (let xx = Math.floor(x * k); xx < Math.floor((x + 1) * k); xx++) {
        const i = (yy * w + xx) * 4, al = px[i + 3];
        r += px[i] * al; g += px[i + 1] * al; b += px[i + 2] * al; a += al; n++;
      }
    }
    const o = (y * OUT + x) * 4;
    if (a > 0) { out[o] = Math.round(r / a); out[o + 1] = Math.round(g / a); out[o + 2] = Math.round(b / a); }
    out[o + 3] = Math.round(a / n);
  }
}
  return encode(OUT, out);
}

fs.writeFileSync(DST, downscale(OUT));
console.log('wrote', path.relative(ROOT, DST), fs.statSync(DST).size, 'bytes');
// Android widget copy: shown at about 22-28 dp, so 192 px is plenty (and it keeps the widget resource small)
const WIDGET = path.join(ROOT, 'android', 'app', 'src', 'main', 'res', 'drawable-nodpi', 'widget_kiwi.png');
fs.writeFileSync(WIDGET, downscale(192));
console.log('wrote', path.relative(ROOT, WIDGET), fs.statSync(WIDGET).size, 'bytes');
