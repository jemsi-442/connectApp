import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

// Each route owns its selection so copying cannot include a page behind it.
class BrowserSelectionPageTransitions extends PageTransitionsTheme {
  const BrowserSelectionPageTransitions();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => super.buildTransitions(
    route,
    context,
    animation,
    secondaryAnimation,
    SelectionArea(child: child),
  );
}

Widget selectableOnWeb(Widget child) =>
    kIsWeb ? SelectionArea(child: child) : child;

// Keep the modal barrier outside the selectable content so it can dismiss the dialog.
AlertDialog connectAlertDialog({
  Widget? icon,
  required Widget title,
  required Widget content,
  List<Widget>? actions,
  bool scrollable = false,
  Color? backgroundColor,
  ShapeBorder? shape,
}) => AlertDialog(
  icon: icon,
  title: selectableOnWeb(title),
  content: selectableOnWeb(content),
  actions: actions,
  scrollable: scrollable,
  backgroundColor: backgroundColor,
  shape: shape,
);
