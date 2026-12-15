import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Finder textFieldWithHint(String hint) => find.byWidgetPredicate(
  (widget) => widget is TextField && widget.decoration?.hintText == hint,
);
