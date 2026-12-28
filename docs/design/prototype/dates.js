'use strict';
/* Release dates. A date is "2027-03" (month only) or "2027-03-14".
   An entry carries rel = { d, ack }. "Coming" and "newly released" are derived, never stored as a status. */
const MON = ['Januar', 'Februar', 'März', 'April', 'Mai', 'Juni', 'Juli', 'August', 'September', 'Oktober', 'November', 'Dezember'];
const WDAY = ['Sonntag', 'Montag', 'Dienstag', 'Mittwoch', 'Donnerstag', 'Freitag', 'Samstag'];
const pad = n => String(n).padStart(2, '0');
const lastDay = (y, m) => new Date(Date.UTC(y, m, 0)).getUTCDate();
const relEnd = d => d.length === 7 ? `${d}-${pad(lastDay(+d.slice(0, 4), +d.slice(5)))}` : d;
// Only a month is known: it counts as released when the month is over. Until then it says "diesen Monat".
const outDate = d => d.length === 7 ? relEnd(d) < TODAY : d <= TODAY;
const waits = i => i.status === 'watchlist' || i.status === 'awaiting';
const isNew = i => waits(i) && !!i.rel && outDate(i.rel.d) && !i.rel.ack;
const isSoon = i => waits(i) && !!i.rel && !outDate(i.rel.d);
const cmpRel = (a, b) => relEnd(a).localeCompare(relEnd(b)) || b.length - a.length;
const byDate = l => [...l].sort((a, b) => cmpRel(a.rel.d, b.rel.d) || a.title.localeCompare(b.title, 'de'));

const monthName = d => `${MON[+d.slice(5, 7) - 1]} ${d.slice(0, 4)}`;
const fmtRel = d => d.length === 7 ? monthName(d) : fmtDate(d);
const relIn = d => !d ? '' : d.length === 7 ? `${d.slice(5)}/${d.slice(0, 4)}` : fmtDate(d);
const wday = d => WDAY[new Date(d + 'T00:00Z').getUTCDay()];
const relLong = d => d.length === 7 ? `${monthName(d)}, Tag offen` : `${wday(d)}, ${+d.slice(8)}. ${monthName(d)}`;
function relAway(d) {
  if (d.length === 7) {
    const n = (+d.slice(0, 4) - +TODAY.slice(0, 4)) * 12 + +d.slice(5) - +TODAY.slice(5, 7);
    return n < 0 ? 'erschienen' : n === 0 ? 'diesen Monat' : n === 1 ? 'nächsten Monat' : `in ${n} Monaten`;
  }
  const n = Math.round((Date.parse(d) - Date.parse(TODAY)) / 864e5);
  if (n < 0) return n === -1 ? 'seit gestern' : n > -14 ? `seit ${-n} Tagen` : `seit ${Math.round(-n / 7)} Wochen`;
  return n === 0 ? 'heute' : n === 1 ? 'morgen' : n < 14 ? `in ${n} Tagen` : n < 60 ? `in ${Math.round(n / 7)} Wochen` : `in ${Math.round(n / 30.4)} Monaten`;
}
// What a series is waiting for follows from its episode: "S4 F1" means season 4.
const awaited = i => i.type !== 'series' || i.se == null ? '' : i.ep === 1 ? `Staffel ${i.se}` : `Staffel ${i.se}, Folge ${i.ep}`;
const whatOut = i => i.status === 'awaiting' && awaited(i) ? `${awaited(i)} ist da` : i.type === 'movie' ? 'Der Film ist da' : 'Die Serie ist da';

const badRel = t => /^\s*\d{4}\s*$/.test(t) ? `Der Monat fehlt noch, zum Beispiel 3/${t.trim()}.` : 'Bitte mindestens Monat und Jahr, zum Beispiel 3/27, März oder 14.3.27.';
const addDays = (d, n) => new Date(Date.parse(d) + n * 864e5).toISOString().slice(0, 10);
const addMonths = (d, n) => { const k = +d.slice(0, 4) * 12 + +d.slice(5, 7) - 1 + n; return `${Math.floor(k / 12)}-${pad(k % 12 + 1)}`; };
/* Accepts what people type: 3, 3/27, März, 14.3., 14/3/27, 14. März 2027, morgen.
   Without a year the next possible one is meant. undefined = not understood, null = empty. */
function parseRel(text) {
  const v = norm(text.trim()).replace(/\s+/g, ' ').replace('mae', 'ma').replace('mrz', 'marz');
  if (!v) return null;
  if (v === 'heute' || v === 'morgen') return addDays(TODAY, v === 'heute' ? 0 : 1);
  let d, m, y, x;
  if ((x = /^(?:(\d{1,2})\.? ?)?([a-z]{3,})\.?(?: ?(\d{4}|\d{2}))?$/.exec(v))) { d = x[1]; m = MON.findIndex(n => norm(n).startsWith(x[2])) + 1; y = x[3]; }
  else if ((x = /^(\d{4})-(\d{1,2})(?:-(\d{1,2}))?$/.exec(v))) [, y, m, d] = x;
  else if ((x = /^(\d{1,2})$/.exec(v))) m = x[1];
  else if ((x = /^(\d{1,2}) ?[-./ ] ?(\d{1,2}) ?[-./ ] ?(\d{4}|\d{2})$/.exec(v))) [, d, m, y] = x;
  // "3/27" is month and year, "14.3" or "3/4" is day and month.
  else if ((x = /^(\d{1,2}) ?[-./ ] ?(\d{1,2})\.?$/.exec(v)) && +x[2] <= 12) [, d, m] = x;
  else if ((x = /^(\d{1,2}) ?[-./ ] ?(\d{4}|\d{2})$/.exec(v))) [, m, y] = x;
  else return undefined;
  m = +m;
  if (m < 1 || m > 12) return undefined;
  const [ty, tm] = [+TODAY.slice(0, 4), +TODAY.slice(5, 7)];
  if (y == null) y = (d ? `${ty}-${pad(m)}-${pad(+d)}` < TODAY : m < tm) ? ty + 1 : ty;
  else y = y.length === 2 ? 2000 + +y : +y;
  if (y < 1900 || y > 2100) return undefined;
  if (d == null) return `${y}-${pad(m)}`;
  return +d >= 1 && +d <= lastDay(y, m) ? `${y}-${pad(m)}-${pad(+d)}` : undefined;
}
// Arrow keys in a date field: one month or one day further, depending on what is there.
function stepRel(text, n) {
  const d = parseRel(text);
  if (d === undefined) return text;
  return relIn(d === null ? addMonths(TODAY, n > 0 ? 1 : 0) : d.length === 7 ? addMonths(d, n) : addDays(d, n));
}

/* ---------- entering a date ---------- */
function relHint(text) {
  const d = parseRel(text);
  if (d === null) return '<span class="rh">z. B. 3/27, März oder 14.3.27</span>';
  if (d === undefined) return `<span class="rh">${/^\s*\d{4}\s*$/.test(text) ? 'Der Monat fehlt noch' : 'z. B. 3/27, März oder 14.3.27'}</span>`;
  return `<span class="rh ok">${relLong(d)}${outDate(d) ? ', schon erschienen' : `, ${relAway(d)}`}</span>`;
}
const relInput = (text, attrs, err = '') => `<input ${attrs} data-ctl data-rel value="${esc(text)}" placeholder="falls bekannt"${err ? ' class="bad"' : ''} aria-label="Erscheinungstermin" autocomplete="off">`;
const relField = (text, attrs, err = '') => `<div class="reled">${relInput(text, attrs, err)}${err ? `<span class="er" role="alert">${err}</span>` : relHint(text)}</div>`;
// Date inside a row: a click turns it into a field, the same everywhere.
const relCell = (i, text, dim) => S.edit?.id === i.id && S.edit.where === 'rel'
  ? `<span class="ped relped"><input id="edit" data-ctl data-rel data-inp="edit" class="${S.edit.err ? 'bad' : ''}" value="${esc(S.edit.val)}" placeholder="z. B. 3/27" aria-label="Termin" autocomplete="off"><span class="relpop">${S.edit.err ? `<span class="er" role="alert">${S.edit.err}</span>` : relHint(S.edit.val)}</span></span>`
  : `<button class="${cls('pos', !i.rel && 'none', dim && 'dim')}" data-act="editRel" data-id="${i.id}" title="Termin ändern (Eintrag wählen und Zahl tippen)">${text}</button>`;

/* ---------- "Demnächst" ---------- */
const newPill = i => isNew(i) ? '<span class="pill">neu</span>' : '';
const noDate = i => i.status === 'awaiting' && !i.rel;
const dateMode = () => tableWidth() >= 1000 ? 'wide' : tableWidth() >= 600 ? 'mid' : 'narrow';
// Newly released first, then one group per month, at the end the series that wait without a date.
function dateGroups(l) {
  const soon = byDate(l.filter(isSoon)), by = new Map();
  for (const i of soon) { const k = i.rel.d.slice(0, 7); by.set(k, [...(by.get(k) ?? []), i]); }
  return [['new', byDate(l.filter(isNew)).reverse()], ...(dateMode() === 'narrow' ? [['next', soon]] : by), ['none', l.filter(noDate).sort((a, b) => a.title.localeCompare(b.title, 'de'))]].filter(([, x]) => x.length);
}
function dateRow(i, mode) {
  const d = i.rel?.d, fresh = isNew(i), full = fresh || mode === 'narrow';
  const day = !d ? 'Termin' : full ? fmtRel(d) : d.length === 7 ? 'Tag offen' : `${wday(d).slice(0, 2)}, ${d.slice(8)}.${d.slice(5, 7)}.`;
  const [go, icon] = NEXT[i.status], small = mode === 'mid';
  const acts = fresh ? `<button class="btn small" data-act="next" data-id="${i.id}" title="${go} (Strg+Enter)" aria-label="${go}">${ic(icon)}${small ? '' : go}</button><button class="${small ? 'icon' : 'btn small ghost'}" data-act="hide" data-id="${i.id}" title="Hinweis ausblenden, der Eintrag bleibt" aria-label="Hinweis ausblenden">${small ? ic('close') : 'Ausblenden'}</button>` : '';
  return `<div class="${cls('ln dr', fresh && 'fresh', S.sel === i.id && 'sel')}" data-k="${i.type}" data-act="open" data-id="${i.id}">${kindIcon(i)}<span class="t" title="${esc(i.title)}"><span>${esc(i.title)}</span>${favMark(i)}</span>
    <span class="d-what">${i.status === 'awaiting' ? (small && i.ep > 1 ? `S${i.se} F${i.ep}` : awaited(i)) || 'Neue Folgen' : 'Merkliste'}</span><span class="d-day">${relCell(i, day, d?.length === 7 && !full)}</span><span class="d-in">${d ? relAway(d) : ''}</span><span class="d-act">${acts}${copyBtn(i)}</span></div>`;
}
function dateList(gs) {
  const mode = dateMode(), dated = gs.some(([k]) => k !== 'none');
  let year = TODAY.slice(0, 4);
  // The year is only named where it changes.
  const label = k => { if (k === 'new') return 'Neu erschienen'; if (k === 'next') return 'Kommt'; const y = k.slice(0, 4), t = y === year ? MON[+k.slice(5) - 1] : monthName(k); year = y; return t; };
  return `${dated ? '' : '<div class="empty"><h3>Keine Termine</h3><p>Trage bei einem Titel von der Merkliste oder unter „Wartet auf Folgen“ ein, wann er erscheint.</p></div>'}<div class="tb1 dl m-${mode}">${gs.map(([k, l]) => k === 'none'
    ? `<section class="nod"><button class="fold" data-act="shut" data-v="none" aria-expanded="${!S.shut.none}">${ic('down', S.shut.none ? 'shut' : '')}Wartet, ohne Termin <span class="n">${l.length}</span></button><div>${S.shut.none ? '' : l.map(i => dateRow(i, mode)).join('')}</div></section>`
    : `<section><div class="${cls('dh2', k === 'new' && 'isnew')}">${label(k)}</div><div>${l.map(i => dateRow(i, mode)).join('')}</div></section>`).join('')}</div>`;
}
