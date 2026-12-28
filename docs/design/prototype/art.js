'use strict';
/* Placeholder covers, only here to try out the layout. The real drawings, with far more variants, come later.
   Only the title decides how a cover looks.
   Nothing is loaded, nothing is stored, and the same title always looks the same. */
const hash = s => { let h = 2166136261; for (const c of s) { h ^= c.codePointAt(0); h = Math.imul(h, 16777619); } return h >>> 0; };
const rng = seed => { for (let k = 0; k < 5; k++) seed = (Math.imul(seed ^ (seed >>> 13), 1664525) + 1013904223) >>> 0; return () => (seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0) / 4294967296; };
const GEN = {
  'Krimi': [[226, 52, 21], [44, 98, 64], [8, 78, 58], [228, 60, 10], 'blinds'],
  'Drama': [[338, 50, 27], [14, 90, 70], [28, 88, 86], [336, 54, 12], 'halves'],
  'Komödie': [[43, 96, 57], [6, 84, 58], [46, 100, 92], [20, 72, 14], 'dots'],
  'Thriller': [[178, 62, 17], [356, 78, 62], [168, 44, 76], [182, 70, 7], 'tunnel'],
  'Science-Fiction': [[256, 54, 31], [190, 92, 72], [328, 92, 70], [252, 62, 12], 'orbit'],
  'Familie': [[156, 64, 31], [44, 98, 68], [350, 84, 74], [160, 72, 10], 'tiles'],
  'Dokumentation': [[204, 40, 80], [212, 56, 28], [12, 74, 60], [212, 50, 14], 'contour'],
  'Abenteuer': [[194, 80, 29], [30, 96, 68], [40, 88, 88], [200, 80, 10], 'peaks'],
  'Animation': [[14, 96, 67], [52, 98, 66], [250, 60, 46], [256, 54, 14], 'blobs'],
  'Winter': [[204, 72, 87], [210, 58, 42], [0, 0, 100], [212, 58, 15], 'crystal'],
  '': [[24, 46, 34], [36, 88, 68], [14, 74, 56], [22, 50, 9], 'waves'],
};
const KIND = Object.keys(GEN), genre = i => KIND[hash(i.title + '#') % KIND.length];
const pals = new Map();
function pal(i) {
  const key = genre(i) + '|' + i.title;
  if (!pals.has(key)) {
    const g = GEN[genre(i)], h0 = hash(i.title + 'x'), j = (h0 % 41) - 20, c = ([h, s, l], d = 0) => `hsl(${h + j} ${s}% ${Math.max(0, Math.min(100, l + d))}%)`;
    const light = g[0][2] > 50;
    pals.set(key, { bg: c(g[0]), a: c(g[1]), b: c(g[2]), d: c(g[3]), ink: light ? c(g[3]) : '#fff', on: g[1][2] > 50 ? c(g[3]) : '#fff', light, hi: g[1][2] > 50 ? c(g[1]) : c(g[0], 4), m: Object.keys(MOTIF)[(h0 >>> 8) % 11], flip: (h0 >>> 16) % 2 });
  }
  return pals.get(key);
}
const n1 = v => Math.round(v * 10) / 10;
const MOTIF = {
  blinds(r, p, W, H) {
    const m = Math.min(W, H), R = m * (.32 + r() * .1), x = W * (.36 + r() * .3), y = H * (.36 + r() * .1);
    let s = `<path d="M${n1(x - R * .35)} ${n1(y)}L${n1(x - R * 1.7)} ${H}H${n1(x + R * 1.5)}L${n1(x + R * .35)} ${n1(y)}Z" fill="${p.b}" opacity=".85"/><circle cx="${n1(x)}" cy="${n1(y)}" r="${n1(R)}" fill="${p.a}"/>`;
    for (let k = 0, b = y - R * .7; b < H; k++, b += m * .085) s += `<rect y="${n1(b)}" width="${W}" height="${n1(m * (.008 + k * .0055))}" fill="${p.bg}"/>`;
    return s;
  },
  halves(r, p, W, H) {
    const m = Math.min(W, H), R = m * .4, x = W / 2 + (r() - .5) * W * .16, y = H * .42, d = m * (.12 + r() * .22) * (r() > .5 ? 1 : -1), t = Math.round(r() * 4) * 45;
    const half = (dy, f, a) => `<path d="M${n1(x)} ${n1(y + dy - R)}A${n1(R)} ${n1(R)} 0 0 ${a} ${n1(x)} ${n1(y + dy + R)}Z" fill="${f}"/>`;
    return `<g transform="rotate(${t} ${n1(x)} ${n1(y)})">${half(-d / 2, p.a, 0)}${half(d / 2, p.b, 1)}</g><circle cx="${n1(x + R * .5)}" cy="${n1(y + R * .1)}" r="${n1(m * .055)}" fill="${p.d}"/>`;
  },
  dots(r, p, W, H) {
    const q = Math.min(W, H) / 5, nx = Math.ceil(W / q), ny = Math.ceil(H / q), bx = 1 + Math.floor(r() * (nx - 2)), by = 1 + Math.floor(r() * (ny - 3)); let s = '';
    for (let y = 0; y < ny; y++) for (let x = 0; x < nx; x++) s += `<circle cx="${n1((x + .5) * q)}" cy="${n1((y + .5) * q)}" r="${n1(q * (.1 + .24 * Math.abs(Math.sin(x * .9 + y * .55 + bx))))}" fill="${p.d}"/>`;
    return s + `<circle cx="${n1((bx + .5) * q)}" cy="${n1((by + .5) * q)}" r="${n1(q * 1.25)}" fill="${p.a}"/><circle cx="${n1((bx + 1.6) * q)}" cy="${n1((by + 1.7) * q)}" r="${n1(q * .55)}" fill="${p.b}"/>`;
  },
  tunnel(r, p, W, H) {
    const m = Math.max(W, H), x = W * (.4 + r() * .2), y = H * (.38 + r() * .14), t = 7 + r() * 9; let s = '';
    for (let k = 0; k < 11; k++) { const q = m * 1.25 * Math.pow(.76, k); s += `<rect x="${n1(x - q / 2)}" y="${n1(y - q / 2)}" width="${n1(q)}" height="${n1(q)}" fill="${k === 10 ? p.a : k % 2 ? p.bg : p.d}" transform="rotate(${n1(k * t)} ${n1(x)} ${n1(y)})"/>`; }
    return s + `<path d="M${n1(x)} ${n1(y)}L${n1(W * .1)} ${H}H${n1(W * .32)}Z" fill="${p.a}" opacity=".9"/>`;
  },
  orbit(r, p, W, H) {
    const m = Math.min(W, H), x = W * (.38 + r() * .24), y = H * (.36 + r() * .14), R = m * (.17 + r() * .07), t = -30 + r() * 50; let s = '';
    for (let k = 1; k < 6; k++) { const a = R * (1 + k * .62), b = a * .36, w = r() * 6.28; s += `<ellipse cx="${n1(x)}" cy="${n1(y)}" rx="${n1(a)}" ry="${n1(b)}" fill="none" stroke="${k % 2 ? p.a : p.b}" stroke-width="${n1(m * .008)}" opacity="${n1(1 - k * .12)}"/><circle cx="${n1(x + a * Math.cos(w))}" cy="${n1(y + b * Math.sin(w))}" r="${n1(m * (.012 + r() * .02))}" fill="${p.b}"/>`; }
    for (let k = 0; k < 26; k++) s += `<circle cx="${n1(r() * W)}" cy="${n1(r() * H)}" r="${n1(m * .004)}" fill="#fff" opacity=".7"/>`;
    return `<g transform="rotate(${n1(t)} ${n1(x)} ${n1(y)})">${s}</g><circle cx="${n1(x)}" cy="${n1(y)}" r="${n1(R)}" fill="${p.a}"/><path d="M${n1(x - R)} ${n1(y)}A${n1(R)} ${n1(R)} 0 0 0 ${n1(x + R)} ${n1(y)}A${n1(R * 1.2)} ${n1(R * .5)} 0 0 1 ${n1(x - R)} ${n1(y)}Z" fill="${p.b}"/>`;
  },
  tiles(r, p, W, H) {
    const q = Math.min(W, H) / 4, c = [p.a, p.b, p.d, '#fff']; let s = '';
    for (let y = 0; y * q < H; y++) for (let x = 0; x * q < W; x++) {
      if (r() < .16) continue;
      const k = Math.floor(r() * 4), X = n1(x * q), Y = n1(y * q), Q = n1(q);
      s += `<path d="M0 0H${Q}A${Q} ${Q} 0 0 1 0 ${Q}Z" fill="${c[Math.floor(r() * 3.3)]}" transform="translate(${X} ${Y}) rotate(${k * 90} ${n1(q / 2)} ${n1(q / 2)})"/>`;
    }
    return s;
  },
  contour(r, p, W, H) {
    const a = r() * 6, b = r() * 6, m = Math.min(W, H); let s = `<circle cx="${n1(W * (.3 + r() * .4))}" cy="${n1(H * .3)}" r="${n1(m * .17)}" fill="${p.b}"/>`;
    for (let k = 0; k < 17; k++) { const y0 = H * (.2 + k * .055); let d = ''; for (let x = 0; x <= 24; x++) { const t = x / 24, y = y0 - m * .15 * Math.exp(-Math.pow((t - .5 - .2 * Math.sin(a)) * 3, 2)) * (1.4 + Math.sin(t * 9 + a + k * .28)) - m * .02 * Math.sin(t * 14 + b + k * .5); d += `${x ? 'L' : 'M'}${n1(t * W)} ${n1(y)}`; } s += `<path d="${d}L${W} ${H}H0Z" fill="${p.bg}" stroke="${p.a}" stroke-width="${n1(m * .009)}"/>`; }
    return s;
  },
  peaks(r, p, W, H) {
    const m = Math.min(W, H); let s = `<circle cx="${n1(W * (.28 + r() * .44))}" cy="${n1(H * (.26 + r() * .08))}" r="${n1(m * (.13 + r() * .07))}" fill="${p.a}"/>`;
    [[.42, p.b, .9], [.56, p.a, .75], [.7, p.d, .55], [.84, p.d, 1]].forEach(([y, f, o], k) => { let d = `M0 ${H}`, x = -W * .1, up = r() > .5; for (let on = true; on;) { on = x < W; d += `L${n1(x)} ${n1(H * (y + (up ? -.1 - r() * .08 : .02 + r() * .05)))}`; up = !up; x += m * (.2 + r() * .22); } s += `<path d="${d}L${W} ${H}Z" fill="${f}" opacity="${o}"/>`; });
    return s;
  },
  blobs(r, p, W, H) {
    const m = Math.min(W, H), x = W * (.42 + r() * .16), y = H * (.46 + r() * .08), R = m * (.33 + r() * .06), g = r() * .4 - .2;
    const eye = dx => `<ellipse cx="${n1(x + dx * R)}" cy="${n1(y - R * .22)}" rx="${n1(R * .17)}" ry="${n1(R * .22)}" fill="#fff"/><circle cx="${n1(x + (dx + g * .3) * R)}" cy="${n1(y - R * .18)}" r="${n1(R * .09)}" fill="${p.d}"/>`;
    return `<circle cx="${n1(W * .1)}" cy="${n1(H * .16)}" r="${n1(m * .22)}" fill="${p.a}"/><circle cx="${n1(W * .92)}" cy="${n1(H * .84)}" r="${n1(m * .32)}" fill="${p.a}"/><path d="M${n1(x - R)} ${n1(y)}a${n1(R)} ${n1(R * 1.05)} 0 0 1 ${n1(R * 2)} 0V${H}H${n1(x - R)}Z" fill="${p.b}"/>${eye(-.3)}${eye(.3)}`;
  },
  crystal(r, p, W, H) {
    const m = Math.min(W, H), x = W * (.4 + r() * .2), y = H * (.38 + r() * .1), R = m * (.34 + r() * .08), b1 = .35 + r() * .15, b2 = .62 + r() * .14, w = n1(m * .018); let s = '';
    for (let k = 0; k < 26; k++) s += `<circle cx="${n1(r() * W)}" cy="${n1(r() * H)}" r="${n1(m * (.006 + r() * .014))}" fill="${p.b}"/>`;
    for (let k = 0; k < 6; k++) s += `<g transform="translate(${n1(x)} ${n1(y)}) rotate(${k * 60})" stroke="${p.a}" stroke-width="${w}" stroke-linecap="round" fill="none"><path d="M0 0V${n1(-R)}M0 ${n1(-R * b1)}l${n1(R * .2)} ${n1(-R * .16)}M0 ${n1(-R * b1)}l${n1(-R * .2)} ${n1(-R * .16)}M0 ${n1(-R * b2)}l${n1(R * .15)} ${n1(-R * .12)}M0 ${n1(-R * b2)}l${n1(-R * .15)} ${n1(-R * .12)}"/></g>`;
    return s;
  },
  waves(r, p, W, H) {
    const a = r() * 6; let s = `<circle cx="${n1(W * .66)}" cy="${n1(H * .24)}" r="${n1(Math.min(W, H) * .14)}" fill="${p.a}"/>`;
    for (let k = 0; k < 7; k++) { let d = ''; for (let x = 0; x <= 16; x++) d += `${x ? 'L' : 'M'}${n1(x / 16 * W)} ${n1(H * (.36 + k * .1) + Math.min(W, H) * .06 * Math.sin(x / 16 * 6 + a + k * .9))}`; s += `<path d="${d}V${H}H0Z" fill="${[p.b, p.a, p.d][k % 3]}" opacity=".92"/>`; }
    return s;
  },
};
const arts = new Map();
function art(i, W = 200, H = 280) {
  const key = `${genre(i)}|${i.title}|${W}x${H}`;
  if (!arts.has(key)) { const p = pal(i); arts.set(key, `<svg class="art" viewBox="0 0 ${W} ${H}" preserveAspectRatio="xMidYMid slice" aria-hidden="true"><rect width="${W}" height="${H}" fill="${p.bg}"/><g${p.flip ? ` transform="matrix(-1 0 0 1 ${W} 0)"` : ''}>${MOTIF[p.m](rng(hash(i.title)), p, W, H)}</g></svg>`); }
  return arts.get(key);
}
const vars = i => { const p = pal(i); return `--bg:${p.bg};--a:${p.a};--b:${p.b};--d:${p.d};--ink:${p.ink};--on:${p.on};--hi:${p.hi}`; };
