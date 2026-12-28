'use strict';
/* Easier switching between the tabs, and two options that are off at first: the start page "Heute" and covers.
   In the app both options belong to the settings. Loaded before app.js. */
const OPT = { home: /[#&]h=1/.test(location.hash), covers: /[#&]c=1/.test(location.hash) };
const startTab = () => OPT.home ? 'home' : 'watching';
function setOption(v) {
  OPT[v] = !OPT[v];
  if (v !== 'home') return;
  if (OPT.home || S.status === 'home') switchTab(startTab());
}

/* ---------- covers: every drawing becomes one CSS class, so 630 rows stay fast ---------- */
const sheetCss = document.head.appendChild(document.createElement('style')).sheet;
const drawn = new Map();
function cover(i) {
  const key = `${i.title}|${i.type}`;
  if (!drawn.has(key)) {
    const name = 'cv' + drawn.size, svg = (i.type === 'movie' ? art(i, 80, 120) : art(i, 176, 100)).replace('<svg ', '<svg xmlns="http://www.w3.org/2000/svg" ');
    sheetCss.insertRule(`.${name} { background-image: url("data:image/svg+xml,${encodeURIComponent(svg)}"); }`);
    drawn.set(key, name);
  }
  return drawn.get(key);
}
const thumb = i => `<span class="kind cov ${i.type}" title="${i.type === 'movie' ? 'Film' : 'Serie'}"><i class="${cover(i)}"></i></span>`;
// Wherever there is room, a film is a standing poster and a series fills the width like a screen.
const look = i => OPT.covers ? vars(i) : '';
const coverBehind = i => OPT.covers ? `<div class="dbg">${art(i, 420, 220)}</div>` : '';
const bigCover = (i, W, H) => i.type === 'movie' ? `<span class="bk">${art(i, 200, 300)}</span><span class="ps">${art(i, 200, 300)}</span>` : art(i, W, H);

/* ---------- tabs: arrow keys, mouse wheel, swiping, a list where they do not fit, and every tab keeps its place ---------- */
const tabDefs = () => [...(OPT.home ? [['home', 'Heute']] : []), ['all', 'Alle'], ...STATUS.slice(0, 2).map(s => [s.id, s.label]), ['dates', 'Demnächst'], ...STATUS.slice(2).filter(s => s.id !== 'awaiting' || S.kind !== 'movie').map(s => [s.id, s.label])];
const placeOf = v => v + '|' + S.kind;
function switchTab(v) {
  const again = v === S.status, sc = $('.body > .scroll');
  if (!again) S.mem[placeOf(S.status)] = { sel: S.sel, top: sc?.scrollTop ?? 0, sort: S.sort };
  const m = again ? null : S.mem[placeOf(v)];
  S.status = v; S.open = null; S.tl = false; S.sort = m?.sort ?? ''; S.top = m?.top ?? 0;
  first();
  if (m && (v === 'home' ? runs().map(i => i.id) : visible()).includes(m.sel)) S.sel = m.sel; else S.top = 0;
  if (again && sc) sc.scrollTop = 0; // a second click on the same tab goes back to the top
}
const stepTab = d => { const ids = tabDefs().map(([id]) => id), v = ids[ids.indexOf(S.status) + d]; if (v) ACT.status(null, v); };
const tabKeys = () => !S.cap && !S.fin && !S.menu && !S.tl && !(S.w === 'narrow' && S.open);
function tabRow(tabs, tab) {
  const t = tw(), short = l => t === 'wide' ? l : l.replace('Wartet auf Folgen', 'Wartet');
  const bar = `<div class="tabs">${tabs.map(([id, l]) => tab('tab', id, short(l))).join('')}</div>`;
  return t !== 'narrow' ? bar : `<div class="tabrow">${bar}<div class="tmore"><button class="tdown" data-act="tabList" aria-expanded="${S.tl}" title="Alle Tabs zeigen" aria-label="Alle Tabs zeigen">${S.items.some(isNew) ? '<i class="tdot" title="Neu erschienen"></i>' : ''}${ic('down')}</button>${S.tl ? `<div class="tpop">${tabs.map(([id, l]) => tab('tp', id, l)).join('')}</div>` : ''}</div></div>`;
}
let wheelSum = 0, wheelAt = 0;
document.addEventListener('wheel', e => {
  if (!e.target.closest?.('.tabs')) return;
  e.preventDefault();
  if (e.timeStamp - wheelAt < 110) return;
  wheelSum += e.deltaY || e.deltaX;
  if (Math.abs(wheelSum) < 50) return;
  const d = Math.sign(wheelSum); wheelSum = 0; wheelAt = e.timeStamp;
  stepTab(d); render();
}, { passive: false });
let swipe = null;
document.addEventListener('pointerdown', e => { swipe = S.w === 'narrow' && tabKeys() && !S.pal && e.target.closest?.('.body > .scroll') && !e.target.closest('input,select,textarea') ? { x: e.clientX, y: e.clientY } : null; });
document.addEventListener('pointercancel', () => { swipe = null; });
document.addEventListener('pointerup', e => {
  if (!swipe) return;
  const dx = e.clientX - swipe.x, dy = e.clientY - swipe.y; swipe = null;
  if (Math.abs(dx) < 70 || Math.abs(dy) > Math.abs(dx) / 2) return;
  const eat = c => { c.stopPropagation(); c.preventDefault(); }; // the swipe must not open the entry below it
  document.addEventListener('click', eat, { capture: true, once: true });
  setTimeout(() => { document.removeEventListener('click', eat, { capture: true }); stepTab(dx < 0 ? 1 : -1); render(); }, 0);
});

/* ---------- start page ---------- */
const ofKind = i => S.kind === 'all' || i.type === S.kind;
const runs = () => running().filter(ofKind);
const heroId = () => (runs().find(i => i.id === S.sel) ?? runs()[0])?.id ?? null;
const standWords = i => [i.type === 'series' && i.se != null ? `Staffel ${i.se}, Folge ${i.ep}` : '', i.pos != null ? fmtPos(i.pos) : ''].filter(Boolean).join(' · ');
const pool = () => S.items.filter(i => i.status === 'watchlist' && !isSoon(i) && !isNew(i) && ofKind(i)).sort(desc('since'));
const factLine = i => [i.type === 'movie' ? 'Film' : 'Serie', i.year, ...i.tags.slice(0, 3)].filter(Boolean).map(esc).join(' · ');
function home() {
  const hero = item(heroId()), rest = runs().filter(i => i !== hero), nw = byDate(S.items.filter(i => isNew(i) && ofKind(i))).reverse(), soon = byDate(S.items.filter(i => isSoon(i) && ofKind(i)));
  const p = pool(), pick = p[(S.pick * 7 + 3) % (p.length || 1)], small = S.w === 'narrow';
  const more = (n, v, l) => n > 0 ? `<button class="h-more" data-act="status" data-v="${v}">${l}</button>` : '';
  return `<div class="home h-${S.w}">
    <section class="h-hero" ${hero ? `style="${look(hero)}"` : ''}>${hero ? `${OPT.covers ? `<div class="h-art ${hero.type}" data-key="a${hero.id}">${small ? bigCover(hero, 380, 300) : bigCover(hero, 640, 400)}</div>` : ''}<div class="h-tx" data-key="x${hero.id}"><p>${hero.seen ? `Zuletzt ${ago(hero.seen)}` : 'Läuft gerade'}</p><h2><button data-act="open" data-id="${hero.id}" title="Alles zu diesem Titel">${esc(hero.title)}</button></h2>${standWords(hero) ? `<p class="h-st">${standWords(hero)}</p>` : ''}${hero.notes ? `<p class="h-no">${esc(hero.notes)}</p>` : ''}
      <div class="h-bt">${hero.link ? `<button class="btn pri" data-act="copy" data-id="${hero.id}">${ic('copy')}Link kopieren</button>` : ''}${canInc(hero) ? `<button class="btn" data-act="inc" data-id="${hero.id}">Folge +1</button>` : ''}<button class="btn" data-act="next" data-id="${hero.id}">${ic('check')}Fertig gesehen</button></div></div>`
      : `<div class="h-tx"><h2>Gerade läuft nichts</h2><p>${pick ? 'Weiter unten steht ein Vorschlag von deiner Merkliste.' : 'Merke dir oben einen Titel.'}</p></div>`}</section>
    <section class="h-run"><h3>Läuft auch</h3>${rest.slice(0, 5).map(i => `<div class="h-r" data-act="hero" data-id="${i.id}" title="Groß zeigen">${kindIcon(i)}<span class="h-t"><b>${esc(i.title)}</b><small>${progress(i) || (i.type === 'movie' ? 'Film' : 'Serie')}</small></span>${incBtn(i)}${copyBtn(i)}</div>`).join('') || '<p class="h-em">Sonst nichts.</p>'}${more(rest.length - 5, 'watching', `Alle ${rest.length + 1} zeigen`)}</section>
    <section class="${cls('h-new', !nw.length && 'none')}"><h3>${nw.length ? 'Neu erschienen' : 'Nichts Neues'}</h3>${nw.slice(0, 2).map(i => `<div class="h-n"><button class="h-l" data-act="open" data-id="${i.id}"><b>${esc(i.title)}</b><small>${[awaited(i), relAway(i.rel.d)].filter(Boolean).join(', ')}</small></button><button class="btn" data-act="next" data-id="${i.id}">${NEXT[i.status][0]}</button></div>`).join('') || '<p class="h-em">Sobald etwas erscheint, steht es hier.</p>'}${more(nw.length - 2, 'dates', `Alle ${nw.length} zeigen`)}</section>
    <section class="h-soon"><h3>Demnächst</h3>${soon.slice(0, 4).map(i => `<button class="h-d" data-act="open" data-id="${i.id}"><span>${i.rel.d.length === 10 ? `${+i.rel.d.slice(8)}. ` : ''}${MON[+i.rel.d.slice(5, 7) - 1].slice(0, 3)}</span><b>${esc(i.title)}${i.status === 'awaiting' && awaited(i) ? ` <small>${awaited(i)}</small>` : ''}</b><small>${relAway(i.rel.d)}</small></button>`).join('') || '<p class="h-em">Kein Termin eingetragen.</p>'}${more(soon.length - 4, 'dates', `Alle ${soon.length} Termine`)}</section>
    <section class="${cls('h-pick', pick?.type)}" ${pick ? `style="${look(pick)}"` : ''}>${pick ? `${OPT.covers ? `<div class="h-pa" data-key="p${pick.id}">${pick.type === 'movie' ? art(pick, 200, 280) : art(pick, 480, 150)}</div>` : ''}<div class="h-pt"><h3>Von der Merkliste</h3><button class="h-l" data-act="open" data-id="${pick.id}"><b>${esc(pick.title)}</b></button><small>${factLine(pick)}</small><div><button class="btn" data-act="next" data-id="${pick.id}">Anfangen</button>${p.length > 1 ? `<button class="btn gh" data-act="shuffle" title="Etwas anderes vorschlagen">${ic('again')}Anderer</button>` : ''}</div></div>` : '<div class="h-pt"><h3>Merkliste</h3><p class="h-em">Noch leer.</p></div>'}</section></div>`;
}
