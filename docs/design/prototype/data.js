// Invented titles, links and notes only. Domains use the reserved TLD ".example".
'use strict';

const TODAY = '2026-12-26';

const STATUS = [
  { id: 'watching', label: 'Schaue ich' },
  { id: 'watchlist', label: 'Merkliste' },
  { id: 'awaiting', label: 'Wartet auf Folgen' },
  { id: 'paused', label: 'Pausiert' },
  { id: 'watched', label: 'Gesehen' },
  { id: 'dropped', label: 'Abgebrochen' },
];

const DATA = (() => {
  let n = 0;
  const mk = (type, status, title, o = {}) => ({
    id: 'i' + ++n, type, status, title,
    se: o.se ?? null, ep: o.ep ?? null, pos: o.pos ?? null, rating: o.r ?? null,
    fav: !!o.f, rel: o.rel ? { d: o.rel, ack: false } : null, views: o.v ?? (status === 'watched' ? [o.seen ?? null] : []), tags: o.tags ?? [], notes: o.n ?? '', misc: o.x ?? '', year: o.y ?? null, link: o.l ?? '',
    seen: o.seen ?? null, changed: o.ch ?? o.seen ?? '2026-10-01',
  });
  const m = (...a) => mk('movie', ...a);
  const s = (...a) => mk('series', ...a);

  const normal = [
    s('watching', 'Nordlichtprotokoll', { se: 2, ep: 5, tags: ['Krimi', 'Winter'], l: 'https://stream.example/serie/nordlichtprotokoll/s2', seen: '2026-12-25', f: 1, n: 'Mit Untertiteln', x: 'Der Dialekt ist stark, ohne Untertitel geht viel verloren.\nStaffel 1 lief in anderer Folgenreihenfolge.' }),
    m('watching', 'Papierkapitäne', { pos: 1880, tags: ['Abenteuer'], l: 'https://kino.example/film/papierkapitaene', seen: '2026-12-23' }),
    s('watching', 'Tante Irmgards Raumstation', { se: 1, ep: 3, tags: ['Komödie', 'Science-Fiction'], l: 'https://mediathek.example/tante-irmgard', seen: '2026-12-21', r: 74 }),
    s('watching', 'Unter Dioden', { se: 1, ep: 8, pos: 760, tags: ['Science-Fiction'], l: 'https://stream.example/serie/unter-dioden', seen: '2026-12-14' }),
    s('watching', 'Hotel Meridian-Süd', { se: 4, ep: 2, tags: ['Komödie'], l: 'https://mediathek.example/hotel-meridian-sued', seen: '2026-12-09', r: 81, f: 1 }),
    m('watching', 'Linie 13 fährt nicht', { pos: 4325, tags: ['Drama'], seen: '2026-11-30' }),

    s('awaiting', 'Kupferherz', { v: ['2024-02-11'], rel: '2026-12-20', se: 4, ep: 1, tags: ['Drama', 'Familie'], l: 'https://stream.example/serie/kupferherz', seen: '2026-10-19', r: 88, f: 1, n: 'Vorher Staffel 3 auffrischen', x: 'Die letzten zwei Folgen reichen.' }),
    s('awaiting', 'Rauschabstand', { rel: '2027-02', se: 3, ep: 1, tags: ['Thriller'], l: 'https://kino.example/serie/rauschabstand', seen: '2026-08-02', r: 79 }),
    s('awaiting', 'Sektor Dämmerung', { se: 2, ep: 1, tags: ['Science-Fiction'], seen: '2026-06-11', r: 70 }),

    m('paused', 'Das Gewicht von Federn', { pos: 2880, tags: ['Drama'], l: 'https://kino.example/film/gewicht-von-federn', seen: '2026-04-18' }),
    s('paused', 'Brandung Nord', { se: 5, ep: 1, tags: ['Krimi'], l: 'https://mediathek.example/brandung-nord', seen: '2026-03-07', r: 62 }),
    m('paused', 'Zwölf Minuten Ebbe', { pos: 720, tags: ['Thriller'], seen: '2026-02-15' }),

    m('watchlist', 'Salzgrenze', { tags: ['Thriller', 'Wüste'], l: 'https://kino.example/film/salzgrenze', ch: '2026-12-20', n: 'Tipp aus dem Lesekreis' }),
    s('watchlist', 'Kein Empfang in Murn', { tags: ['Krimi'], l: 'https://mediathek.example/kein-empfang-in-murn', ch: '2026-12-18' }),
    m('watchlist', 'Halbmond über Kessin', { rel: '2026-12-17', tags: ['Drama'], ch: '2026-12-11' }),
    m('watchlist', 'Der letzte Fahrplan', { tags: ['Dokumentation'], l: 'https://mediathek.example/der-letzte-fahrplan', ch: '2026-12-02', f: 1 }),
    s('watchlist', 'Wolfram & Söhne Nachf.', { rel: '2027-05', tags: ['Komödie'], ch: '2026-11-22' }),
    m('watchlist', 'Quittengelb', { tags: ['Animation', 'Familie'], l: 'https://kino.example/film/quittengelb', ch: '2026-11-05' }),
    s('watchlist', 'Eisblumenkartell', { rel: '2026-12', tags: ['Krimi', 'Winter'], l: 'https://stream.example/serie/eisblumenkartell', ch: '2026-10-29' }),
    m('watchlist', 'Ostwind, Stärke sieben', { rel: '2027-01-14', tags: ['Abenteuer'], ch: '2026-10-12' }),
    m('watchlist', 'Plankton im August', { rel: '2027-08-19', tags: ['Dokumentation'], ch: '2026-09-14' }),
    m('watchlist', 'Die Stille der Relais', { tags: ['Science-Fiction'], l: 'https://stream.example/film/stille-der-relais', ch: '2026-07-30' }),

    m('watched', 'Mitternacht im Stellwerk', { tags: ['Krimi'], r: 81, l: 'https://kino.example/film/mitternacht-im-stellwerk', seen: '2026-12-05' }),
    m('watched', 'Neun Leben, ein Kater', { tags: ['Komödie', 'Familie'], r: 72, seen: '2026-11-16' }),
    m('watched', 'Die Glasbläserin von Orlen', { v: ['2026-10-24', '2023-11-02', null], tags: ['Drama'], r: 94, f: 1, l: 'https://kino.example/film/glasblaeserin', seen: '2026-10-24' }),
    s('watched', 'Die Akte Rosenkohl', { se: 2, ep: 6, tags: ['Krimi', 'Komödie'], r: 90, l: 'https://mediathek.example/akte-rosenkohl', seen: '2026-09-28' }),
    m('watched', 'Kaltfront 9', { tags: ['Krimi', 'Winter'], r: 65, seen: '2026-08-21' }),
    m('watched', 'Schattenkataster', { tags: ['Krimi'], r: 89, l: 'https://stream.example/film/schattenkataster', seen: '2026-07-04', n: 'Zweites Mal lohnt sich' }),
    m('watched', 'Der Kartograf von Ilm', { tags: ['Abenteuer'], seen: '2026-05-13' }),
    m('watched', 'Das Leuchten der Zisternen', { tags: ['Drama'], r: 80, seen: '2026-03-29' }),
    m('watched', 'Murmeltier ohne Grund', { tags: ['Komödie'], r: 35, seen: '2026-01-17' }),

    s('dropped', 'Planet der Praktikanten', { se: 1, ep: 2, tags: ['Komödie', 'Science-Fiction'], r: 28, seen: '2026-09-02' }),
    m('dropped', 'Beton und Butterblumen', { pos: 1500, tags: ['Drama'], r: 41, seen: '2026-02-02' }),
  ];

  const long = [
    s('watching', 'Die vollständigen und unvollständigen Aufzeichnungen der Leuchtturmwärterin Ottilie Brandwein über das Meer, den Nebel und alles dazwischen', { se: 12, ep: 104, pos: 35999, r: 100, f: 1, tags: ['Dokumentation', 'Historischer Mehrteiler', 'Küste', 'Familie', 'Langzeitprojekt', 'Winter'], l: 'https://sehr-langer-anbietername.mediathek.example/sendungen/dokumentation/leuchtturm/aufzeichnungen-der-leuchtturmwaerterin?staffel=12&folge=104&untertitel=de&start=35999', seen: '2026-12-24', n: 'Lange Notiz zum Prüfen des Umbruchs: Die ersten drei Staffeln gibt es nur beim alten Anbieter, danach wechselt die Zählung. Folge 104 heißt dort Folge 12, deshalb nach dem Titel suchen und nicht nach der Nummer.' }),
    m('watching', 'Donaudampfschifffahrtselektrizitätenhauptbetriebswerkbauunterbeamtengesellschaft', { pos: 61, tags: ['Komödie'], l: 'https://kino.example/film/d', seen: '2026-12-22' }),
    s('awaiting', 'Rauschabstand: Die Rückkehr der verlorenen Frequenzen (Neufassung in Originalreihenfolge)', { rel: '2026-12-01', se: 2, ep: 9, tags: ['Thriller'], seen: '2026-08-02', r: 0 }),
    m('watchlist', 'Ö', { rel: '2027-01', tags: [], ch: '2026-12-19' }),
    m('watchlist', 'Salzgrenze', { tags: ['Thriller'], l: 'https://kino.example/film/salzgrenze', ch: '2026-12-18', y: 1987, n: 'Das Original' }),
    s('watchlist', 'Salzgrenze', { tags: ['Thriller'], l: 'https://stream.example/serie/salzgrenze', ch: '2026-12-17', y: 2024, n: 'Neuverfilmung als Serie, die Handlung ist um etliche Nebenfiguren erweitert und spielt zwanzig Jahre später' }),
    m('paused', 'Ein Film mit einem Titel, der genau zwei Zeilen braucht und nicht mehr', { pos: 5400, tags: ['Drama'], seen: '2026-01-05' }),
    m('watchlist', 'Der sehr ausführlich angekündigte zweite Teil einer Geschichte, deren erster Teil noch gar nicht erschienen ist', { rel: '2027-09-30', tags: ['Drama'], ch: '2026-12-16' }),
    m('watched', '2 + 2 = 5?', { tags: ['Drama'], r: 50, seen: '2026-11-11' }),
    m('watched', 'Der unwahrscheinlich gründliche Bericht des stellvertretenden Vorsitzenden, Teil 3: Anlagen und Fußnoten', { tags: ['Dokumentation', 'Komödie'], r: 67, l: 'https://mediathek.example/bericht-teil-3', seen: '2026-10-02' }),
  ];

  // Deterministic generator, so every reload shows the same 600 entries.
  let seed = 7;
  const rnd = k => { seed = (seed * 1103515245 + 12345) % 2147483648; return (seed >>> 9) % k; };
  const pick = a => a[rnd(a.length)];
  const A = ['Nebel', 'Kupfer', 'Papier', 'Schatten', 'Winter', 'Salz', 'Echo', 'Glas', 'Moor', 'Signal', 'Hafen', 'Asphalt', 'Flieder', 'Kreide', 'Gezeiten', 'Laternen', 'Sirup', 'Granit', 'Funken', 'Weiden'];
  const B = ['garten', 'protokoll', 'linie', 'kartell', 'archiv', 'tage', 'spiel', 'kammer', 'reise', 'zeichen', 'werk', 'haus', 'meister', 'brücke', 'gesellschaft'];
  const C = ['', '', '', ' am Rand', ' in Murn', ' ohne Ende', ' im März', ' für Anfänger', ' 2', ' von Orlen'];
  const TAGS = ['Krimi', 'Drama', 'Komödie', 'Thriller', 'Science-Fiction', 'Familie', 'Dokumentation', 'Abenteuer', 'Animation', 'Winter'];
  const HOST = ['stream', 'kino', 'mediathek'];
  const mix = [['watching', 14], ['awaiting', 18], ['paused', 24], ['watchlist', 170], ['watched', 345], ['dropped', 29]];
  const many = [];
  for (const [status, count] of mix) {
    for (let i = 0; i < count; i++) {
      const series = status === 'awaiting' || rnd(10) < 4;
      const title = pick(A) + pick(B) + pick(C);
      const day = `2026-${String(1 + rnd(12)).padStart(2, '0')}-${String(1 + rnd(25)).padStart(2, '0')}`;
      const o = { tags: [pick(TAGS)], f: rnd(9) === 0 };
      if (rnd(3)) o.l = `https://${pick(HOST)}.example/t/${many.length + 1}`;
      if (rnd(3) === 0) { const t = pick(TAGS); if (!o.tags.includes(t)) o.tags.push(t); }
      if (status === 'watchlist') o.ch = day;
      else {
        o.seen = day;
        if (series) { o.se = 1 + rnd(5); o.ep = 1 + rnd(12); } else if (status !== 'watched') o.pos = 300 + rnd(6000);
        if (rnd(4)) o.r = 30 + rnd(70);
      }
      many.push((series ? s : m)(status, title, o));
    }
  }
  // The invented favourites stay on top and "Schattenkataster" stays the best rated crime title.
  for (const i of many) {
    if (['watching', 'paused'].includes(i.status) && i.seen > '2026-10') i.seen = i.changed = i.seen.replace(/^2026-1\d/, '2026-09');
    if (i.status === 'watched' && i.tags.includes('Krimi') && i.rating > 88) i.rating = 88;
  }
  // Some of the generated entries get a date.
  const RELS = ['2027-02-11', '2027-03', '2026-12-30', '2027-03-25', '2027-04', '2026-12-12', '2027-06-03', '2027-09', '2027-10-21', '2027-12', '2027-02-26', '2027-07', '2027-11-05', '2027-04-15', '2028-02', '2027-05-20'];
  let r = 0;
  for (const [status, step] of [['watchlist', 13], ['awaiting', 6]]) many.filter(i => i.status === status).forEach((i, k) => { if (k % step === 5) i.rel = { d: RELS[r++ % RELS.length], ack: false }; });
  // Years come last and from a sequence of their own, so the entries above stay the same. A few stay empty on purpose.
  const YEARS = {
    'Nordlichtprotokoll': 2023, 'Papierkapitäne': 2019, 'Tante Irmgards Raumstation': 2025, 'Unter Dioden': 2024, 'Hotel Meridian-Süd': 2018, 'Kupferherz': 2021, 'Rauschabstand': 2022, 'Sektor Dämmerung': 2025,
    'Das Gewicht von Federn': 2008, 'Brandung Nord': 2016, 'Zwölf Minuten Ebbe': 2020, 'Salzgrenze': 2014, 'Kein Empfang in Murn': 2024, 'Der letzte Fahrplan': 1996, 'Quittengelb': 2022, 'Die Stille der Relais': 1979,
    'Mitternacht im Stellwerk': 1954, 'Neun Leben, ein Kater': 2003, 'Die Glasbläserin von Orlen': 2011, 'Die Akte Rosenkohl': 2020, 'Kaltfront 9': 2017, 'Schattenkataster': 1988, 'Der Kartograf von Ilm': 2001,
    'Das Leuchten der Zisternen': 1967, 'Murmeltier ohne Grund': 2024, 'Planet der Praktikanten': 2026, 'Beton und Butterblumen': 2013,
  };
  let ys = 11;
  const yr = k => { ys = (ys * 1103515245 + 12345) % 2147483648; return (ys >>> 9) % k; };
  for (const i of [...normal, ...many, ...long]) {
    const old = yr(4), any = yr(12), a = yr(45), b = yr(16);
    if (i.year) continue;
    if (i.status === 'watchlist' && i.rel) i.year = +i.rel.d.slice(0, 4);
    else if (normal.includes(i)) i.year = YEARS[i.title] ?? null;
    else if (any) i.year = old ? 2025 - b : 2009 - a;
  }
  return { normal, empty: [], many: [...normal, ...many], long };
})();
