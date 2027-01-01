/// What the app remembers besides the media items (SPEC.md §9). The core keeps
/// the values as text and leaves their meaning to the app.
enum Setting {
  /// Size and position of the window.
  window('window'),

  /// What was in the window for a new title when the app was closed
  /// (SPEC.md §5).
  newTitle('new_title');

  const Setting(this.key);

  /// Key in the database. Never change it.
  final String key;
}
