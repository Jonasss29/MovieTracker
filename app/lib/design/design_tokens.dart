import 'package:flutter/material.dart';

/// All values that make up a design. Widgets take them from here and never
/// define their own. This file is binding (docs/design/DESIGN.md §5 and §6).
///
/// Values with a default are the same in both designs.
@immutable
class DesignTokens extends ThemeExtension<DesignTokens> {
  const DesignTokens({
    required this.text,
    required this.dim,
    required this.selectedDim,
    required this.placeholder,
    required this.sheetField,
    required this.accent,
    required this.onAccent,
    required this.accentHover,
    required this.news,
    required this.onNews,
    required this.favorite,
    required this.error,
    required this.selected,
    required this.tabOn,
    required this.tabOnCount,
    required this.selectedMiniLine,
    required this.dashes,
    required this.scrollThumb,
    required this.ground,
    required this.header,
    required this.glass,
    required this.popup,
    required this.toast,
    required this.veil,
    required this.skyTop,
    required this.skyMiddle,
    required this.skyBottom,
    required this.skyHorizon,
    required this.skyGlow,
    this.danger = const Color(0xFF8A2A38),
    this.onDanger = const Color(0xFFFFFFFF),
    this.rowHover = const Color(0x0BFFFFFF),
    this.surface = const Color(0x0CFFFFFF),
    this.sheet = const Color(0x0DFFFFFF),
    this.raised = const Color(0x16FFFFFF),
    this.raisedHover = const Color(0x29FFFFFF),
    this.iconHover = const Color(0x21FFFFFF),
    this.wideButton = const Color(0x1AFFFFFF),
    this.wideButtonHover = const Color(0x2EFFFFFF),
    this.segmentOn = const Color(0x26FFFFFF),
    this.line = const Color(0x17FFFFFF),
    this.miniLine = const Color(0x3DFFFFFF),
    this.popupLine = const Color(0x24FFFFFF),
    this.toastLine = const Color(0x2EFFFFFF),
    this.toastShadow = const BoxShadow(
      color: Color(0xBB000000),
      blurRadius: 44,
      offset: Offset(0, 16),
    ),
    this.fontFamily = 'Figtree',
    this.keyRadius = 4,
    this.fieldRadius = 11,
    this.rowRadius = 12,
    this.cardRadius = 14,
    this.sheetRadius = 16,
    this.windowRadius = 18,
    this.rowHeight = 42,
    this.narrowRowHeight = 54,
    this.tableHeaderHeight = 32,
  });

  /// "Blaue Stunde", the default design.
  static const blueHour = DesignTokens(
    text: Color(0xFFEDF1F8),
    dim: Color(0xFFB6C3DA),
    selectedDim: Color(0xFFD0D8E8),
    placeholder: Color(0xFFB3BED0),
    sheetField: Color(0x4014203A),
    accent: Color(0xFFF0C6A2),
    onAccent: Color(0xFF33200F),
    accentHover: Color(0xFFFFDCC0),
    news: Color(0xFFB7D2FF),
    onNews: Color(0xFF0D2145),
    favorite: Color(0xFFEFD38F),
    error: Color(0xFFFFB9AE),
    selected: Color(0x26A9C4F0),
    tabOn: Color(0x1CFFFFFF),
    tabOnCount: Color(0xFFB6C3DA),
    selectedMiniLine: Color(0x3DFFFFFF),
    dashes: Color(0xFF415A83),
    scrollThumb: Color(0xFF354A6B),
    ground: Color(0xFF14203A),
    header: Color(0xF514213A),
    glass: Color(0xF71A2742),
    popup: Color(0xFF28395C),
    toast: Color(0xF7283A5E),
    veil: Color(0xA6050A14),
    // Repeated in both runners as the window color before the first frame.
    skyTop: Color(0xFF0C1526),
    skyMiddle: Color(0xFF12203A),
    skyBottom: Color(0xFF1A2C4E),
    skyHorizon: Color(0x9933507F),
    skyGlow: Color(0x80A0644A),
  );

  /// "Violette Stunde". Nobody can choose it before version 1.0 (PLAN.md §6).
  static const violetHour = DesignTokens(
    text: Color(0xFFF1EFF7),
    dim: Color(0xFFC1B8D8),
    selectedDim: Color(0xFFD6CEE8),
    placeholder: Color(0xFFC1B8D8),
    sheetField: Color(0x401C1735),
    accent: Color(0xFFCBB9FF),
    onAccent: Color(0xFF231645),
    accentHover: Color(0xFFDFD3FF),
    news: Color(0xFFA9E5D6),
    onNews: Color(0xFF0B332A),
    favorite: Color(0xFFECCA86),
    error: Color(0xFFFFADB9),
    selected: Color(0x33A48BF5),
    tabOn: Color(0x3DA48BF5),
    tabOnCount: Color(0xFFD9CCFF),
    selectedMiniLine: Color(0x99A48BF5),
    dashes: Color(0xFF55487B),
    scrollThumb: Color(0xFF463B65),
    ground: Color(0xFF1C1735),
    header: Color(0xF51D1836),
    glass: Color(0xF7231D40),
    popup: Color(0xFF382F5C),
    toast: Color(0xF7382F5C),
    veil: Color(0xA607050F),
    skyTop: Color(0xFF110E20),
    skyMiddle: Color(0xFF1A1631),
    skyBottom: Color(0xFF282049),
    skyHorizon: Color(0x9954408C),
    skyGlow: Color(0x80A4587F),
  );

  final Color text;

  /// Less important text.
  final Color dim;

  /// [dim] in the selected row, in the one below the pointer and in the entry,
  /// where the background is brighter.
  final Color selectedDim;

  /// Hints in empty fields.
  final Color placeholder;

  /// Fields in the entry. Darker than [raised], because the background is so
  /// bright there that nobody could read the hints in empty fields.
  final Color sheetField;

  /// Only for the most important button, the focus and actions in hints.
  final Color accent;
  final Color onAccent;

  /// The most important button below the pointer.
  final Color accentHover;

  /// Only for what has just been released.
  final Color news;
  final Color onNews;

  /// Only for the star of a favorite.
  final Color favorite;
  final Color error;

  /// The button that really deletes.
  final Color danger;
  final Color onDanger;

  /// Selected row.
  final Color selected;
  final Color rowHover;

  /// An area such as the box with the current episode.
  final Color surface;

  /// The entry next to the list when it always stays there.
  final Color sheet;

  /// Buttons and fields.
  final Color raised;
  final Color raisedHover;

  /// Button that only shows a symbol, below the pointer.
  final Color iconHover;

  /// Wide button in the entry.
  final Color wideButton;
  final Color wideButtonHover;

  /// Chosen part of a switch.
  final Color segmentOn;
  final Color tabOn;

  /// Number in the current tab.
  final Color tabOnCount;
  final Color line;

  /// Border of "+1".
  final Color miniLine;
  final Color selectedMiniLine;

  /// Below values that can be changed.
  final Color dashes;
  final Color scrollThumb;

  /// Background without the sky, for example of the entry in a narrow window.
  final Color ground;

  /// Header of the table.
  final Color header;

  /// Everything that floats: the entry, windows, the quick search.
  final Color glass;

  /// Menus and suggestions.
  final Color popup;
  final Color popupLine;

  /// Hint at the bottom.
  final Color toast;
  final Color toastLine;
  final BoxShadow toastShadow;

  /// Behind a window.
  final Color veil;

  /// Top of the sky, also the title bar.
  final Color skyTop;
  final Color skyMiddle;
  final Color skyBottom;
  final Color skyHorizon;
  final Color skyGlow;

  final String fontFamily;

  /// Around the name of a key.
  final double keyRadius;
  final double fieldRadius;
  final double rowRadius;

  /// Box in the entry.
  final double cardRadius;

  /// The entry next to the list, and menus.
  final double sheetRadius;

  /// Windows, the quick search and the hint at the bottom.
  final double windowRadius;

  /// Row of the list in a window that is not narrow.
  final double rowHeight;
  final double narrowRowHeight;
  final double tableHeaderHeight;

  /// Normal text, titles in the list and buttons.
  TextStyle get body => _type(14.5, line: 20);

  /// The current tab, the chosen part of a switch, the most important button.
  TextStyle get strong => body.copyWith(fontWeight: FontWeight.w600);

  /// Values in the columns of the list. All digits have the same width, so that
  /// they are below each other.
  TextStyle get value =>
      body.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

  /// Notes, names of fields, small buttons, the header of the table and tabs in
  /// a medium window.
  TextStyle get small => _type(13, line: 18);

  /// Number in a tab and the hint that something is new. All digits have the
  /// same width, so that the tabs do not move when a number changes.
  TextStyle get tiny => _type(
    12,
    line: 18,
  ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

  /// The current episode in the entry, and the heading of an empty view.
  TextStyle get heading => _type(17, line: 24, weight: FontWeight.w600);

  /// Heading of a window, such as the one for a new title.
  TextStyle get windowHeading => _type(23, line: 28, weight: FontWeight.w500);

  /// The fields for title and year in the window for a new title.
  TextStyle get largeField => _type(16, line: 22);

  /// Title in the entry. Long ones are smaller.
  TextStyle titleOf(int length) => length < 35
      ? _type(27, line: 32, weight: FontWeight.w500)
      : length < 65
      ? windowHeading
      : _type(19, line: 24, weight: FontWeight.w600);

  /// The design shows its font at 101 %. Every [line] has a whole and even
  /// height, because Flutter paints text on whole pixels.
  TextStyle _type(
    double size, {
    required double line,
    FontWeight weight = FontWeight.w400,
  }) => TextStyle(
    fontFamily: fontFamily,
    fontSize: size * 1.01,
    height: line / (size * 1.01),
    leadingDistribution: TextLeadingDistribution.even,
    fontWeight: weight,
  );

  static DesignTokens of(BuildContext context) =>
      Theme.of(context).extension<DesignTokens>()!;

  /// Hands the values to the widgets of Flutter, too.
  ThemeData toTheme() {
    OutlineInputBorder border([BorderSide side = BorderSide.none]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(fieldRadius),
          borderSide: side,
        );
    return ThemeData(
      fontFamily: fontFamily,
      colorScheme: ColorScheme.dark(
        surface: skyTop,
        onSurface: text,
        primary: accent,
        onPrimary: onAccent,
        secondaryContainer: raised,
        onSecondaryContainer: text,
        error: error,
      ),
      textTheme: TextTheme(
        titleLarge: titleOf(0),
        bodyLarge: body,
        bodyMedium: body,
        bodySmall: small,
        labelLarge: body,
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: raised,
        hintStyle: TextStyle(color: placeholder),
        border: border(),
        focusedBorder: border(BorderSide(color: accent)),
        focusedErrorBorder: border(BorderSide(color: accent)),
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStatePropertyAll(scrollThumb),
      ),
      tooltipTheme: TooltipThemeData(
        waitDuration: const Duration(milliseconds: 600),
        textStyle: small.copyWith(color: text),
        decoration: BoxDecoration(
          color: popup,
          border: Border.all(color: popupLine),
          borderRadius: BorderRadius.circular(fieldRadius),
        ),
      ),
      extensions: [this],
    );
  }

  @override
  DesignTokens copyWith() => this;

  /// Designs are switched, not blended.
  @override
  DesignTokens lerp(DesignTokens? other, double t) =>
      other == null || t < 0.5 ? this : other;
}
