import 'package:flutter/material.dart';

/// App-wide light/dark theme controller.
class ThemeController extends ValueNotifier<ThemeMode> {
  ThemeController._() : super(ThemeMode.light);

  static final ThemeController instance = ThemeController._();

  bool get isDarkMode => value == ThemeMode.dark;

  void toggle() {
    value = isDarkMode ? ThemeMode.light : ThemeMode.dark;
  }

  void setThemeMode(ThemeMode mode) {
    value = mode;
  }
}
