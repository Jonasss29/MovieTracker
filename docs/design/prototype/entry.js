'use strict';

/* ---------- next natural step for each state ---------- */
const NEXT = {
  watchlist: ['Anfangen', 'play', 'watching'], watching: ['Fertig gesehen', 'check', 'watched'], paused: ['Weiterschauen', 'play', 'watching'],
  awaiting: ['Weiterschauen', 'play', 'watching'], watched: ['Noch mal schauen', 'again', 'watching'], dropped: ['Doch weiter', 'play', 'watching'],
};
const nextBtn = i => `<button class="icon nx" data-act="next" data-id="${i.id}" title="${NEXT[i.status][0]} (Strg+Enter)" aria-label="${NEXT[i.status][0]}">${ic(NEXT[i.status][1])}</button>`;
function goNext(id) {
  const i = item(id), to = NEXT[i.status][2];
  if (to === 'watched') return finish(id);
  change(id, x => {
    if (x.status === 'watched') { x.pos = null; if (x.type === 'series') { x.se = 1; x.ep = 1; } }
    if (x.type === 'series') { x.se ??= 1; x.ep ??= 1; }
    x.status = to; x.since = TODAY; x.seen = TODAY; x.rel = null;
  }, x => `${x.title}: ${statusLabel(to)}`);
}
// Finishing saves at once. The bar only offers what is optional: date, rating, "more episodes to come".
function finish(id) {
  const depth = S.undo.length;
  change(id, x => { x.status = 'watched'; x.since = TODAY; x.seen = TODAY; x.pos = null; x.rel = null; x.views = [TODAY, ...x.views]; });
  S.toast = null;
  S.fin = { id, depth };
}
function finBar() {
  const i = S.fin && item(S.fin.id);
  if (!i) return '';
  const end = `<button class="btn" data-act="finUndo">Rückgängig</button><button class="btn dark" data-act="finClose">Passt</button>${S.err?.f === 'fin' ? `<span class="er">${S.err.msg}</span>` : ''}`;
  if (S.fin.wait) {
    const [se, ep] = S.fin.from, opt = (s, e, l) => `<button type="button" data-act="finFor" data-id="${i.id}" data-v="${s}.${e}" aria-pressed="${i.se === s && i.ep === e}">${l}</button>`;
    return `<div class="fin" role="status" data-key="wait-${i.id}">${ic('date')}<b>${esc(i.title)}</b><span>wartet auf</span><span class="seg">${opt(se + 1, 1, `Staffel ${se + 1}`)}${opt(se, ep + 1, `Folge ${ep + 1}`)}</span>
      <label>Termin <input id="fin-rel" data-ctl data-rel data-inp="finRel" value="${esc(S.fin.rel)}" placeholder="falls bekannt" autocomplete="off"></label>${S.fin.rel ? relHint(S.fin.rel) : ''}${end}</div>`;
  }
  return `<div class="fin" role="status" data-key="fin-${i.id}">${ic('check')}<b>${esc(i.title)}</b><span>gesehen am</span><input type="date" data-chg="finDate" data-id="${i.id}" value="${i.views[0] ?? ''}" aria-label="Gesehen am">
    <label>Note <input id="fin-r" data-chg="finRating" data-id="${i.id}" value="${val(i, 'fin', i.rating == null ? '' : fmtRating(i.rating))}" placeholder="0–10" autocomplete="off" inputmode="decimal"></label>
    ${i.type === 'series' ? `<button class="btn" data-act="finWait" data-id="${i.id}" title="Alles Erschienene gesehen, neue Folgen kommen noch">Es kommen noch Folgen</button>` : ''}${end}</div>`;
}

/* ---------- editors ---------- */
const er = (i, f) => S.err && S.err.id === i.id && S.err.f === f ? `<span class="er" role="alert">${S.err.msg}</span>` : '';
const val = (i, f, v) => S.err && S.err.id === i.id && S.err.f === f ? esc(S.err.val) : v; // keeps a refused input visible
const bad = (i, f) => S.err && S.err.id === i.id && S.err.f === f ? ' class="bad"' : '';
const stepper = (i, f, label) => `<div class="fld"><span class="lb">${label}</span><span class="step"><button class="icon" data-act="step" data-id="${i.id}" data-f="${f}" data-v="-1" aria-label="${label} minus eins">${ic('minus')}</button><input id="f-${f}" inputmode="numeric" data-chg="${f}" data-id="${i.id}" value="${i[f] ?? ''}" aria-label="${label}"><button class="icon" data-act="step" data-id="${i.id}" data-f="${f}" data-v="1" aria-label="${label} plus eins">${ic('plus')}</button></span></div>`;
const posField = i => `<div class="fld"><span class="lb">Position</span><input id="f-pos" data-chg="pos" data-id="${i.id}" value="${val(i, 'pos', i.pos == null ? '' : fmtPos(i.pos))}" placeholder="h:mm:ss"${bad(i, 'pos')} aria-label="Position" autocomplete="off">${er(i, 'pos')}</div>`;
const standEd = i => `<div class="flds">${i.type === 'series' ? stepper(i, 'se', 'Staffel') + stepper(i, 'ep', 'Folge') : ''}${i.status === 'awaiting' ? '' : posField(i)}</div>`;
const statusEd = i => `<select id="f-status" data-chg="status" data-id="${i.id}" aria-label="Status">${STATUS.filter(s => s.id !== 'awaiting' || i.type === 'series').map(s => `<option value="${s.id}"${s.id === i.status ? ' selected' : ''}>${s.label}</option>`).join('')}</select>`;
const ratingEd = i => `<input id="f-rating" data-chg="rating" data-id="${i.id}" value="${val(i, 'rating', i.rating == null ? '' : fmtRating(i.rating))}" placeholder="0–10, leer = keine"${bad(i, 'rating')} aria-label="Note von 0 bis 10" autocomplete="off" inputmode="decimal">${er(i, 'rating')}`;
const typeEd = i => `<span class="seg" role="group" aria-label="Typ">${[['movie', 'Film'], ['series', 'Serie']].map(([v, l]) => `<button type="button" data-act="type" data-id="${i.id}" data-v="${v}" aria-pressed="${i.type === v}">${l}</button>`).join('')}</span>`;
const titleEd = i => `<textarea id="f-title" class="ttl" rows="1" data-chg="title" data-id="${i.id}" aria-label="Titel">${esc(i.title)}</textarea>`;
const notesEd = i => `<input id="f-notes" data-chg="notes" data-id="${i.id}" value="${esc(i.notes)}" placeholder="kurz, steht auch in der Liste" aria-label="Notiz" autocomplete="off">`;
const miscEd = i => `<textarea id="f-misc" class="grow" data-chg="misc" data-id="${i.id}" rows="4" placeholder="Alles Weitere, steht nur hier" aria-label="Sonstiges">${esc(i.misc)}</textarea>`;
const yearEd = i => `<input id="f-year" data-chg="year" data-id="${i.id}" value="${val(i, 'year', i.year ?? '')}" placeholder="Jahr"${bad(i, 'year')} inputmode="numeric" maxlength="4" aria-label="Jahr" autocomplete="off">${er(i, 'year')}`;
const linkBtns = i => `<div class="lbtn">${i.link ? `<button class="btn pri" data-act="copy" data-id="${i.id}">${ic('copy')}Kopieren</button>` : ''}<button class="btn" data-act="paste" data-id="${i.id}" title="Link aus der Zwischenablage übernehmen, ersetzt den alten (Strg+V)">${ic('paste')}Einfügen</button>${i.link ? `<button class="btn" data-act="openLink" data-id="${i.id}">${ic('open')}Öffnen</button>` : ''}</div>`;
const linkInput = i => `<input id="f-link" data-chg="link" data-id="${i.id}" value="${val(i, 'link', esc(i.link))}" placeholder="https:// …"${bad(i, 'link')} aria-label="Link" autocomplete="off" spellcheck="false">${er(i, 'link')}`;
const relEd = i => relField(S.rtext, 'id="f-rel" data-inp="rel"', S.err?.id === i.id && S.err.f === 'rel' ? S.err.msg : '');
// Tags: type, Enter takes the first suggestion, or creates the tag when nothing matches.
function tagHits(tags) {
  const q = norm(S.tagq.trim());
  if (!q) return [];
  return allTags().filter(t => !tags.includes(t) && norm(t).startsWith(q)).slice(0, 4);
}
function tagEd(tags, id) {
  const q = S.tagq.trim(), hits = S.tagFor === id ? tagHits(tags) : [], known = allTags().some(t => norm(t) === norm(q));
  return `<div class="tagbox">${tags.map(t => `<span class="tag">${esc(t)}<button type="button" data-act="tagDel" data-id="${id}" data-v="${esc(t)}" title="Tag entfernen" aria-label="${esc(t)} entfernen">${ic('close')}</button></span>`).join('')}
    <input id="tag-${id}" data-ctl data-inp="tag" data-id="${id}" value="${S.tagFor === id ? esc(S.tagq) : ''}" placeholder="Tag hinzufügen" aria-label="Tag hinzufügen" autocomplete="off">
    ${S.tagFor === id && q ? `<div class="sug">${hits.map((t, n) => `<button type="button" class="${n ? '' : 'first'}" data-act="tagAdd" data-id="${id}" data-v="${esc(t)}">${esc(t)}</button>`).join('')}${known ? '' : `<button type="button" class="${hits.length ? '' : 'first'}" data-act="tagAdd" data-id="${id}" data-v="${esc(q)}">„${esc(q)}“ neu anlegen</button>`}</div>` : ''}</div>`;
}
const viewText = d => d ? fmtDate(d) : 'ohne Datum';
function viewsEd(i) {
  return `<div class="views">${i.views.map((d, n) => S.fe?.id === i.id && S.fe.f === 'view' && S.fe.n === n
    ? `<span class="ed vw"><input id="f-view" type="date" data-chg="view" data-id="${i.id}" data-n="${n}" value="${d ?? ''}" aria-label="Datum des Durchgangs"><button class="btn" data-act="viewNoDate" data-id="${i.id}" data-n="${n}">Ohne Datum</button></span>`
    : `<span class="tag"><button data-act="viewEdit" data-id="${i.id}" data-n="${n}" title="Datum ändern">${viewText(d)}</button><button data-act="viewDel" data-id="${i.id}" data-n="${n}" title="Durchgang entfernen" aria-label="Durchgang entfernen">${ic('close')}</button></span>`).join('')}
    <button class="btn small" data-act="viewAdd" data-id="${i.id}">${ic('plus')}Durchgang</button></div>`;
}
const fld = (label, body, c = '') => `<div class="fld ${c}"><span class="lb">${label}</span>${body}</div>`;

/* Deleting asks on the spot: the bin opens to the left and stays where it was, so the second tap hits the same place. */
const armed = i => S.arm?.id === i.id;
const delBtn = i => `<button class="${cls('icon del', armed(i) && 'arm')}" data-act="del" data-id="${i.id}" title="${armed(i) ? 'Noch einmal klicken löscht den Eintrag' : 'Löschen (Entf)'}" aria-label="${armed(i) ? 'Löschen bestätigen' : 'Löschen'}">${armed(i) ? '<span>Löschen?</span>' : ''}${ic('trash')}</button>`;

/* ---------- entry sheet: reads like a page, a click turns a value into its editor ---------- */
function detail(i, { nav = '' } = {}) {
  const on = f => S.fe?.id === i.id && S.fe.f === f;
  const show = (f, text, empty) => `<button class="val ${text ? '' : 'none3'}" data-act="fe" data-id="${i.id}" data-v="${f}" title="Zum Ändern klicken">${text || empty}</button>`;
  const line = (label, f, text, empty, editor) => `<div class="pl" data-f="${f}"><span class="lb">${label}</span>${on(f) ? `<div class="ed">${editor()}</div>` : show(f, text, empty)}</div>`;
  const now = i.status === 'awaiting' ? `Wartet auf ${awaited(i) || 'neue Folgen'}`
    : [i.type === 'series' ? (i.se != null ? `Staffel ${i.se}, Folge ${i.ep}` : 'Noch nicht angefangen') : '', i.pos != null ? fmtPos(i.pos) : ''].filter(Boolean).join(' · ') || (i.status === 'watched' ? 'Ganz gesehen' : 'Keine Position');
  const rel = i.rel && `${fmtRel(i.rel.d)}<span class="m">${relAway(i.rel.d)}</span>`;
  return `<article class="det e-E2" data-k="${i.type}" data-key="d-${i.id}">${coverBehind(i)}<header class="dh">${nav === 'back' ? `<button class="icon" data-act="close" title="Zurück (Esc)" aria-label="Zurück">${ic('back')}</button>` : ''}<span class="m">${i.type === 'movie' ? 'Film' : 'Serie'}</span>${on('year') ? `<span class="ed yed">${yearEd(i)}</span>` : `<button class="val m yv" data-act="fe" data-id="${i.id}" data-v="year" title="${i.type === 'series' ? 'Startjahr' : 'Jahr'} ändern">${i.year ?? 'Jahr eintragen'}</button>`}<span class="sp"></span>
      <button class="icon tog ${i.fav ? 'on' : ''}" data-act="fav" data-id="${i.id}" aria-pressed="${i.fav}" title="Favorit" aria-label="Favorit">${ic('star')}</button>
      ${delBtn(i)}
      ${nav === 'close' ? `<button class="icon" data-act="close" title="Schließen (Esc)" aria-label="Schließen">${ic('close')}</button>` : ''}</header>
    ${on('title') ? `<div class="ed">${titleEd(i)}</div>` : `<h2 class="${i.title.length > 64 ? 't-xl' : i.title.length > 34 ? 't-l' : ''}"><button data-act="fe" data-id="${i.id}" data-v="title" title="Titel ändern">${esc(i.title)}</button></h2>`}
    ${isNew(i) ? `<div class="newbox">${ic('bell')}<span><b>${whatOut(i)}</b><br>${i.rel.d.length === 7 ? 'Termin war' : 'seit'} ${fmtRel(i.rel.d)}</span><button class="btn small" data-act="hide" data-id="${i.id}" title="Hinweis ausblenden, der Eintrag bleibt">Ausblenden</button></div>` : ''}
    <div class="now">${on('stand') ? `<div class="ed">${standEd(i)}</div>` : `<div class="nowl"><button class="val big2" data-act="fe" data-id="${i.id}" data-v="stand" title="Stand ändern">${now}</button><span class="sp"></span>${canInc(i) && i.status !== 'awaiting' ? `<span class="nb"><button class="btn" data-act="season" data-id="${i.id}" title="Nächste Staffel, Folge 1">Staffel +1</button><button class="btn ${i.link ? '' : 'pri'}" data-act="inc" data-id="${i.id}" title="Alt+↑">Folge +1</button></span>` : ''}</div>`}
      <div class="nowk">${on('link') ? `<div class="ed">${linkInput(i)}</div>` : `<button class="val" data-act="fe" data-id="${i.id}" data-v="link" title="${i.link ? esc(i.link) : 'Link eintragen'}">${i.link ? esc(domain(i.link)) : 'Kein Link'}</button>`}${linkBtns(i)}</div></div>
    <button class="btn wide ${!i.link && (!canInc(i) || i.status === 'awaiting') && ['watching', 'watchlist', 'paused', 'awaiting'].includes(i.status) ? 'pri' : ''}" data-act="next" data-id="${i.id}" title="Strg+Enter">${ic(NEXT[i.status][1])}${NEXT[i.status][0]}</button>
    <div class="pls">${line('Notiz', 'notes', esc(i.notes), 'Hinzufügen', () => notesEd(i))}
      ${line('Status', 'status', statusLabel(i.status), '', () => statusEd(i))}
      ${waits(i) ? line(i.rel && outDate(i.rel.d) ? 'Erschienen' : i.status === 'awaiting' ? 'Geht weiter' : 'Erscheint', 'rel', rel, 'Termin eintragen', () => relEd(i)) : ''}
      ${line('Note', 'rating', i.rating == null ? '' : fmtRating(i.rating), 'Hinzufügen', () => ratingEd(i))}
      ${on('tags') ? `<div class="pl" data-f="tags"><span class="lb">Tags</span><div class="ed">${tagEd(i.tags, i.id)}</div></div>` : line('Tags', 'tags', i.tags.map(t => `<span class="tag">${esc(t)}</span>`).join(''), 'Hinzufügen', () => '')}
      ${['watching', 'paused', 'awaiting', 'dropped'].includes(i.status) ? line('Zuletzt', 'seen', i.seen ? `${fmtDate(i.seen)}<span class="m">${ago(i.seen)}</span>` : '', 'Datum eintragen', () => `<input id="f-seen" type="date" data-chg="seen" data-id="${i.id}" value="${i.seen ?? ''}" max="${TODAY}" aria-label="Zuletzt gesehen am">`) : ''}
      <div class="pl" data-f="views"><span class="lb">${i.status === 'watched' ? 'Gesehen' : 'Durchgänge'}</span>${viewsEd(i)}</div>
      ${line('Typ', 'type', i.type === 'movie' ? 'Film' : 'Serie', '', () => typeEd(i))}
      ${line('Sonstiges', 'misc', i.misc ? `<span class="pre">${esc(i.misc)}</span>` : '', 'Hinzufügen', () => miscEd(i))}</div>
    <p class="m since">${statusLabel(i.status)} seit ${fmtDate(i.since)}</p></article>`;
}

/* ---------- new title: one window, its fields follow the status ---------- */
const newCap = (o = {}) => ({ fav: false, title: '', year: '', misc: '', type: S.kind === 'series' ? 'series' : 'movie', status: 'watchlist', link: '', tags: [], notes: '', se: '1', ep: '1', pos: '', rating: '', date: TODAY, rel: '', err: null, ...o });
const capEr = f => S.cap.err?.f === f ? `<span class="er" role="alert">${S.cap.err.msg}</span>` : '';
const capIn = (f, label, ph = '', extra = '') => fld(label, `<input id="cap-${f}" data-ctl data-inp="capF" data-f="${f}" value="${esc(S.cap[f])}" placeholder="${ph}"${S.cap.err?.f === f ? ' class="bad"' : ''} aria-label="${label}" autocomplete="off" ${extra}>${capEr(f)}`);
const capStep = (f, label) => fld(label, `<span class="step"><button type="button" class="icon" data-act="capStep" data-f="${f}" data-v="-1" aria-label="${label} minus eins">${ic('minus')}</button><input id="cap-${f}" data-ctl data-inp="capF" data-f="${f}" inputmode="numeric" value="${esc(S.cap[f])}" aria-label="${label}"><button type="button" class="icon" data-act="capStep" data-f="${f}" data-v="1" aria-label="${label} plus eins">${ic('plus')}</button></span>${capEr(f)}`);
function capDup() {
  // Same title with another year is a different film, so only a missing or equal year counts as a double.
  const [title, y] = splitYear(S.cap.title.trim()), t = norm(title), year = parseYear(S.cap.year) || y;
  const d = t && S.items.find(i => norm(i.title) === t && (!i.year || !year || i.year === year));
  return d ? `<p class="dup">Gibt es schon: ${d.type === 'movie' ? 'Film' : 'Serie'}${d.year ? ' von ' + d.year : ''}, ${statusLabel(d.status)}. <button type="button" data-act="capOpen" data-id="${d.id}">Öffnen</button></p>` : '';
}
function capYearHint() {
  if (S.cap.year.trim()) return '';
  const [, y] = splitYear(S.cap.title), l = looseYear(S.cap.title);
  return y ? `<p class="dup">${y} wird als Jahr gespeichert.</p>` : l ? `<p class="dup">Gehört ${l[1]} zum Titel? <button type="button" data-act="capYear">Nein, das ist das Jahr</button></p>` : '';
}
function capExtra() {
  const c = S.cap, series = c.type === 'series', stand = series ? capStep('se', 'Staffel') + capStep('ep', 'Folge') : '';
  const pos = capIn('pos', 'Position', 'h:mm:ss'), note = capIn('rating', 'Note', '0–10', 'inputmode="decimal"');
  const rel = l => fld(l, relField(c.rel, 'id="cap-rel" data-inp="capF" data-f="rel"', c.err?.f === 'rel' ? c.err.msg : ''), 'relf');
  const box = body => `<div class="capx" data-key="x-${c.status}-${c.type}">${body}</div>`;
  switch (c.status) {
    case 'watching': case 'paused': return box(stand + pos);
    case 'dropped': return box(stand + pos + note);
    case 'awaiting': return box(stand + note + rel('Geht weiter'));
    case 'watched': return box(fld('Gesehen am', `<input id="cap-date" type="date" data-ctl data-inp="capF" data-f="date" value="${c.date}" aria-label="Gesehen am, leer = unbekannt">`) + note);
    default: return c.err?.f === 'rel' ? `<span class="er caprel" role="alert">${c.err.msg}</span>` : c.rel ? `<div class="caprel">${relHint(c.rel)}</div>` : '';
  }
}
function capWindow() {
  const c = S.cap;
  return `<div class="veil high" data-act="capClose"><form class="pal capw" data-form="cap" data-act="noop" role="dialog" aria-label="Neuer Titel"><div class="caph"><h3>Neuer Titel</h3><button type="button" class="icon tog ${c.fav ? 'on' : ''}" data-act="capFav" aria-pressed="${c.fav}" title="Favorit" aria-label="Favorit">${ic('star')}</button></div>
    <div class="tyr"><input id="cap" data-ctl data-inp="capF" data-f="title" value="${esc(c.title)}" placeholder="Titel" aria-label="Titel" autocomplete="off"><input id="cap-year" data-ctl data-inp="capF" data-f="year" value="${esc(c.year)}" placeholder="${c.status === 'watchlist' && parseRel(c.rel)?.slice(0, 4) || 'Jahr'}"${c.err?.f === 'year' ? ' class="bad"' : ''} title="${c.type === 'series' ? 'Startjahr der Serie' : 'Erscheinungsjahr'}" inputmode="numeric" maxlength="4" aria-label="Jahr" autocomplete="off"></div>${capEr('title')}${capEr('year')}${capYearHint()}${capDup()}
    <div class="${cls('flds two2', c.status === 'watchlist' && 'three3')}">${fld('Typ', `<span class="seg" role="group" aria-label="Typ">${[['movie', 'Film'], ['series', 'Serie']].map(([v, l]) => `<button type="button" data-act="capType" data-v="${v}" aria-pressed="${c.type === v}">${l}</button>`).join('')}</span>`)}
      ${fld('Status', `<select id="cap-status" data-chg="capStatus" aria-label="Status">${STATUS.filter(s => s.id !== 'awaiting' || c.type === 'series').map(s => `<option value="${s.id}"${c.status === s.id ? ' selected' : ''}>${s.label}</option>`).join('')}</select>`)}${c.status === 'watchlist' ? fld('Erscheint', relInput(c.rel, 'id="cap-rel" data-inp="capF" data-f="rel"', c.err?.f === 'rel' ? c.err.msg : '')) : ''}</div>
    ${capExtra()}
    ${fld('Link', `<span class="inl"><input id="cap-link" data-ctl data-inp="capF" data-f="link" value="${esc(c.link)}" placeholder="https:// …" aria-label="Link" autocomplete="off" spellcheck="false"><button type="button" class="btn" data-act="capPaste">${ic('paste')}Einfügen</button></span>${capEr('link')}`)}
    ${fld('Tags', tagEd(c.tags, 'cap'))}
    ${capIn('notes', 'Notiz', 'kurz, steht auch in der Liste')}
    ${fld('Sonstiges', `<textarea data-ctl data-inp="capF" data-f="misc" rows="2" placeholder="Alles Weitere" aria-label="Sonstiges">${esc(c.misc)}</textarea>`)}
    <footer class="ff"><button type="button" class="btn ghost" data-act="capNext" title="Speichert und lässt das Fenster für den nächsten Titel offen">Speichern + nächster <kbd>Strg Enter</kbd></button><span class="sp"></span><button type="button" class="btn" data-act="capClose">Abbrechen</button><button class="btn pri">Speichern</button></footer></form></div>`;
}
