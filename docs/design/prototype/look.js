'use strict';
/* The two looks: same shapes, different colours. The values are in look.css. */
const LOOKS = [{ id: 'stunde', name: 'Blaue Stunde', say: 'Nachtblau mit warmem Licht am Horizont.' }, { id: 'violett', name: 'Violette Stunde', say: 'Dämmerviolett mit rosa Schein am Horizont.' }];
const inHash = k => new RegExp('[#&]' + k + '=([a-z0-9]+)').exec(location.hash)?.[1];
const root = document.documentElement, pick = (l, id) => l.find(x => x.id === id) ?? l[0];
let LOOK;
function setLook(id) { LOOK = pick(LOOKS, id); root.dataset.st = LOOK.id; }
setLook(inHash('st'));

/* ---------- colours with a meaning: readable here, and what they would become on a light ground ---------- */
const MEANING = [['--c-new', 'Neu erschienen'], ['--c-bad', 'Fehler, Löschen'], ['--c-fav', 'Favorit'], ['--c-film', 'Film'], ['--c-serie', 'Serie'], ['--c-watching', 'Schaue ich'], ['--c-watchlist', 'Merkliste'], ['--c-awaiting', 'Wartet auf Folgen'], ['--c-paused', 'Pausiert'], ['--c-watched', 'Gesehen'], ['--c-dropped', 'Abgebrochen']];
const rgbOf = c => { const x = document.createElement('canvas').getContext('2d'); x.fillStyle = c; x.fillRect(0, 0, 1, 1); return [...x.getImageData(0, 0, 1, 1).data].slice(0, 3); };
const lum = c => { const [r, g, b] = c.map(v => { v /= 255; return v <= .03928 ? v / 12.92 : ((v + .055) / 1.055) ** 2.4; }); return .2126 * r + .7152 * g + .0722 * b; };
const contrast = (a, b) => { const x = lum(a), y = lum(b); return (Math.max(x, y) + .05) / (Math.min(x, y) + .05); };
// The same hue, darkened until it reaches 4.5 : 1 on a light ground.
function onLight(c, ground = [250, 250, 250]) { let k = 1, d = c; while (contrast(d, ground) < 4.5 && k > 0) { k -= .02; d = c.map(v => Math.round(v * k)); } return d; }
const token = n => getComputedStyle(document.documentElement).getPropertyValue(n).trim();
function coloursHtml() {
  const bg = rgbOf(token('--ground') || token('--bg')), num = v => v.toFixed(1).replace('.', ',') + ' : 1', css = c => `rgb(${c.join(' ')})`;
  return `<h2>Farben mit Bedeutung: ${LOOK.name}</h2><table class="fa"><thead><tr><th>Bedeutung</th><th>auf dunklem Grund</th><th>auf hellem Grund, gleicher Farbton</th></tr></thead><tbody>${MEANING.filter(([k]) => token(k)).map(([k, l]) => { const c = rgbOf(token(k)), h = onLight(c); return `<tr><th>${l}</th><td style="background:${css(bg)};color:${css(c)}"><b>${l}</b> ${num(contrast(c, bg))}</td><td style="background:#fafafa;color:${css(h)}"><b>${l}</b> ${num(contrast(h, [250, 250, 250]))}</td></tr>`; }).join('')}</tbody></table><p>Ab 4,5 : 1 gilt Text als gut lesbar. Das erste Release ist nur dunkel. Die rechte Spalte zeigt, dass die Farben später auch hell funktionieren. Farbe ist nur eine Zugabe: Der Status steht immer auch als Wort in der Liste oder im Seitenblatt.</p>`;
}
