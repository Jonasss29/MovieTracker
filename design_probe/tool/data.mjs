// Turns the invented entries of the HTML draft into assets/data.json and adds titles in other scripts.
// node tool/data.mjs <path to data.js>
import { readFileSync, writeFileSync } from 'node:fs';
const DATA = new Function(readFileSync(process.argv[2], 'utf8') + '; return DATA;')();
const base = { se: null, ep: null, pos: null, rating: null, fav: false, rel: null, views: [], tags: [], notes: '', misc: '', year: 2024, link: '', seen: '2026-12-20', changed: '2026-12-20' };
const row = (n, title, o = {}) => ({ ...base, id: 'x' + n, type: 'movie', status: 'watching', title, seen: `2026-12-${String(25 - n).padStart(2, '0')}`, ...o });
DATA.scripts = [
  row(0, 'Größenwahn & Süßholz, Äpfel, Öl, Übermut', { fav: true, notes: 'ÄÖÜ äöü ß ẞ „Anführung“ – Gedankenstrich' }),
  row(1, 'Бумажный капитан и тринадцатая линия', { pos: 754, notes: 'Кириллица: Щука, Ёж, Їжак' }),
  row(2, '十三番線の紙船長', { type: 'series', se: 1, ep: 4, notes: 'ひらがな、カタカナ、漢字' }),
  row(3, 'Nordlicht 北光 und Северный свет in einer Zeile', { type: 'series', se: 11, ep: 111, pos: 4011 }),
  row(4, 'Ziffern 0123456789 und 1.111,11', { pos: 4271 }),
  row(5, 'Il1 O0 rn m ﬁ Āčęłőřšţž', { pos: 40271 }),
  row(6, 'Emoji im Titel 🎬🍿', { pos: 61 }),
];
writeFileSync(new URL('../assets/data.json', import.meta.url), JSON.stringify(DATA));
console.log(Object.fromEntries(Object.entries(DATA).map(([k, v]) => [k, v.length])));
