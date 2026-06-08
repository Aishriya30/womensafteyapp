import 'package:flutter/material.dart';

class AppTheme {
  static const Color pinkDark = Color(0xFFFF6FAE);
  static const Color pinkLight = Color(0xFFFFC1DC);

  static LinearGradient mainGradient = const LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [pinkLight, pinkDark],
  );
}
