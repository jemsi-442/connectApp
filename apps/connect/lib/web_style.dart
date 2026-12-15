part of 'desktop_layout.dart';

const _webBorder = Color(0xffdce5f2);
const _webCanvas = Color(0xfff5f8fd);

bool isWideWeb(BuildContext context) => kIsWeb && isDesktop(context);

ThemeData connectWebTheme() {
  final colors = ColorScheme.fromSeed(seedColor: _actionBlue).copyWith(
    primary: _actionBlue,
    onPrimary: Colors.white,
    primaryContainer: _paleBlue,
    onPrimaryContainer: _navy,
    secondary: _actionBlue,
    secondaryContainer: _paleBlue,
    onSecondaryContainer: _navy,
    surface: Colors.white,
    onSurface: _navy,
    onSurfaceVariant: const Color(0xff425675),
    outlineVariant: _webBorder,
  );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: colors,
    fontFamily: _homeFamily,
    scaffoldBackgroundColor: Colors.white,
    pageTransitionsTheme: const BrowserSelectionPageTransitions(),
  );
  final type = base.textTheme;
  return base.copyWith(
    textTheme: type.copyWith(
      headlineMedium: type.headlineMedium!.merge(_homeHeading),
      headlineSmall: type.headlineSmall!.merge(_homeHeading),
      titleLarge: type.titleLarge!.merge(_homeHeading),
      titleMedium: type.titleMedium!.copyWith(fontWeight: FontWeight.w700),
    ),
    appBarTheme: const AppBarThemeData(
      backgroundColor: Colors.white,
      foregroundColor: _navy,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: false,
      shape: Border(bottom: BorderSide(color: _webBorder)),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: _webBorder),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor: _actionBlue,
        selectedForegroundColor: Colors.white,
        foregroundColor: _navy,
        side: const BorderSide(color: _webBorder),
      ),
    ),
    dividerTheme: const DividerThemeData(color: _webBorder),
  );
}

AppBar connectPageBar(
  BuildContext context, {
  required Widget title,
  List<Widget>? actions,
  bool waterfront = false,
  bool showBrand = true,
  bool showBack = true,
  double? menuLeadingWidth,
}) {
  final menu = _MemberMenu.of(context);
  final wide = isWideWeb(context);
  final navigator = Navigator.maybeOf(context);
  final canPop = navigator?.canPop() ?? false;
  IconButton menuButton() => IconButton(
    tooltip: menu!.tooltip,
    icon: Icon(
      menu.expanded ? Icons.menu_open_rounded : Icons.menu_rounded,
      size: 28,
    ),
    onPressed: menu.toggle,
  );

  if (menu != null && !wide) {
    actions = [...?actions, menuButton()];
  }
  if (!wide) {
    return AppBar(title: title, actions: actions);
  }
  final media = MediaQuery.of(context);
  final showBanner = waterfront && media.size.height >= 640;
  final inset = (media.size.width * .035).clamp(24.0, 80.0);
  return AppBar(
    leading: menu == null
        ? null
        : Align(
            alignment: Alignment.center,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (canPop && showBack)
                  IconButton(
                    tooltip: 'Back',
                    icon: const Icon(Icons.arrow_back_rounded),
                    onPressed: menu!.goBack,
                  ),
                menuButton(),
              ],
            ),
          ),
    leadingWidth: menu == null
        ? null
        : (canPop && showBack ? 104 : menuLeadingWidth ?? 56),
    toolbarHeight: 72,
    titleSpacing: 8,
    actionsPadding: EdgeInsets.only(right: inset),
    actions: actions,
    title: LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth < 400 || media.textScaler.scale(16) > 24) {
          return showBanner ? const DesktopBrand() : title;
        }
        if (!showBrand) return title;
        return Row(
          children: [
            const _HomeWordmark(),
            if (!showBanner) ...[
              const SizedBox(width: 24),
              const SizedBox(height: 26, child: VerticalDivider(width: 1)),
              const SizedBox(width: 24),
              Expanded(child: title),
            ],
          ],
        );
      },
    ),
    bottom: showBanner
        ? PreferredSize(
            preferredSize: const Size.fromHeight(112),
            child: SizedBox(
              height: 112,
              width: double.infinity,
              child: _WaterfrontHero(
                alignment: const Alignment(0, .39),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: inset),
                    child: Semantics(
                      header: true,
                      child: DefaultTextStyle(
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: _homeHeading.copyWith(
                          color: Colors.white,
                          fontSize: 36,
                          height: 1.12,
                        ),
                        child: title,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          )
        : null,
  );
}
