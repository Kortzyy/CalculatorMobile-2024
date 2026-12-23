// Neo-Tactile design tokens, from the web app's design system
// (design-system/calculatorweb/tokens.css in CalculatorWeb-2024).
// Colors are named by role: blue marks what is active or primary, cyan is
// light (the card rim, glows, focus rings and the loading ring).

import 'package:flutter/animation.dart';
import 'package:flutter/painting.dart';

abstract final class AppColors {
  static const bg = Color(0xFF0A0C10);

  // Glass
  static const glassPanel = Color(0xBD1A1E25); // rgba(26,30,37,.74)
  static const glassChip = Color(0x14FFFFFF); // white .08
  static const glassEdge = Color(0x1FFFFFFF); // white .12

  // Dark insets: the screen, fields and lists
  static const inset = Color(0x8C06080C); // .55
  static const insetStrong = Color(0xB306080C); // .7

  // Text
  static const text = Color(0xFFF5F7FA);
  static const textMuted = Color(0xFFC4CBD5);
  static const textPlaceholder = Color(0xFF9AA3AF);
  static const ink = Color(0xFF12161C); // on light pills
  static const inkMuted = Color(0xFF4A5361);

  // Blue: active and primary
  static const accent = Color(0xFF2F6BEB);
  static const accentSubtle = Color(0x3D3B82F6); // .24
  static const accentText = Color(0xFFA8C7FF); // on glass
  static const accentInk = Color(0xFF1E4FCC); // on light pills
  static const onAccent = Color(0xFFFFFFFF);

  // Cyan: glows, focused fields and the loading ring
  static const glow = Color(0xFF22D3EE);

  // Status
  static const danger = Color(0xFFFFADA6);
  static const dangerInk = Color(0xFFB42318);
  static const warning = Color(0xFFFFD27A);

  // BMI data colors
  static const dataUnder = Color(0xFF8EC5FF);
  static const dataHealthy = Color(0xFF5EE6A8);
  static const dataOver = Color(0xFFFFD27A);
  static const dataObese = Color(0xFFFF9A90);

  // Edges
  static const borderSubtle = Color(0x1AFFFFFF); // .10
  static const borderControl = Color(0xFFB4BCC7);

  static const scrim = Color(0x9E04060A); // .62
  static const transparent = Color(0x00000000);

  static Color glowA(double opacity) => glow.withValues(alpha: opacity);
  static Color accentA(double opacity) => accent.withValues(alpha: opacity);
  static Color whiteA(double opacity) => const Color(0xFFFFFFFF).withValues(alpha: opacity);
  static Color blackA(double opacity) => const Color(0xFF000000).withValues(alpha: opacity);
}

abstract final class AppGradients {
  /// Light pill: digits, pickers, choices.
  static const pill = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFF6F7F9), Color(0xFFDDE2E9)],
  );

  /// Blue-tinted pill: operators and delete.
  static const pillTint = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFE8EFFE), Color(0xFFCCDAF8)],
  );

  /// Gray glass pill: functions and bitwise keys.
  static const pillGray = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF666D79), Color(0xFF4F555F)],
  );

  static const accent = LinearGradient(colors: [AppColors.accent, AppColors.accent]);
}

abstract final class AppShadows {
  /// A raised pill: drop shadows under the key.
  static const pill = [
    BoxShadow(color: Color(0x99000000), offset: Offset(0, 6), blurRadius: 14, spreadRadius: -6),
    BoxShadow(color: Color(0x40000000), offset: Offset(0, 2), blurRadius: 4),
  ];

  static const pillPressed = [BoxShadow(color: Color(0x4D000000), offset: Offset(0, 1), blurRadius: 2)];

  static const gray = [BoxShadow(color: Color(0xB3000000), offset: Offset(0, 6), blurRadius: 12, spreadRadius: -6)];

  /// Blue with the cyan ring and glow: the = key and selected items.
  static const accentRing = [
    BoxShadow(color: Color(0x6B22D3EE), blurRadius: 22),
    BoxShadow(color: Color(0x9922D3EE), spreadRadius: 2),
    BoxShadow(color: Color(0xE62F6BEB), offset: Offset(0, 10), blurRadius: 20, spreadRadius: -10),
  ];

  static const accentRingPressed = [
    BoxShadow(color: Color(0x4D22D3EE), blurRadius: 12),
    BoxShadow(color: Color(0x9922D3EE), spreadRadius: 2),
  ];

  static const selected = [
    BoxShadow(color: Color(0x7322D3EE), spreadRadius: 2),
    BoxShadow(color: Color(0xE62F6BEB), offset: Offset(0, 8), blurRadius: 18, spreadRadius: -8),
  ];

  static const lg = [BoxShadow(color: Color(0x8C000000), offset: Offset(0, 18), blurRadius: 40)];
}

abstract final class Space {
  static const xs = 4.0;
  static const sm = 8.0;
  static const ms = 12.0;
  static const md = 16.0;
  static const lg = 24.0;
}

abstract final class Radii {
  static const sm = 10.0;
  static const md = 14.0;
  static const lg = 22.0;
  static const xl = 28.0;
  static const card = 32.0;
  static const full = 999.0;
}

abstract final class TextSizes {
  static const xs = 12.0;
  static const sm = 14.0;
  static const md = 16.0;
  static const lg = 20.0;
  static const xl = 24.0;
}

abstract final class Motion {
  static const press = Duration(milliseconds: 120);
  static const key = Duration(milliseconds: 150);
  static const state = Duration(milliseconds: 180);
  static const drawerIn = Duration(milliseconds: 240);
}

abstract final class Ease {
  static const out = Cubic(0.22, 1, 0.36, 1);
  static const inCurve = Cubic(0.4, 0, 1, 1);
}

/// Screen widths where the layout changes.
abstract final class Breakpoints {
  /// Details open as a dialog and History as a right drawer.
  static const tablet = 768.0;

  /// The menu stays open as a sidebar.
  static const sidebar = 1024.0;

  /// History docks as a right column.
  static const docked = 1280.0;
}

abstract final class Layout {
  /// The one card width on every screen.
  static const cardWidth = 460.0;

  /// Keypad cards on tablets (they shrink to fit).
  static const cardHeight = 736.0;
  static const sidebarWidth = 264.0;
  static const drawerWidth = 304.0;
  static const historyWidth = 320.0;
  static const controlHeight = 48.0;
  static const targetMin = 44.0;

  /// The shortest a key may get on a short screen.
  static const rowMinShort = 34.0;
}

abstract final class Fonts {
  static const sans = 'Inter';
  static const mono = 'JetBrainsMono';
  static const tabular = [FontFeature.tabularFigures()];
}
