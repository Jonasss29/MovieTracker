/// What the app remembers besides the media items (SPEC.md §9). The core keeps
/// the values as text and leaves their meaning to the app.
enum Setting {
  /// Size and position of the window.
  window('window');

  const Setting(this.key);

  /// Key in the database. Never change it.
  final String key;
}
