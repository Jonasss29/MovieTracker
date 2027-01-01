/// What the app remembers besides the media items (SPEC.md §9). The core keeps
/// the values as text and leaves their meaning to the app.
enum Setting {
  /// Size and position of the window.
  window('window'),

  /// What was in the window for a new title when the app was closed
  /// (SPEC.md §5).
  newTitle('new_title'),

  /// Whether the entry stays next to the list in a wide window (SPEC.md §3.1).
  splitWide('split_wide'),

  /// The same for a medium window.
  splitMedium('split_medium'),

  /// Whether the user knows what the browser does with a link (SPEC.md §4.5).
  browserExplained('browser_explained');

  const Setting(this.key);

  /// Key in the database. Never change it.
  final String key;
}
