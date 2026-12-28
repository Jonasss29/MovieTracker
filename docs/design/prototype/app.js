'use strict';

/* ---------- state ---------- */
const KINDS = [['all', 'Beides'], ['movie', 'Filme'], ['series', 'Serien']];
const SHEET = 400;
const S = {
  rtext: '', fe: null, fin: null, tagq: '', tagFor: null, kind: 'all', shut: { soon: true, none: true }, width: 'wide', data: 'normal', w: 'wide', px: 1500,
  items: [], undo: [], toast: null, err: null,
  mem: {}, top: 0, tl: false, pick: 0,
  sel: null, open: null, q: '', status: startTab(), tag: '', fav: false, sort: '',
  arm: null, menu: false, cap: null, edit: null, pal: null, split: { wide: true, mid: false }, dialog: null,
};
// The split is remembered per window size: on in a wide window, off where the list would get too narrow.
// The start page always has the whole width.
Object.defineProperty(S, 'pin', { get: () => S.status !== 'home' && S.w !== 'narrow' && S.split[S.w], set: v => { if (S.w !== 'narrow' && S.status !== 'home') S.split[S.w] = v; } });
const item = id => S.items.find(i => i.id === id);
function resetView() {
  Object.assign(S, {
    mem: {}, top: 0, tl: false, pick: 0,
    undo: [], toast: null, err: null, open: null, q: '', status: startTab(), kind: 'all', shut: { soon: true, none: true }, linked: null, rtext: '', fe: null, fin: null, tagq: '', tagFor: null, tag: '', fav: false,
    arm: null, menu: false, sort: '', cap: null, edit: null, pal: null,
  });
  S.items = structuredClone(DATA[S.data]).map(i => ({ ...i, since: i.changed }));
  rank = { key: '' };
  first();
}

/* ---------- querying ---------- */
// "#name" matches tags and states, everything else is searched in title, year, tags, note and further details.
function parse(q) {
  const words = q.trim().split(/\s+/).filter(Boolean);
  return { text: norm(words.filter(w => w[0] !== '#').join(' ')), hash: words.filter(w => w[0] === '#' && w.length > 1).map(w => norm(w.slice(1))) };
}
const plain = q => q.split(/\s+/).filter(w => w[0] !== '#').join(' ').trim();
const matches = (i, { text, hash }) => (!text || norm([`${i.title} ${i.year ?? ''}`, i.tags.join(' '), i.notes, i.misc].join('\n')).includes(text))
  && hash.every(h => norm(statusLabel(i.status)).startsWith(h) || i.tags.some(t => norm(t).startsWith(h)) || (i.type === 'movie' ? 'filme' : 'serien').startsWith(h));
const desc = f => (a, b) => (b[f] ?? '').localeCompare(a[f] ?? '');
const SORTS = {
  seen: ['Zuletzt gesehen', desc('seen')],
  since: ['Status seit', desc('since')],
  title: ['Titel', (a, b) => a.title.localeCompare(b.title, 'de')],
  year: ['Jahr', (a, b) => (b.year ?? 0) - (a.year ?? 0)],
  rating: ['Note', (a, b) => (b.rating ?? -1) - (a.rating ?? -1)],
  changed: ['Zuletzt geändert', desc('changed')],
  rel: ['Termin', (a, b) => a.rel && b.rel ? cmpRel(a.rel.d, b.rel.d) : a.rel ? -1 : b.rel ? 1 : 0],
};
const AUTO = { home: 'changed', all: 'changed', watching: 'seen', watchlist: 'since', awaiting: 'rel', paused: 'since', watched: 'seen', dropped: 'seen', dates: 'rel' };
const sortKey = () => S.sort || AUTO[S.status];
// The order stays put while entries change, otherwise "+1" would move rows under the pointer.
let rank = { key: '' };
function find(status, kind = S.kind) {
  const key = [S.data, S.q, S.tag, S.fav, sortKey()].join('|');
  if (rank.key !== key) rank = { key, pos: new Map([...S.items].sort((a, b) => SORTS[sortKey()][1](a, b) || a.title.localeCompare(b.title, 'de')).map((i, n) => [i.id, n])) };
  const p = parse(S.q);
  return S.items.filter(i => (status === 'all' || (status === 'dates' ? isNew(i) || isSoon(i) || noDate(i) : i.status === status)) && (kind === 'all' || i.type === kind) && (!S.tag || i.tags.includes(S.tag)) && (!S.fav || i.fav) && matches(i, p))
    .sort((a, b) => (rank.pos.get(a.id) ?? -1) - (rank.pos.get(b.id) ?? -1));
}
// The watchlist keeps announced titles in a section of its own, folded to one line, so it never offers what is not out yet.
function groups() {
  const l = find(S.status);
  if (S.status === 'dates') return dateGroups(l);
  if (!waits({ status: S.status })) return [['', l]].filter(([, x]) => x.length);
  const soon = S.status === 'watchlist' ? byDate(l.filter(isSoon)) : [];
  const apart = new Set(soon.map(i => i.id));
  return [['soon', soon], ['', l.filter(i => !apart.has(i.id))]].filter(([, x]) => x.length);
}
const visible = () => groups().flatMap(([k, l]) => S.shut[k] ? [] : l.map(i => i.id));
const reachable = () => S.status === 'home' ? runs().map(i => i.id) : visible();
const running = () => S.items.filter(i => i.status === 'watching').sort(desc('seen'));
const allTags = () => [...new Set(S.items.flatMap(i => i.tags))].sort((a, b) => a.localeCompare(b, 'de'));
const count = (id, kind) => id === 'dates' ? find(id, kind).filter(isSoon).length : find(id, kind).length;

/* ---------- table ---------- */
const tableWidth = () => S.px - (S.pin && S.w !== 'narrow' ? SHEET : 0);
const tw = () => { const t = tableWidth(); return t >= 900 ? 'wide' : t >= 600 ? 'mid' : 'narrow'; };
const editable = i => ['watching', 'paused'].includes(i.status);
function stand(i, where = 'table') {
  const ep = i.type === 'series' && i.se != null ? `<span class="ep">S${i.se} F${i.ep}</span>` : '';
  if (S.edit?.id === i.id && S.edit.where === where) {
    return `${ep}<span class="ped"><input id="edit" data-ctl data-inp="edit" class="${S.edit.err ? 'bad' : ''}" value="${esc(S.edit.val)}" placeholder="h:mm:ss" aria-label="Position" autocomplete="off">${S.edit.err ? `<span class="er" role="alert">${S.edit.err}</span>` : ''}</span>`;
  }
  if (!editable(i)) return ep + (i.pos != null ? `<span class="ep">${fmtPos(i.pos)}</span>` : '');
  return `${ep}<button class="${cls('pos', i.pos == null && 'none')}" data-act="editPos" data-id="${i.id}" data-w="${where}" title="Position ändern (Eintrag wählen und Zahl tippen)">${i.pos == null ? 'Zeit' : fmtPos(i.pos)}</button>`;
}
const COLS = {
  all: ['year', 'status', 'stand', 'rating', 'changed'], watching: ['year', 'stand', 'seen'], watchlist: ['year', 'tags', 'since'], awaiting: ['year', 'stand', 'rel', 'rating'], soon: ['year', 'tags', 'rel'], new: ['tags', 'rel'],
  paused: ['year', 'stand', 'since'], watched: ['year', 'rating', 'seen'], dropped: ['year', 'stand', 'rating', 'seen'],
};
const LABEL = { year: 'Jahr', status: 'Status', stand: 'Stand', tags: 'Tags', rating: 'Note', changed: 'Geändert', inc: '', seen: 'Zuletzt gesehen', since: 'Seit', rel: 'Termin' };
const label = c => c === 'stand' && S.status === 'awaiting' ? 'Wartet auf' : c === 'since' ? { watchlist: 'Gemerkt', paused: 'Pausiert' }[S.status] ?? 'Seit' : c === 'seen' && S.status === 'watched' ? 'Gesehen am' : LABEL[c];
const cell = {
  year: yearCell,
  status: i => `<select data-chg="status" data-id="${i.id}" aria-label="Status von ${esc(i.title)}">${STATUS.filter(s => s.id !== 'awaiting' || i.type === 'series').map(s => `<option value="${s.id}"${s.id === i.status ? ' selected' : ''}>${s.label}</option>`).join('')}</select>`,
  stand: i => `<span class="sttx">${stand(i)}</span>${incBtn(i)}`,
  tags: i => esc(i.tags.join(', ')),
  rating,
  inc: i => incBtn(i),
  changed: i => ago(i.changed),
  seen: i => S.status === 'watched' ? fmtDate(i.seen) : ago(i.seen),
  since: i => ago(i.since),
  rel: i => relCell(i, i.rel ? fmtRel(i.rel.d) : 'Termin') + (i.rel && tw() === 'wide' ? `<span class="m">${relAway(i.rel.d)}</span>` : ''),
};
function columns(two, key) {
  if (tw() === 'narrow' && (key || S.status === 'awaiting')) return ['rel'];
  let c = key && S.status === 'watchlist' ? COLS[key] : COLS[S.status];
  const w = tw();
  if (!yearCol()) c = c.filter(x => x !== 'year');
  if (two) c = c.filter(x => x !== 'stand' && x !== 'tags');
  if (w === 'mid') c = c.filter(x => x !== 'changed');
  if (w === 'narrow') {
    if (two) c = c.filter(x => x === 'rating');
    else c = S.status === 'watched' ? ['rating'] : [];
  }
  return c;
}
const WIDTH = { year: '58px', status: '170px', stand: 'minmax(196px, 1fr)', tags: 'minmax(120px, 1.1fr)', rating: '56px', changed: 'minmax(110px, .6fr)', seen: 'minmax(120px, .7fr)', since: 'minmax(110px, .7fr)', rel: 'minmax(150px, .8fr)' };
const NARROW = { ...WIDTH, inc: '44px', rating: '34px', stand: '164px', since: '104px', seen: '104px', changed: '104px', rel: '100px' };
function table(list, key = '', headed = true) {
  const kind = S.kind, two = false, cols = columns(two, key), W = { ...(tw() === 'narrow' ? NARROW : WIDTH) };
  if (tw() === 'narrow' && list.some(canInc)) cols.push('inc');
  Object.assign(W, tw() === 'mid' ? { status: '148px', stand: '180px' } : tw() === 'wide' ? { status: '150px', stand: 'minmax(186px, .5fr)', changed: 'minmax(108px, .3fr)', seen: 'minmax(124px, .5fr)' } : {});
  if (key && tw() !== 'narrow') W.rel = W.since; // lines up with the list below
  if (kind === 'movie' && tw() !== 'mid') W.stand = tw() === 'narrow' ? '84px' : 'minmax(110px, .7fr)'; // no episodes, no "+1"
  const grid = ['var(--cw)', `minmax(0, ${two ? '3' : '1.6'}fr)`, ...cols.map(c => W[c]), ...(tw() === 'narrow' ? ['40px'] : ['30px', '32px'])].join(' ');
  const hd = (k, l) => `<button class="${cls('hd', sortKey() === k && 'on')}" data-act="sort" data-v="${k}" title="Danach sortieren">${l}${sortKey() === k ? ic('down') : ''}</button>`;
  const head = two || !headed ? '' : `<div class="ln th"><span></span>${hd('title', 'Titel')}${cols.map(c => `<span class="c-${c}">${SORTS[c] ? hd(c, label(c)) : label(c)}</span>`).join('')}<span></span>${tw() === 'narrow' ? '' : '<span></span>'}</div>`;
  const line = i => {
    const title = two
      ? `<span class="two"><span class="t">${esc(i.title)}${favMark(i)}</span><span class="m sub2">${S.status === 'all' && tw() === 'narrow' ? `<span>${statusLabel(i.status)}</span>` : ''}${i.se != null || i.pos != null || editable(i) ? `<span class="sttx">${stand(i)}</span>` : ''}<span class="tg">${esc(i.tags.join(', '))}</span></span></span>`
      : `<span class="t" title="${esc(i.title)}">${titleBit(i, yearCol() || tw() === 'narrow' ? '' : yearText(i), key === 'new' ? '' : newPill(i))}${tw() === 'narrow' ? subBit(i) : noteBit(i)}</span>`;
    return `<div class="${cls('ln', S.sel === i.id && 'sel')}" data-s="${i.status}" data-k="${i.type}" data-act="open" data-id="${i.id}">${kindIcon(i)}${title}${cols.map(c => `<span class="c-${c}">${cell[c](i)}</span>`).join('')}${tw() === 'narrow' ? '' : nextBtn(i)}<span class="c-ac">${copyBtn(i)}</span></div>`;
  };
  return `<div class="${two ? 'tb2' : 'tb1'} k-${kind}" style="--cols: ${grid}">${head}${list.map(line).join('')}</div>`;
}
function emptyState() {
  if (!S.items.length) return `<div class="empty"><h3>Noch keine Einträge</h3><p>Merke dir den ersten Film oder die erste Serie. Ein Titel genügt, alles andere kannst du später ergänzen.</p>${S.cap ? '' : `<button class="btn pri" data-act="new">${ic('plus')}Ersten Titel merken</button>`}</div>`;
  return `<div class="empty"><h3>Hier ist nichts</h3><p>Kein Eintrag passt zu ${S.q ? `„${esc(S.q)}“ in diesem Reiter` : 'diesem Filter'}.</p></div>`;
}
const sortSel = () => `<select data-chg="sort" aria-label="Sortieren" title="Sortieren">${Object.entries(SORTS).map(([k, [l]]) => `<option value="${k}"${sortKey() === k ? ' selected' : ''}>${k === 'since' && S.status === 'watchlist' ? 'Zuletzt gemerkt' : l}</option>`).join('')}</select>`;

/* ---------- quick search (Ctrl+K) ---------- */
function palItems() {
  const q = S.pal.q.trim();
  if (!q) return { groups: [['Weiterschauen', running().slice(0, 5)], ['Neu auf der Merkliste', S.items.filter(i => i.status === 'watchlist').sort(desc('since')).slice(0, 4)]], total: 0, extra: [] };
  const p = parse(q);
  const score = i => { const t = norm(i.title); return t.startsWith(p.text) ? 0 : t.includes(' ' + p.text) ? 1 : t.includes(p.text) ? 2 : 3; };
  const other = i => S.kind !== 'all' && i.type !== S.kind ? 1 : 0;
  const hits = S.items.filter(i => matches(i, p)).sort((a, b) => score(a) - score(b) || other(a) - other(b) || b.changed.localeCompare(a.changed));
  return { groups: [['', hits.slice(0, 40)]], total: hits.length, extra: [...(hits.length ? ['all'] : []), ...(!plain(q) ? [] : S.kind === 'series' ? ['+series', '+movie'] : ['+movie', '+series'])] };
}
const palIds = () => { const p = palItems(); return [...p.groups.flatMap(([, l]) => l.map(i => i.id)), ...p.extra]; };
function palette() {
  const { groups, total, extra } = palItems(), text = plain(S.pal.q), sel = item(S.pal.sel);
  const row = i => `<div class="${cls('row', S.pal.sel === i.id && 'sel')}" data-act="palOpen" data-id="${i.id}">${kindIcon(i)}<div class="rt"><div class="t">${esc(i.title)}${yearText(i)}${newPill(i)}</div><div class="m">${[S.pal.q.trim() ? statusLabel(i.status) : '', isSoon(i) ? 'erscheint ' + relAway(i.rel.d) : '', progress(i), progress(i) ? '' : i.tags.join(', ')].filter(Boolean).map(esc).join(' · ')}</div></div><div class="ra">${rating(i)}${incBtn(i)}${copyBtn(i)}</div></div>`;
  const ex = { all: [ic('list'), total === 1 ? 'Den Treffer in der Tabelle zeigen' : `Alle ${total} Treffer in der Tabelle zeigen`], '+movie': [ic('plus'), `„${esc(text)}“ als Film eintragen …`], '+series': [ic('plus'), `„${esc(text)}“ als Serie eintragen …`] };
  const foot = sel
    ? `${sel.link ? `<button data-act="copy" data-id="${sel.id}"><kbd>Enter</kbd> Link kopieren</button>` : ''}<button data-act="palOpen" data-id="${sel.id}"><kbd>${sel.link ? 'Strg Enter' : 'Enter'}</kbd> Öffnen</button>${canInc(sel) ? `<button data-act="inc" data-id="${sel.id}"><kbd>Alt ↑</kbd> Folge +1</button>` : ''}`
    : S.pal.sel ? `<span><kbd>Enter</kbd> ${S.pal.sel === 'all' ? 'In der Tabelle zeigen' : 'Fenster zum Eintragen öffnen'}</span>` : '<span>Tippe einen Titel ein.</span>';
  return `<div class="veil high" data-act="palClose"><div class="pal" data-act="noop" role="dialog" aria-label="Suchen oder merken">
    <label class="search">${ic('search')}<input id="pq" data-ctl data-inp="pq" value="${esc(S.pal.q)}" placeholder="${S.w === 'narrow' ? 'Suchen oder merken' : 'Titel suchen oder neu merken, #krimi, #serie …'}" aria-label="Suchen oder merken" autocomplete="off" spellcheck="false"><button class="icon" data-act="palClose" title="Schließen (Esc)" aria-label="Schließen">${ic('close')}</button></label>
    <div class="scroll">${groups.map(([t, l]) => l.length ? `<section>${t ? `<div class="sh">${t}</div>` : ''}${l.map(row).join('')}</section>` : '').join('')}${extra.length ? `<section class="exs">${extra.map(x => `<div class="${cls('row add', S.pal.sel === x && 'sel')}" data-act="palExtra" data-v="${x}">${ex[x][0]}<div class="rt">${ex[x][1]}</div></div>`).join('')}</section>` : ''}</div>
    <div class="foot">${foot}</div></div></div>`;
}

/* ---------- window ---------- */
const kindIc = k => ic(k === 'all' ? 'all' : k);
function content() {
  if (S.status === 'home') return S.items.length ? home() : emptyState();
  const gs = groups(), all = gs.flatMap(([, l]) => l);
  if (S.status === 'dates' && S.items.length) return dateList(gs);
  if (!all.length) return emptyState();
  return gs.map(([k, l]) => {
    if (!k) return table(l);
    const next = l[0];
    return `<section class="grp soon"><button class="fold" data-act="shut" data-v="soon" aria-expanded="${!S.shut.soon}">${ic('down', S.shut.soon ? 'shut' : '')}Noch nicht erschienen <span class="n">${l.length}</span>${S.shut.soon ? `<span class="m nxt">als Nächstes: ${esc(next.title)}, ${relAway(next.rel.d)}</span>` : ''}</button>${S.shut.soon ? '' : table(l, k, false)}</section>`;
  }).join('');
}
function view() {
  const narrow = S.w === 'narrow', slim = tw() === 'narrow', cur = item(S.pin && !narrow ? S.sel : S.open);
  const tabs = tabDefs();
  const kb = (c, body) => KINDS.map(([k, l], n) => `<button class="${cls(c, S.kind === k && 'on')}" data-act="kind" data-v="${k}" aria-pressed="${S.kind === k}" title="${l} (Strg+${n + 1})">${body(k, l)}</button>`).join('');
  const search = `<button class="search fake" data-act="palette">${ic('search')}<span>Suchen oder merken</span><kbd>Strg K</kbd></button>`;
  const atHome = S.status === 'home', tools = slim ? '' : atHome ? `<span class="rest" aria-hidden="true">${tagSel()}${favBtn()}${splitBtn()}</span>` : `${tagSel()}${favBtn()}${splitBtn()}`;
  const neu = `<button class="btn pri" data-act="new" title="Titel merken (im Entwurf: Strg+E)">${ic('plus')}${slim ? '' : 'Neu'}</button><span class="menu"><button class="icon" data-act="menu" aria-expanded="${S.menu}" title="Mehr" aria-label="Mehr">${ic('more')}</button>${S.menu ? '<div class="mpop"><button data-act="later" data-v="Sperren">Sperren <kbd>Strg L</kbd></button><button data-act="later" data-v="Einstellungen">Einstellungen</button></div>' : ''}</span>`;
  const seg = `<div class="kseg" role="group" aria-label="Filme oder Serien">${kb('', (k, l) => `${k === 'all' ? '' : kindIc(k)}${l}`)}</div>`;
  const head = !slim ? `<div class="bar three"><div>${search}</div>${seg}<div class="end">${tools}${neu}</div></div>`
    : `<div class="bar">${search}${neu}</div><div class="bar segrow">${seg}</div>`;
  const tab = (c, id, l) => `<button class="${cls(c, S.status === id && 'on')}" data-act="status" data-v="${id}">${l}${id === 'home' ? '' : ` <span class="n">${count(id)}</span>`}${id === 'dates' && find('dates').some(isNew) ? `<span class="pill">${find('dates').filter(isNew).length} neu</span>` : ''}</button>`;
  const sheet = pinned => `<aside class="${cls('sheet', pinned ? 'pinned' : 'float')}">${cur ? detail(cur, { nav: 'close' }) : '<div class="empty"><p>Kein Eintrag gewählt.</p></div>'}</aside>`;
  return `<div class="${cls('cT', 't-' + tw())}"><div class="main">${head}${tabRow(tabs, tab)}
    <div class="body">
      ${S.q ? `<div class="qbar"><span>Treffer für „${esc(S.q)}“</span><button class="btn" data-act="clearQ">${ic('close')}Suche aufheben</button></div>` : ''}
      ${slim && !atHome ? `<div class="bar sub">${tagSel()}${favBtn()}<span class="sp"></span>${sortSel()}${narrow ? '' : splitBtn()}</div>` : ''}
      <div class="scroll">${content()}</div>
      ${!narrow && !S.pin && cur ? sheet(false) : ''}</div></div>
    ${!narrow && S.pin ? sheet(true) : ''}${narrow && cur ? `<aside class="sheet full">${detail(cur, { nav: 'back' })}</aside>` : ''}
    ${S.pal ? palette() : ''}${S.cap ? capWindow() : ''}</div>`;
}
function render({ reveal = false } = {}) {
  if (S.status === 'home' && !S.open && !S.pal) S.sel = heroId();
  const shown = S.pin && S.w !== 'narrow' ? S.sel : S.open;
  if (S.fe && S.fe.id !== shown) S.fe = null;
  if (S.arm && S.arm.id !== (shown ?? S.sel)) disarm();
  const ask = S.arm && !shown && item(S.arm.id); // no sheet open: the question appears at the bottom
  const app = $('#app');
  mute = true;
  app.className = `app w-${S.w}${OPT.covers ? ' cv' : ''}`; app.dataset.kind = S.kind || 'all';
  mount(app, `<div class="stage" data-key="stage">${view()}</div>${S.toast ? `<div class="toast" role="status" data-key="t${S.toast.n}"><span>${esc(S.toast.text)}</span>${S.toast.link ? `<button data-act="paste" data-id="${S.toast.link}">Neuen Link einfügen <kbd>Strg V</kbd></button>` : ''}${S.toast.plus ? `<button data-act="inc" data-id="${S.toast.plus}">Auch Folge +1</button>` : ''}${S.toast.undo ? '<button data-act="undo">Rückgängig <kbd>Strg Z</kbd></button>' : ''}</div>` : ''}${finBar()}${ask ? `<div class="toast ask" role="status" data-key="ask"><span>„${esc(ask.title)}“ löschen?</span><button data-act="del" data-id="${ask.id}">Löschen <kbd>Entf</kbd></button></div>` : ''}`);
  mute = false;
  renderTools();
  if (shownTab !== S.status) { shownTab = S.status; const sc = $('.body > .scroll', app); if (sc) sc.scrollTop = S.top; $('.tab.on', app)?.scrollIntoView({ block: 'nearest', inline: 'center' }); }
  if (reveal) $(S.pal ? '.pal .sel' : '.ln.sel', app)?.scrollIntoView({ block: 'nearest' });
}
let shownTab = null;
let mute = false; // changing the page by script must not count as input
let toastTimer, toastNo = 0;
function toast(text, undo = false) {
  S.toast = { text, undo, n: ++toastNo };
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => { S.toast = null; render(); }, 6000);
}

/* ---------- actions ---------- */
// A finished title was last watched on the date of its latest viewing, there is no second date to keep in step.
const syncSeen = i => { if (i.status === 'watched') i.seen = i.views.filter(Boolean).sort().at(-1) ?? null; };
const snapshot = () => { S.undo.push({ items: structuredClone(S.items), sel: S.sel }); if (S.undo.length > 200) S.undo.shift(); };
function change(id, fn, text) {
  if (text) S.fin = null; // the "finished" bar undoes everything since finishing, so it must not outlive other changes
  snapshot();
  const it = item(id);
  fn(it);
  syncSeen(it);
  it.changed = TODAY;
  if (text) toast(text(it), true);
}
const focusLater = (sel, select) => { const el = $(sel, $('#app')); if (el) { el.focus(); if (select) el.select?.(); } };
function first() { S.sel = S.status === 'home' ? heroId() : visible()[0] ?? null; }
function startEdit(id, where, val) {
  const i = item(id);
  S.edit = { id, where, val: val ?? (where === 'rel' ? relIn(i.rel?.d) : where === 'year' ? String(i.year ?? '') : i.pos == null ? '' : fmtPos(i.pos)), err: '' };
  S.sel = id;
  render();
  focusLater('#edit', val === undefined);
  $('.relpop')?.scrollIntoView({ block: 'nearest' });
  if (val !== undefined) $('#edit')?.setSelectionRange(val.length, val.length);
}
const BADPOS = 'Bitte als h:mm:ss eingeben, zum Beispiel 0:47:00.';
function commitEdit(leaving) {
  if (S.edit.where === 'rel') {
    const { id, val } = S.edit, d = parseRel(val);
    if (d === undefined && !leaving) { S.edit.err = badRel(val); return; }
    S.edit = null;
    return d === undefined ? toast('Termin nicht geändert. ' + badRel(val)) : setRel(id, d);
  }
  if (S.edit.where === 'year') {
    const { id, val } = S.edit, y = parseYear(val);
    if (y === undefined && !leaving) { S.edit.err = NOYEAR; return; }
    S.edit = null;
    return y === undefined ? toast('Jahr nicht geändert. ' + NOYEAR) : setYear(id, y);
  }
  const e = S.edit, i = item(e.id), p = parsePos(e.val);
  if (p === undefined) {
    if (!leaving) { e.err = BADPOS; return; }
    toast('Position nicht geändert. ' + BADPOS);
  }
  S.edit = null;
  if (p === undefined || p === i.pos) return;
  setPos(e.id, p);
}
function setYear(id, y) {
  if (y !== item(id).year) change(id, i => { i.year = y; }, i => y ? `${i.title}: Jahr ${y}` : `${i.title}: Jahr entfernt`);
}
// What is on the watchlist and not out yet gets its year from the date, as long as nobody entered another one.
const yearFrom = (year, old, d) => d && (year == null || year === +old?.slice(0, 4)) ? +d.slice(0, 4) : year;
// A date in the past needs no hint later on: the user knows already.
function setRel(id, d) {
  if (d === (item(id).rel?.d ?? null)) return;
  change(id, i => { if (i.status === 'watchlist') i.year = yearFrom(i.year, i.rel?.d, d); i.rel = d ? { d, ack: outDate(d) } : null; }, i => d ? `${i.title}: ${outDate(d) ? 'schon erschienen' : 'erscheint'}, ${fmtRel(d)}` : `${i.title}: Termin entfernt`);
}
function commitRel(leaving) {
  const id = S.fe.id, d = parseRel(S.rtext);
  if (d === undefined) { if (leaving) toast('Termin nicht geändert. ' + badRel(S.rtext)); else { S.err = { id, f: 'rel', msg: badRel(S.rtext), val: S.rtext }; return; } }
  S.fe = null; S.err = null;
  if (d !== undefined) setRel(id, d);
}
function setPos(id, p) {
  change(id, i => { i.pos = p; i.seen = TODAY; }, i => p == null ? `${i.title}: Position gelöscht` : `${i.title}: Position ${fmtPos(p)}`);
}
// The question belongs to one entry and ends with everything else: another entry, another action, Esc, or after four seconds.
let armTimer;
function disarm() { clearTimeout(armTimer); S.arm = null; }
function arm(id) {
  disarm();
  S.arm = { id, at: performance.now() };
  S.toast = null;
  armTimer = setTimeout(() => { S.arm = null; render(); }, 4000);
}
const ACT = {
  noop() {},
  menu() { S.menu = !S.menu; },
  later(_, v) { S.menu = false; toast(v === 'Sperren' ? 'Würde die App sperren. Der Punkt erscheint nur mit Passwortschutz.' : 'Die Einstellungen entwerfen wir später.'); },
  open(id) { S.sel = id; S.open = id; S.err = null; },
  close() { S.open = null; S.err = null; if (S.w !== 'narrow') S.pin = false; },
  pin() { S.pin = !S.pin; S.open = null; S.err = null; },
  copy(id) { const i = item(id); if (!i?.link) return toast('Kein Link gespeichert.'); S.sel = id; S.pal = null; toast('Link kopiert, ohne Eintrag im Zwischenablage-Verlauf (hier nur simuliert).'); },
  openLink() { toast('Würde den Browser öffnen, beim ersten Mal mit Hinweis (hier nur simuliert).'); },
  inc(id) { change(id, i => { i.ep++; if (i.rel && outDate(i.rel.d)) i.rel = null; i.pos = null; i.seen = TODAY; }, i => `${i.title}: jetzt S${i.se} F${i.ep}`); offerLink(id); if (S.pal) S.pal.sel = id; else S.sel = id; },
  season(id) { change(id, i => { i.se++; i.ep = 1; i.pos = null; i.seen = TODAY; }, i => `${i.title}: jetzt S${i.se} F${i.ep}`); offerLink(id); },
  step(id, v, el) {
    const f = el.dataset.f;
    change(id, i => { i[f] = Math.max(1, (i[f] ?? 0) + +v); if (f === 'se') i.ep = 1; i.se ??= 1; i.ep ??= 1; i.pos = null; i.seen = TODAY; }, i => `${i.title}: jetzt S${i.se} F${i.ep}`);
    offerLink(id);
  },
  paste(id) { setLink(id, fakeLink(item(id))); },
  kind(_, v) { S.kind = v; if (v === 'movie' && S.status === 'awaiting') S.status = 'watching'; S.open = null; first(); },
  shut(_, v) { S.shut[v] = !S.shut[v]; first(); },
  editPos(id, _, el) { startEdit(id, el.dataset.w); },
  fav(id) { change(id, i => { i.fav = !i.fav; }, i => i.fav ? 'Als Favorit markiert' : 'Kein Favorit mehr'); },
  del(id) {
    if (S.arm?.id !== id) return arm(id);
    if (performance.now() - S.arm.at < 350) return; // a double click must not delete
    disarm();
    S.fin = null;
    snapshot();
    const v = visible(), at = v.indexOf(id), t = item(id).title;
    S.items = S.items.filter(i => i.id !== id);
    S.open = null; S.sel = v[at + 1] ?? v[at - 1] ?? null;
    toast(`„${t}“ gelöscht`, true);
  },
  undo() { const u = S.undo.pop(); if (!u) return toast('Nichts zum Rückgängigmachen.'); S.items = u.items; S.sel = u.sel; S.fin = null; toast('Rückgängig gemacht'); },
  status(_, v) { switchTab(v); },
  favFilter() { S.fav = !S.fav; first(); },
  sort(_, v) { S.sort = sortKey() === v ? '' : v; first(); },
  clearQ() { S.q = ''; S.status = 'watching'; first(); },
  new(o) { S.pal = null; S.fin = null; S.cap ??= newCap(typeof o === 'object' ? o : {}); render(); focusLater('#cap'); },
  capType(_, v) { S.cap.type = v; if (v === 'movie' && S.cap.status === 'awaiting') S.cap.status = 'watchlist'; if (!S.cap.title) { render(); focusLater('#cap'); } },
  capStep(_, v, el) { const f = el.dataset.f; S.cap[f] = String(Math.max(1, (parseInt(S.cap[f], 10) || 0) + +v)); if (f === 'se') S.cap.ep = '1'; },
  capFav() { S.cap.fav = !S.cap.fav; },
  capPaste() { S.cap.link = fakeLink({ type: S.cap.type, title: S.cap.title || 'neu' }); S.cap.err = null; },
  capOpen(id) { S.cap = null; ACT.open(id); },
  capNext() { saveCap(true); },
  hide(id) { keepPlace(id, () => change(id, i => { i.rel = { ...i.rel, ack: true }; }, i => `${i.title}: Hinweis ausgeblendet, bleibt unter „${statusLabel(i.status)}“`)); },
  editRel(id) { startEdit(id, 'rel'); },
  editYear(id) { startEdit(id, 'year'); },
  capYear() { const [t, y] = looseYear(S.cap.title); S.cap.title = t; S.cap.year = String(y); render(); focusLater('#cap'); },
  next(id) { const waited = item(id).status === 'awaiting'; keepPlace(id, () => goNext(id)); if (waited) offerLink(id); },
  finClose(id, v, el) {
    if (S.fin.wait && el) {
      const d = parseRel(S.fin.rel), t = S.fin.id;
      if (d === undefined) { S.err = { id: t, f: 'fin', msg: badRel(S.fin.rel) }; return; }
      S.fin = null; S.err = null;
      if (d) setRel(t, d);
      return;
    }
    if (el && S.err?.f === 'fin') return;
    S.fin = null; S.err = null;
  },
  finFor(id, v) { const [se, ep] = v.split('.').map(Number); change(id, i => { i.se = se; i.ep = ep; }); },
  finUndo() { restore(S.fin.depth); S.fin = null; S.err = null; toast('Rückgängig gemacht'); },
  finWait(id) {
    const { rating: r, seen } = item(id), depth = S.fin.depth;
    restore(depth); S.err = null;
    const from = [item(id).se ?? 1, item(id).ep ?? 1];
    keepPlace(id, () => change(id, i => { i.status = 'awaiting'; i.since = TODAY; i.seen = seen; i.rating = r; i.pos = null; i.rel = null; i.se = from[0] + 1; i.ep = 1; }));
    S.toast = null; S.fin = { id, depth, wait: true, from, rel: '' };
  },
  fe(id, v) {
    S.fe = { id, f: v }; S.err = null; S.tagq = ''; S.tagFor = null; if (v === 'rel') S.rtext = relIn(item(id).rel?.d);
    render();
    focusLater(v === 'tags' ? `#tag-${id}` : v === 'stand' ? (item(id).type === 'series' ? '#f-ep' : '#f-pos') : `#f-${v}`, v !== 'title' && v !== 'misc');
  },
  type(id, v) { change(id, i => { i.type = v; if (v === 'movie') { i.se = i.ep = null; if (i.status === 'awaiting') { i.status = 'watching'; i.rel = null; } } }, i => `${i.title}: jetzt als ${v === 'movie' ? 'Film' : 'Serie'}`); S.fe = null; },
  tagAdd(id, v) { S.tagq = ''; if (id === 'cap') S.cap.tags.push(v); else change(id, i => { i.tags = [...i.tags, v]; }, i => `${i.title}: Tag „${v}“`); render(); focusLater(`#tag-${id}`); },
  tagDel(id, v) { if (id === 'cap') S.cap.tags = S.cap.tags.filter(t => t !== v); else change(id, i => { i.tags = i.tags.filter(t => t !== v); }, i => `${i.title}: Tag „${v}“ entfernt`); },
  viewAdd(id) { change(id, i => { i.views = [TODAY, ...i.views]; i.seen = TODAY; }, i => `${i.title}: Durchgang vom ${fmtDate(TODAY)}`); },
  viewDel(id, _, el) { change(id, i => { i.views = i.views.filter((_, n) => n !== +el.dataset.n); }, i => `${i.title}: Durchgang entfernt`); },
  viewEdit(id, _, el) { S.fe = { id, f: 'view', n: +el.dataset.n }; render(); focusLater('#f-view'); },
  viewNoDate(id, _, el) { change(id, i => { i.views[+el.dataset.n] = null; i.views = [...i.views]; }, i => `${i.title}: Durchgang ohne Datum`); S.fe = null; },
  capClose() { S.cap = null; },
  hero(id) { S.sel = id; },
  shuffle() { S.pick++; },
  tabList() { S.tl = !S.tl; },
  palette() { S.edit = null; S.pal = { q: '', sel: null }; S.pal.sel = palIds()[0] ?? null; render(); focusLater('#pq'); },
  palClose() { S.pal = null; },
  palOpen(id) { S.pal = null; ACT.open(id); },
  palExtra(_, v) {
    const q = S.pal.q.trim();
    S.pal = null;
    if (v === 'all') { S.q = q; S.status = 'all'; S.kind = 'all'; S.tag = ''; S.fav = false; S.sort = ''; S.open = null; first(); } else { const [title, y] = splitYear(plain(q)); ACT.new({ title, year: y ? String(y) : '', type: v.slice(1) }); }
  },
};
/* A new episode often comes with a new link, so both belong together:
   after "+1" the notice offers to paste the link, after pasting a link it offers "+1". */
function restore(depth) { let u; while (S.undo.length > depth) u = S.undo.pop(); if (u) { S.items = u.items; S.sel = u.sel; } }
// When an entry leaves the current tab, the selection moves to its neighbour instead of getting lost.
function keepPlace(id, fn) {
  const before = visible(), at = before.indexOf(id);
  fn();
  const now = visible();
  if (at >= 0 && !now.includes(id) && S.sel === id && S.open !== id && !S.pin) S.sel = before.slice(at + 1).find(x => now.includes(x)) ?? now.at(-1) ?? null;
}
const isLink = s => /^https?:\/\/[^\s/]+\.[^\s/]+/i.test(s);
const slug = s => norm(s).replace(/ß/g, 'ss').replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '').slice(0, 40);
const fakeLink = i => i.type === 'series' ? `https://stream.example/serie/${slug(i.title)}/s${i.se ?? 1}-f${i.ep ?? 1}-neu` : `https://kino.example/film/${slug(i.title)}-neu`;
function offerLink(id) { if (!S.toast) return; if (S.linked !== id && item(id)?.link) S.toast.link = id; S.linked = null; }
function setLink(id, url) {
  if (S.err?.f === 'link') S.err = null;
  const counted = S.toast?.link === id;
  change(id, i => { i.link = url; }, i => `${i.title}: neuer Link von ${domain(url)}`);
  if (canInc(item(id)) && !counted) { S.toast.plus = id; S.linked = id; }
}
let newNo = 0;
function add(o) {
  S.fin = null;
  snapshot();
  const id = 'n' + ++newNo;
  S.items.push({ id, se: null, ep: null, pos: null, rating: null, fav: false, seen: null, views: [], rel: null, year: null, notes: '', misc: '', changed: TODAY, since: TODAY, ...o });
  if (visible().includes(id)) S.sel = id;
  toast(`„${o.title}“ gespeichert unter „${statusLabel(o.status)}“${o.rel ? `, ${outDate(o.rel.d) ? 'erschienen' : 'erscheint'} ${fmtRel(o.rel.d)}` : ''}`, true);
}
// Only what the window shows for the chosen status is checked and saved.
function saveCap(again) {
  const c = S.cap, st = c.status, series = c.type === 'series', o = { type: c.type, status: st, title: c.title.replace(/\s+/g, ' ').trim(), link: c.link.trim(), tags: c.tags, fav: c.fav, notes: c.notes.trim(), misc: c.misc.trim() };
  const fail = (f, msg) => { c.err = { f, msg }; render(); focusLater('#cap' + (f === 'title' ? '' : '-' + f), true); };
  if (!o.title) return fail('title', 'Bitte einen Titel eingeben.');
  o.year = parseYear(c.year);
  if (o.year === undefined) return fail('year', NOYEAR);
  if (o.year === null) [o.title, o.year] = splitYear(o.title);
  if (o.link && !isLink(o.link)) return fail('link', NOLINK);
  if (series && ['watching', 'paused', 'dropped', 'awaiting'].includes(st)) for (const f of ['se', 'ep']) {
    if (!/^\d+$/.test(c[f].trim()) || +c[f] < 1) return fail(f, 'Bitte eine Zahl ab 1 eingeben.');
    o[f] = +c[f];
  }
  if (['watching', 'paused', 'dropped'].includes(st)) { o.pos = parsePos(c.pos); if (o.pos === undefined) return fail('pos', BADPOS); o.seen = TODAY; }
  if (['watched', 'dropped', 'awaiting'].includes(st)) { o.rating = parseRating(c.rating); if (o.rating === undefined) return fail('rating', BADRATE); }
  if (st === 'watched') { o.views = [c.date || null]; o.seen = c.date || null; }
  if (st === 'awaiting' || st === 'watchlist') { const d = parseRel(c.rel); if (d === undefined) return fail('rel', badRel(c.rel)); if (d) o.rel = { d, ack: outDate(d) }; if (st === 'watchlist') o.year = yearFrom(o.year, null, d); }
  add(o);
  S.cap = again ? newCap({ type: c.type, status: st }) : null;
  render({ reveal: true });
  if (again) focusLater('#cap');
}
const NOLINK = 'Das ist kein Link. Er muss mit https:// oder http:// beginnen.';
const BADRATE = 'Bitte eine Zahl von 0 bis 10 eingeben, zum Beispiel 8,5.';
function parseRating(v) {
  v = v.trim().replace(',', '.');
  if (!v) return null;
  return /^\d{1,2}(\.\d+)?$/.test(v) && +v <= 10 ? Math.round(+v * 10) : undefined;
}
const CHG = {
  link(id, v) {
    v = v.trim();
    if (S.err?.f === 'link') S.err = null;
    if (v === item(id).link) return;
    if (!v) return change(id, i => { i.link = ''; }, i => `${i.title}: Link entfernt`);
    if (!isLink(v)) { S.err = { id, f: 'link', msg: NOLINK, val: v }; return; }
    S.err = null; setLink(id, v);
  },
  title(id, v) { v = v.replace(/\s+/g, ' ').trim(); const old = item(id), [t, y] = splitYear(v); if (y && (!old.year || old.year === y)) { if (t !== old.title || !old.year) change(id, i => { i.title = t; i.year = y; }, i => `${i.title}: Jahr ${y}`); return; } if (!v) return toast('Der Titel darf nicht leer sein.'); if (v !== item(id).title) change(id, i => { i.title = v; }, i => `Umbenannt in „${i.title}“`); },
  seen(id, v) { if (v > TODAY) return toast('Das Datum liegt in der Zukunft.'); if ((v || null) !== item(id).seen) change(id, i => { i.seen = v || null; }, i => v ? `${i.title}: zuletzt gesehen ${fmtDate(v)}` : `${i.title}: Datum entfernt`); S.fe = null; },
  view(id, v) { const n = S.fe?.n; if (n == null) return; change(id, i => { i.views[n] = v || null; i.views = [...i.views].sort((a, b) => (b ?? '').localeCompare(a ?? '')); }, i => `${i.title}: Durchgang ${v ? 'vom ' + fmtDate(v) : 'ohne Datum'}`); S.fe = null; },
  finDate(id, v) { change(id, i => { i.views[0] = v || null; }); },
  finRating(id, v) { const r = parseRating(v); if (r === undefined) { S.err = { id, f: 'fin', msg: BADRATE, val: v }; return; } S.err = null; if (r !== item(id).rating) change(id, i => { i.rating = r; }); },
  capStatus(_, v) { S.cap.status = v; S.cap.err = null; },
  sort(_, v) { S.sort = v; first(); },
  tag(_, v) { S.tag = v; first(); },
  status(id, v) { if (v === 'watched') return keepPlace(id, () => finish(id)); change(id, i => { i.status = v; i.since = TODAY; if (!waits(i)) i.rel = null; }, i => `${i.title}: ${statusLabel(v)}`); if (!visible().includes(S.sel)) S.open = S.open && id; },
  pos(id, v) { const p = parsePos(v); if (p === undefined) { S.err = { id, f: 'pos', msg: BADPOS, val: v }; return; } S.err = null; setPos(id, p); },
  rating(id, v) {
    const r = parseRating(v);
    if (r === undefined) { S.err = { id, f: 'rating', msg: BADRATE, val: v }; return; }
    S.err = null;
    change(id, i => { i.rating = r; }, i => r == null ? `${i.title}: keine Bewertung` : `${i.title}: ${fmtRating(r)}`);
  },
  year(id, v) { const y = parseYear(v); if (y === undefined) { S.err = { id, f: 'year', msg: NOYEAR, val: v }; return; } S.err = null; setYear(id, y); },
  notes(id, v) { v = v.trim(); if (v !== item(id).notes) change(id, i => { i.notes = v; }, i => `${i.title}: Notiz ${v ? 'gespeichert' : 'entfernt'}`); },
  misc(id, v) { v = v.trim(); if (v !== item(id).misc) change(id, i => { i.misc = v; }, i => `${i.title}: Sonstiges ${v ? 'gespeichert' : 'entfernt'}`); },
  se(id, v) { setNum(id, 'se', v); }, ep(id, v) { setNum(id, 'ep', v); },
};
function setNum(id, f, v) {
  if (!/^\d+$/.test(v.trim()) || +v < 1) return toast('Bitte eine Zahl ab 1 eingeben.');
  change(id, i => { i[f] = +v; i.se ??= 1; i.ep ??= 1; i.seen = TODAY; }, i => `${i.title}: jetzt S${i.se} F${i.ep}`);
}

/* ---------- input ---------- */
const appEl = $('#app');
let fresh = null; // progress field that was just clicked for the first time
appEl.addEventListener('pointerdown', e => { fresh = e.target.matches('#f-pos,#f-link,#f-rating,#fin-r,.step input') && document.activeElement !== e.target ? e.target : null; }, true);
appEl.addEventListener('click', e => {
  if (e.target === fresh) e.target.select();
  fresh = null;
  // A click outside closes the open editor. Its value was saved when it lost the focus.
  if (S.tl && !e.target.closest('.tmore')) { S.tl = false; if (!e.target.closest('[data-act]')) return render(); }
  const menu = S.menu && !e.target.closest('.menu');
  if (menu) S.menu = false;
  const asked = S.arm && !e.target.closest('[data-act=del]');
  if (asked) disarm();
  const closing = S.fe && !e.target.closest('.ed');
  if (closing && S.fe.f === 'rel') commitRel(true);
  else if (closing) { if (S.err) { toast('Nicht geändert. ' + S.err.msg); S.err = null; } S.fe = null; S.tagq = ''; }
  const el = e.target.closest('select,input,textarea') ? null : e.target.closest('[data-act]');
  if (!el) return closing || menu || asked ? render() : undefined;
  ACT[el.dataset.act](el.dataset.id, el.dataset.v, el);
  render();
  if (S.pal) focusLater('#pq');
  finFocus();
});
function finFocus() { if (S.fin && !S.fin.asked) { S.fin.asked = true; focusLater(S.fin.wait ? '#fin-rel' : '#fin-r', true); } }
appEl.addEventListener('input', e => {
  if (e.target.id === 'f-link' && e.inputType === 'insertFromPaste' && isLink(e.target.value.trim())) { CHG.link(e.target.dataset.id, e.target.value); e.target.blur(); return render(); }
  const k = e.target.dataset.inp, v = e.target.value;
  if (!k || e.isComposing) return;
  if (k === 'pq') { S.pal.q = v; S.pal.sel = palIds()[0] ?? null; }
  if (k === 'capF') { S.cap[e.target.dataset.f] = v; S.cap.err = null; }
  if (k === 'rel') { S.rtext = v; S.err = null; }
  if (k === 'finRel') { S.fin.rel = v; S.err = null; }
  if (k === 'tag') { S.tagq = v; S.tagFor = e.target.dataset.id; }
  if (k === 'edit' && S.edit) { S.edit.val = v; S.edit.err = ''; }
  render({ reveal: k === 'pq' });
});
appEl.addEventListener('compositionend', e => e.target.dispatchEvent(new Event('input', { bubbles: true })));
appEl.addEventListener('change', e => {
  const k = e.target.dataset.chg;
  if (!k || mute || e.target.type === 'date') return; // date fields: see focusout
  CHG[k](e.target.dataset.id, e.target.value);
  if (e.target.nodeName === 'SELECT' && S.fe) S.fe = null;
  render();
  finFocus();
  const it = item(e.target.dataset.id);
  if (it && k === 'pos' && !S.err) e.target.value = it.pos == null ? '' : fmtPos(it.pos);
});
appEl.addEventListener('focusout', e => {
  const t = e.target;
  // Date fields report a change after every typed digit, so they are saved when they lose the focus.
  if (t.type === 'date' && !mute && t.value !== t.defaultValue) { CHG[t.dataset.chg](t.dataset.id, t.value); return render(); }
  if (e.target.id === 'edit' && S.edit) { commitEdit(true); render(); }
});
appEl.addEventListener('submit', e => {
  e.preventDefault();
  saveCap(false);
});
// Ctrl+V on a selected entry sets its link. Without a link in the real clipboard the mockup uses an invented one.
let pasteTimer;
function pasteTarget() {
  const el = document.activeElement;
  if (S.dialog || S.cap || el?.closest?.('#tools')) return null;
  if (S.pal) return S.pal.q.trim() ? item(S.pal.sel) ?? null : null;
  // The notice names the entry it asks a link for, even when the selection has moved on.
  return el?.matches?.('input,textarea,select') ? null : item(S.toast?.link) ?? item(S.sel) ?? null;
}
const expectsLink = t => !S.pal || S.toast?.link === t.id;
document.addEventListener('paste', e => {
  const t = pasteTarget();
  if (!t) return;
  const text = (e.clipboardData?.getData('text/plain') ?? '').trim();
  if (!isLink(text) && !expectsLink(t)) return;
  e.preventDefault(); clearTimeout(pasteTimer);
  setLink(t.id, isLink(text) ? text : fakeLink(t)); render();
});
const shift = (ids, cur, d) => { const at = ids.indexOf(cur); return ids[Math.max(0, Math.min(ids.length - 1, at < 0 ? 0 : at + d))] ?? null; };
document.addEventListener('keydown', e => {
  if (['Shift', 'Control', 'Alt', 'AltGraph', 'Meta'].includes(e.key) || S.dialog || e.target.closest?.('#tools')) return;
  const el = document.activeElement, field = el?.matches?.('input,textarea,select') ? el : null;
  const ctrl = e.ctrlKey || e.metaKey, k = e.key, low = k.toLowerCase();
  const go = fn => { e.preventDefault(); if (k !== 'Delete') disarm(); fn(); render({ reveal: true }); if (S.pal) focusLater('#pq'); finFocus(); };
  const sel = item(S.pal ? S.pal.sel : S.sel), free = !field || el.id === 'pq';

  if (el?.dataset && 'rel' in el.dataset && (k === 'ArrowUp' || k === 'ArrowDown')) return go(() => {
    const t = stepRel(el.value, k === 'ArrowUp' ? 1 : -1);
    if (el.id === 'edit') { S.edit.val = t; S.edit.err = ''; } else if (el.id === 'f-rel') { S.rtext = t; S.err = null; } else if (el.id === 'fin-rel') { S.fin.rel = t; S.err = null; } else { S.cap.rel = t; S.cap.err = null; }
  });
  if (el?.id === 'fin-rel') {
    if (k === 'Enter') return go(() => ACT.finClose(null, null, el));
    if (ctrl && low === 'z') return go(() => ACT.finUndo());
  }
  if (el?.id === 'f-rel' && k === 'Enter') return go(() => commitRel(false));
  if (k === 'Escape' && S.arm) return go(() => {});
  if (e.repeat && (k === 'Delete' && !field || el?.dataset?.act === 'del')) return e.preventDefault(); // holding the key down is no answer
  if (S.cap && ctrl && k === 'Enter') return go(() => saveCap(true));
  if (el?.id === 'fin-r') {
    if (k === 'Enter') return go(() => { const i = item(S.fin.id); CHG.finRating(i.id, el.value); if (!S.err) { S.fin = null; toast(`${item(i.id).title}: gesehen${item(i.id).rating == null ? '' : ', Note ' + fmtRating(item(i.id).rating)}`); } });
    if (ctrl && low === 'z') return go(() => ACT.finUndo());
  }
  if (el?.dataset?.inp === 'tag') {
    if (k === 'Enter' && S.tagq.trim()) return go(() => { const f = $('.sug .first', appEl); if (f) ACT.tagAdd(el.dataset.id, f.dataset.v); });
    if (k === 'Escape' && S.tagq) return go(() => { S.tagq = ''; });
  }
  if (k === 'Enter' && el?.id === 'f-title') return go(() => { CHG.title(el.dataset.id, el.value); S.fe = null; el.blur(); });
  if (k === 'Enter' && field && el.dataset.chg && el.nodeName === 'INPUT' && el.closest('.ed')) return go(() => { CHG[el.dataset.chg](el.dataset.id, el.value); if (!S.err) S.fe = null; });
  if (ctrl && k === 'Enter' && !S.pal && !S.cap && !field && sel) return go(() => ACT.next(sel.id));
  if (ctrl && low === 'k') return go(() => S.pal ? ACT.palClose() : ACT.palette());
  if (ctrl && low === 'e') return go(() => ACT.new());
  if (ctrl && '123'.includes(k) && !S.pal) return go(() => ACT.kind(null, KINDS[+k - 1][0]));
  if (ctrl && low === 'v') {
    const t = pasteTarget();
    if (t && expectsLink(t)) { clearTimeout(pasteTimer); pasteTimer = setTimeout(() => { setLink(t.id, fakeLink(t)); render(); }, 120); return; }
  }
  if (ctrl && low === 'z' && (!field || (el.id === 'pq' && !el.value))) return go(() => ACT.undo());
  if (ctrl && low === 'c' && sel && free && !String(getSelection()) && !(field && field.selectionStart !== field.selectionEnd)) return go(() => ACT.copy(sel.id));
  if (e.altKey && (k === 'ArrowUp' || k === 'ArrowDown') && sel) {
    if (sel.type !== 'series' || sel.se == null) return go(() => toast('Hier gibt es keine Folge zum Weiterzählen.'));
    return go(() => k === 'ArrowUp' ? ACT.inc(sel.id) : change(sel.id, i => { i.ep = Math.max(1, i.ep - 1); }, i => `${i.title}: jetzt S${i.se} F${i.ep}`));
  }
  if (S.pal) {
    if (k === 'Escape') return go(() => { S.pal = null; });
    if (k === 'ArrowDown' || k === 'ArrowUp') return go(() => { S.pal.sel = shift(palIds(), S.pal.sel, k === 'ArrowDown' ? 1 : -1); });
    if (k === 'Enter' && S.pal.sel) return go(() => {
      if (!sel) return ACT.palExtra(null, S.pal.sel);
      if (!ctrl && sel.link) return ACT.copy(sel.id);
      ACT.palOpen(sel.id); render(); focusLater('#f-pos', true);
    });
    return;
  }
  if (el?.id === 'edit' && S.edit) {
    if (k === 'Enter') return go(() => commitEdit(false));
    if (k === 'Escape') return go(() => { S.edit = null; });
  }
  if (k === 'Escape') return go(() => {
    if (S.tl) S.tl = false;
    else if (S.menu) S.menu = false;
    else if (S.fin) ACT.finClose();
    else if (S.cap) S.cap = null;
    else if (S.fe) { S.fe = null; S.err = null; S.tagq = ''; }
    else if (field?.dataset.chg && field.nodeName !== 'SELECT' && (field.value !== field.defaultValue || S.err)) { mute = true; field.value = field.defaultValue; field.blur(); mute = false; S.err = null; }
    else if (S.open) { S.open = null; S.err = null; } else if (field) el.blur();
    else if (S.q) ACT.clearQ();
  });
  if (!field) {
    if ((k === 'ArrowLeft' || k === 'ArrowRight') && tabKeys() && !ctrl && !e.altKey && !e.shiftKey) return go(() => stepTab(k === 'ArrowRight' ? 1 : -1));
    if (k === 'ArrowDown' || k === 'ArrowUp') return go(() => { if (el?.matches?.('button')) el.blur(); /* or Enter would press it again */ S.sel = shift(reachable(), S.sel, k === 'ArrowDown' ? 1 : -1); if (S.open) S.open = S.sel; });
    if (k === 'Enter' && !(el?.matches?.('button') && el.closest('#app')) && sel) return go(() => { ACT.open(sel.id); render(); focusLater('#f-pos', true); });
    if (k === 'Delete' && sel) return go(() => ACT.del(sel.id));
    // Typing a digit on a selected entry starts editing its position, like in a spreadsheet.
    if (/^\d$/.test(k) && !ctrl && !e.altKey && sel && waits(sel) && $('.ln.sel [data-act=editRel]', appEl)) { e.preventDefault(); return startEdit(sel.id, 'rel', k); }
    if (/^\d$/.test(k) && !ctrl && !e.altKey && sel && editable(sel) && visible().includes(sel.id)) { e.preventDefault(); return startEdit(sel.id, 'table', k); }
  }
});

/* ---------- mockup controls ---------- */
function settle() { document.activeElement?.blur?.(); render(); saveHash(); }
const segm = (name, cur, opts) => `<span class="tseg" role="group">${opts.map(([v, l]) => `<button data-tool="${name}" data-v="${v}" aria-pressed="${cur === v}">${l}</button>`).join('')}</span>`;
function renderTools() {
  mount($('#tools'), `<div class="tr1"><span class="tl">Design</span>${segm('look', LOOK.id, LOOKS.map(l => [l.id, l.name]))}</div>
    <div class="tr1"><span class="say"><b>${LOOK.name}:</b> ${LOOK.say}</span><span class="sp"></span>${segm('width', S.width, [['wide', 'breit'], ['mid', 'mittel'], ['narrow', 'schmal']])}${segm('data', S.data, [['normal', 'normal'], ['long', 'lange Titel'], ['many', '630 Einträge'], ['empty', 'leer']])}<button class="tbtn opt" data-tool="opt" data-v="home" aria-pressed="${OPT.home}">„Heute“</button><button class="tbtn opt" data-tool="opt" data-v="covers" aria-pressed="${OPT.covers}">Cover</button><button class="tbtn" data-tool="dialog" data-v="colours">Farben</button><button class="tbtn" data-tool="dialog" data-v="keys">Tasten</button></div>`);
}
const KEYS = [['Strg+K', 'Suchen oder merken, von überall. Darin: Enter kopiert den Link, Strg+Enter öffnet den Eintrag'], ['↑ ↓', 'Eintrag wählen'], ['← →', 'Tab wechseln. Jeder Tab merkt sich, wo du warst'], ['Mausrad', 'Über den Tabs: Tab wechseln'], ['Ziffer', 'Position des gewählten Eintrags ändern: einfach lostippen, dann Enter. Unter „Demnächst“ und „Wartet auf Folgen“ ändert das den Termin'], ['↑ ↓ im Terminfeld', 'Einen Monat oder Tag vor und zurück'], ['Enter', 'Eintrag öffnen'], ['Strg+1 / 2 / 3', 'Beides / Filme / Serien'], ['Strg+C', 'Link des gewählten Eintrags kopieren'], ['Strg+V', 'Neuen Link beim gewählten Eintrag einfügen. Liegt kein Link in deiner Zwischenablage, nimmt der Entwurf einen erfundenen'], ['Alt+↑ / Alt+↓', 'Folge vor / zurück'], ['Strg+E', 'Neuen Titel eintragen. In der App wäre das Strg+N, im Browser ist die Kombination belegt'], ['Strg+Enter', 'Nächster Schritt: Anfangen, Fertig gesehen, Weiterschauen, Noch mal schauen. Im Fenster „Neuer Titel“: speichern und den nächsten eintragen'], ['Entf', 'Löschen, zur Bestätigung noch einmal drücken'], ['Strg+Z', 'Rückgängig'], ['Esc', 'Schließen']];
function showDialog(kind) {
  S.dialog = kind;
  const d = $('#dlg');
  d.innerHTML = kind === 'colours' ? coloursHtml()
    : `<h2>Tastenkürzel im Entwurf</h2><table>${KEYS.map(([k, t]) => `<tr><th><kbd>${k}</kbd></th><td>${t}</td></tr>`).join('')}</table>`;
  d.innerHTML += '<form method="dialog"><button class="tbtn strong">Schließen</button></form>';
  d.showModal();
}
$('#dlg').addEventListener('close', () => { S.dialog = null; });
$('#tools').addEventListener('click', e => {
  const b = e.target.closest('[data-tool]');
  if (!b) return;
  const v = b.dataset.v;
  switch (b.dataset.tool) {
    case 'width': S.width = v; fit(); break;
    case 'look': setLook(v); settle(); break;
    case 'opt': setOption(v); settle(); break;
    case 'data': S.data = v; resetView(); settle(); break;
    case 'dialog': showDialog(v); break;
  }
});

/* ---------- window size and start ---------- */
const PX = { wide: 1500, mid: 820, narrow: 400 };
function fit() { $('#win').style.width = `min(100%, ${PX[S.width]}px)`; measure(); settle(); }
function measure() {
  const w = $('#win').clientWidth;
  if (w === S.px) return false;
  S.px = w; S.w = w >= 1000 ? 'wide' : w >= 640 ? 'mid' : 'narrow';
  return true;
}
new ResizeObserver(() => { if (measure()) render(); }).observe($('#win'));
function saveHash() { try { history.replaceState(null, '', `#w=${S.width}&d=${S.data}&st=${LOOK.id}${OPT.home ? '&h=1' : ''}${OPT.covers ? '&c=1' : ''}`); } catch { /* not allowed on some file:// setups */ } }
// Pasting the address with another ending into an open tab does not reload the page by itself.
window.addEventListener('hashchange', () => location.reload());
const urlHash = new URLSearchParams(location.hash.slice(1));
if (PX[urlHash.get('w')]) S.width = urlHash.get('w');
if (DATA[urlHash.get('d')]) S.data = urlHash.get('d');
resetView();
fit();
