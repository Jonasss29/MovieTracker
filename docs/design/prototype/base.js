'use strict';

/* ---------- helpers ---------- */
const $ = (s, r = document) => r.querySelector(s);
const esc = s => String(s).replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
const norm = s => s.toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '');
const statusLabel = id => STATUS.find(s => s.id === id).label;
const domain = l => { try { return new URL(l).hostname; } catch { return l; } };
const num1 = new Intl.NumberFormat('de-DE', { minimumFractionDigits: 1, maximumFractionDigits: 1 });
const fmtRating = r => num1.format(r / 10);
const fmtPos = p => `${Math.floor(p / 3600)}:${String(Math.floor(p / 60) % 60).padStart(2, '0')}:${String(p % 60).padStart(2, '0')}`;
const fmtDate = d => d ? d.split('-').reverse().join('.') : '';
function ago(d) {
  if (!d) return '';
  const days = Math.round((Date.parse(TODAY) - Date.parse(d)) / 864e5);
  if (days <= 0) return 'heute';
  if (days === 1) return 'gestern';
  if (days < 14) return `vor ${days} Tagen`;
  if (days < 60) return `vor ${Math.round(days / 7)} Wochen`;
  return `vor ${Math.round(days / 30.4)} Monaten`;
}
function parsePos(v) {
  v = v.trim();
  if (!v) return null;
  const m = /^(?:(\d{1,2}):)?([0-5]?\d):([0-5]\d)$/.exec(v);
  return m ? (+(m[1] || 0)) * 3600 + (+m[2]) * 60 + (+m[3]) : undefined;
}

const PATHS = {
  movie: '<rect x="3" y="5" width="18" height="14" rx="2"/><path d="M7.5 5v14M16.5 5v14M3 12h4.5M16.5 12H21"/>',
  series: '<rect x="3" y="7" width="18" height="12" rx="2"/><path d="m8.5 3 3.5 4 3.5-4"/>',
  search: '<circle cx="11" cy="11" r="6.5"/><path d="m16 16 4.5 4.5"/>',
  copy: '<rect x="9" y="9" width="11" height="11" rx="2"/><path d="M15 9V6a2 2 0 0 0-2-2H6a2 2 0 0 0-2 2v7a2 2 0 0 0 2 2h3"/>',
  plus: '<path d="M12 5v14M5 12h14"/>',
  minus: '<path d="M5 12h14"/>',
  close: '<path d="m6 6 12 12M18 6 6 18"/>',
  paste: '<path d="M9 5H6.5A1.5 1.5 0 0 0 5 6.5v12A1.5 1.5 0 0 0 6.5 20h11a1.5 1.5 0 0 0 1.5-1.5v-12A1.5 1.5 0 0 0 17.5 5H15"/><rect x="9" y="3" width="6" height="4" rx="1"/><path d="M12 10.5v6M9.5 14l2.5 2.5 2.5-2.5"/>',
  all: '<path d="M4 7h16M4 12h16M4 17h10"/>',
  play: '<path d="M8 5.5v13l10-6.5z"/>',
  check: '<path d="m5 12.5 4.5 4.5L19 7.5"/>',
  again: '<path d="M5 12a7 7 0 1 0 2.2-5.1M5 4.5V8h3.5"/>',
  date: '<rect x="4" y="5.5" width="16" height="14.5" rx="2"/><path d="M4 10h16M8.5 3.5v4M15.5 3.5v4"/>',
  bell: '<path d="M6.5 16.5V11a5.5 5.5 0 0 1 11 0v5.5l1.5 2H5zM10 21h4"/>',
  edit: '<path d="M5 19l.8-3.6L16 5.2a1.6 1.6 0 0 1 2.3 0l.5.5a1.6 1.6 0 0 1 0 2.3L8.6 18.2z"/>',
  pin: '<path d="M9 4h6l-.8 6L17 13v2H7v-2l2.8-3zM12 15v5"/>',
  back: '<path d="M14.5 5.5 8 12l6.5 6.5"/>',
  down: '<path d="m6 9.5 6 6 6-6"/>',
  star: '<path d="m12 3.8 2.5 5.2 5.7.8-4.1 4 1 5.7-5.1-2.7-5.1 2.7 1-5.7-4.1-4 5.7-.8z"/>',
  trash: '<path d="M5 7h14M10 7V4.5h4V7M7 7l.8 12.5h8.4L17 7"/>',
  open: '<path d="M14 4h6v6M20 4l-9 9M18 14v5a1 1 0 0 1-1 1H5a1 1 0 0 1-1-1V7a1 1 0 0 1 1-1h5"/>',
  more: '<circle cx="12" cy="5.5" r="1.2"/><circle cx="12" cy="12" r="1.2"/><circle cx="12" cy="18.5" r="1.2"/>',
  list: '<path d="M4 6.5h16M4 12h16M4 17.5h16"/>',
  split: '<rect x="3.5" y="5" width="17" height="14" rx="2"/><path d="M14 5v14"/>',
};
const ic = (n, cls = '') => `<svg class="ic ${cls}" viewBox="0 0 24 24" aria-hidden="true">${PATHS[n]}</svg>`;

/* ---------- shared pieces ---------- */
const kindIcon = i => OPT.covers ? thumb(i) : `<span class="kind" title="${i.type === 'movie' ? 'Film' : 'Serie'}">${ic(i.type)}</span>`;
function progress(i) {
  const p = [];
  if (i.type === 'series' && i.se != null) p.push(`S${i.se} F${i.ep}`);
  if (i.pos != null) p.push(fmtPos(i.pos));
  return p.join(' · ');
}
const canInc = i => i.type === 'series' && i.se != null && ['watching', 'paused', 'awaiting'].includes(i.status);
const incBtn = (i, text = '+1') => canInc(i) ? `<button class="mini" data-act="inc" data-id="${i.id}" title="Nächste Folge (Alt+↑)" aria-label="Folge plus eins">${text}</button>` : '';
const copyBtn = i => i.link ? `<button class="icon" data-act="copy" data-id="${i.id}" title="Link kopieren (Strg+C)" aria-label="Link kopieren">${ic('copy')}</button>` : '<span class="icon ph"></span>';
const rating = i => i.rating == null ? '' : `<span class="rate">${fmtRating(i.rating)}</span>`;
const favMark = i => i.fav ? ic('star', 'fill') : '';
const tagSel = () => `<select data-chg="tag" aria-label="Tag filtern" class="${S.tag ? 'on' : ''}"><option value="">Alle Tags</option>${allTags().map(t => `<option${S.tag === t ? ' selected' : ''}>${esc(t)}</option>`).join('')}</select>`;
const favBtn = () => `<button class="icon tog ${S.fav ? 'on' : ''}" data-act="favFilter" aria-pressed="${S.fav}" title="Nur Favoriten" aria-label="Nur Favoriten">${ic('star')}</button>`;
const splitBtn = () => `<button class="icon tog split ${S.pin ? 'on' : ''}" data-act="pin" aria-pressed="${S.pin}" title="${S.pin ? 'Fenster nicht mehr teilen' : 'Fenster teilen: Der gewählte Eintrag bleibt rechts offen'}" aria-label="Fenster teilen">${ic('split')}</button>`;
const cls = (...c) => c.filter(Boolean).join(' ');
/* ---------- year and note ---------- */
const NOYEAR = 'Bitte vierstellig eingeben, zum Beispiel 2019.';
function parseYear(v) {
  v = v.trim();
  if (!v) return null;
  return /^\d{4}$/.test(v) && +v >= 1880 && +v <= +TODAY.slice(0, 4) + 10 ? +v : undefined;
}
// "Salzgrenze (1987)" is title and year. Without brackets it may be part of the title, so the window only offers it.
function splitYear(t) {
  const x = /^(.*\S)\s*\((\d{4})\)\s*$/.exec(t), y = x && parseYear(x[2]);
  return y ? [x[1], y] : [t, null];
}
const looseYear = t => { const x = /^(.*\S)\s+(\d{4})\s*$/.exec(t), y = x && parseYear(x[2]); return y ? [x[1], y] : null; };
const yearCol = () => tw() === 'wide';
const yearText = i => i.year ? `<span class="yr">${i.year}</span>` : '';
const yearCell = i => S.edit?.id === i.id && S.edit.where === 'year'
  ? `<span class="ped yped"><input id="edit" data-ctl data-inp="edit" class="${S.edit.err ? 'bad' : ''}" value="${esc(S.edit.val)}" placeholder="Jahr" inputmode="numeric" maxlength="4" aria-label="Jahr" autocomplete="off">${S.edit.err ? `<span class="er" role="alert">${S.edit.err}</span>` : ''}</span>`
  : `<button class="${cls('pos quiet', !i.year && 'none')}" data-act="editYear" data-id="${i.id}" title="${i.type === 'series' ? 'Startjahr' : 'Jahr'} ändern">${i.year ?? 'Jahr'}</button>`;
const titleBit = (i, ...more) => `<span class="tln"><span>${esc(i.title)}</span>${more[0] ?? ''}${favMark(i)}${more.slice(1).join('')}</span>`;
const noteBit = i => i.notes ? `<span class="nt" title="${esc(i.notes)}">${esc(i.notes)}</span>` : '';
// Narrow window: year and note stand below the title, so they do not cut it.
const subBit = i => {
  const st = stand(i), p = [S.status === 'all' ? statusLabel(i.status) : '', st && `<span class="sttx">${st}</span>`, S.status === 'watched' && i.seen ? fmtDate(i.seen) : '', i.year, ((n) => n && '<span class="nte">' + esc(n) + '</span>')(i.notes || (S.status === 'watchlist' ? i.tags.join(', ') : ''))].filter(Boolean);
  return p.length ? `<span class="sb">${p.join('<i>·</i>')}</span>` : '';
};

/* ---------- rendering ---------- */
// Small DOM patcher: keeps focus, caret and scroll positions, and lets CSS animate only new nodes.
const same = (a, b) => a.nodeType === b.nodeType && a.nodeName === b.nodeName && (a.nodeType !== 1 || a.dataset.key === b.dataset.key);
function patch(a, b) {
  if (a.nodeType !== 1) { if (a.data !== b.data) a.data = b.data; return; }
  for (const { name, value } of [...b.attributes]) if (a.getAttribute(name) !== value) a.setAttribute(name, value);
  for (const { name } of [...a.attributes]) if (!b.hasAttribute(name)) a.removeAttribute(name);
  const bv = 'value' in b ? b.value : null;
  const ac = [...a.childNodes], bc = [...b.childNodes];
  bc.forEach((n, i) => { const o = ac[i]; if (!o) a.append(n); else if (same(o, n)) patch(o, n); else o.replaceWith(n); });
  ac.slice(bc.length).forEach(n => n.remove());
  if (a.matches('input,textarea,select') && a.value !== bv && ('ctl' in a.dataset || document.activeElement !== a || a.nodeName === 'SELECT')) a.value = bv;
}
function mount(root, html) {
  const t = document.createElement('template');
  t.innerHTML = html.replace(/>\s+</g, '><').trim();
  const b = root.cloneNode(false);
  b.append(t.content);
  patch(root, b);
}
