# design_probe

Throwaway code. It checks whether the chosen design looks and feels right in Flutter before it becomes binding.
Never merged, never released. All titles, notes and links are invented.

- `lib/design.dart`: the two designs as interchangeable sets of values
- `tool/data.mjs`: turns the invented entries of the HTML draft into `assets/data.json`
- `lib/bench.dart`, `tool/bench.sh`: scripted scrolling, tab changes and resizing with frame times
- `test/pictures_test.dart`, `tool/pictures.sh`: draws every state without a window and compares it with the draft
- `test/keyboard_test.dart`: order of the Tab key, shortcuts, less motion
- `tool/window.ps1`, `tool/start.ps1`: picture of the real window, and whether it starts without a white flash

Figtree is licensed under the SIL Open Font License 1.1, see `assets/fonts/OFL.txt`.
