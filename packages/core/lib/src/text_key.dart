/// Returns [text] in a form for comparing and searching that ignores case and
/// accents: `Ä` counts as `a` and `ß` as `ss` (SPEC.md §3.3).
///
/// Only knows Latin letters. Others stay as they are.
String textKey(String text) => text.toLowerCase().replaceAllMapped(
  _notPlain,
  (match) => _plain[match[0]] ?? match[0]!,
);

final _notPlain = RegExp(r'[^\x00-\x7f]');

final _plain = {
  for (final MapEntry(key: letter, value: variants) in {
    'a': 'àáâãäåāăąǎ',
    'ae': 'æ',
    'c': 'çćĉċč',
    'd': 'ďđð',
    'e': 'èéêëēĕėęě',
    'g': 'ĝğġģǧ',
    'h': 'ĥħ',
    'i': 'ìíîïĩīĭįıǐ',
    'j': 'ĵ',
    'k': 'ķ',
    'l': 'ĺļľŀł',
    'n': 'ñńņňŉ',
    'o': 'òóôõöøōŏőǒ',
    'oe': 'œ',
    'r': 'ŕŗř',
    's': 'śŝşšș',
    'ss': 'ß',
    't': 'ţťŧț',
    'th': 'þ',
    'u': 'ùúûüũūŭůűųǔ',
    'w': 'ŵ',
    'y': 'ýÿŷ',
    'z': 'źżž',
  }.entries)
    for (final variant in variants.split('')) variant: letter,
  // Accents that are characters of their own, for example in `a` + `¨`.
  for (var accent = 0x300; accent < 0x370; accent++)
    String.fromCharCode(accent): '',
};
