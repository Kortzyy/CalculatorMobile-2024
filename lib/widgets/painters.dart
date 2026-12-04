// Painters for the Neo-Tactile look: the lit backdrop, the glass card with
// its cyan rim, sunken (inset) surfaces and the light edge on pills.

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';

/// The page behind everything: a cool light from the top left, faint blue
/// and cyan glows, near-black to the right.
class BackdropPainter extends CustomPainter {
  const BackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment(-0.36, -1),
          end: Alignment(0.36, 1),
          colors: [Color(0xFF181C22), Color(0xFF0C0E12), Color(0xFF08090C)],
          stops: [0, 0.55, 1],
        ).createShader(rect),
    );
    final vmax = math.max(size.width, size.height);
    _glow(canvas, size, Offset(0, size.height * 0.18), 0.75 * vmax, 0.60 * vmax, const Color(0x6BC4CEDE), 0.7);
    _glow(canvas, size, Offset(size.width * 0.32, 0), 0.50 * vmax, 0.40 * vmax, const Color(0x24AAB6C8), 0.7);
    _glow(
      canvas,
      size,
      Offset(size.width * 0.9, size.height * 0.1),
      0.70 * vmax,
      0.60 * vmax,
      const Color(0x1A2F6BEB),
      0.62,
    );
    _glow(canvas, size, Offset(size.width, size.height), 0.80 * vmax, 0.70 * vmax, const Color(0x1422D3EE), 0.6);
  }

  /// An elliptical radial glow: [color] at [center], gone at [fade] of the radius.
  static void _glow(Canvas canvas, Size size, Offset center, double rx, double ry, Color color, double fade) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(rx, ry);
    final unit = Rect.fromCircle(center: Offset.zero, radius: 1);
    final paint = Paint()
      ..shader = RadialGradient(colors: [color, color.withValues(alpha: 0)], stops: [0, fade]).createShader(unit);
    canvas.drawRect(Rect.fromLTWH(-center.dx / rx, -center.dy / ry, size.width / rx, size.height / ry), paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(BackdropPainter oldDelegate) => false;
}

/// A CSS-like box shadow, drawn only outside [rrect] so it never shows
/// through a see-through surface.
void paintOuterShadow(Canvas canvas, RRect rrect, BoxShadow shadow) {
  final shape = rrect.shift(shadow.offset).inflate(shadow.spreadRadius);
  final paint = Paint()
    ..color = shadow.color
    ..maskFilter = shadow.blurRadius > 0 ? MaskFilter.blur(BlurStyle.normal, shadow.blurRadius / 2) : null;
  canvas.save();
  canvas.clipPath(
    Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(rrect.outerRect.inflate(shadow.blurRadius * 2 + shadow.spreadRadius.abs() + 200))
      ..addRRect(rrect),
  );
  canvas.drawRRect(shape, paint);
  canvas.restore();
}

/// The calculator card: glass fill, a soft white sheen at the top left,
/// cyan light spilling from the left and lower right, and a 1.5px rim that
/// is cyan along the left and the lower right.
class GlassCardPainter extends CustomPainter {
  const GlassCardPainter({this.radius = Radii.card, this.halo = false});

  final double radius;

  /// A soft cool halo behind the card, on tablets.
  final bool halo;

  static const _shadows = [
    BoxShadow(color: Color(0x8022D3EE), offset: Offset(-12, 0), blurRadius: 40, spreadRadius: -18),
    BoxShadow(color: Color(0x6B22D3EE), offset: Offset(14, 18), blurRadius: 48, spreadRadius: -22),
    BoxShadow(color: Color(0xB3000000), offset: Offset(0, 40), blurRadius: 80, spreadRadius: -24),
    BoxShadow(color: Color(0x59000000), offset: Offset(0, 14), blurRadius: 28),
  ];

  static const _halo = BoxShadow(color: Color(0x1F9FB4D2), blurRadius: 120, spreadRadius: 10);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));

    if (halo) paintOuterShadow(canvas, rrect, _halo);
    for (final s in _shadows) {
      paintOuterShadow(canvas, rrect, s);
    }

    // Glass fill
    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment(-0.5, -1),
          end: Alignment(0.5, 1),
          colors: [Color(0xD6525863), Color(0xE03C414B), Color(0xE6262A31)],
          stops: [0, 0.45, 1],
        ).createShader(rect),
    );

    // White sheen at the top left
    canvas.save();
    canvas.clipRRect(rrect);
    canvas.scale(size.width * 1.3, size.height * 0.55);
    final unit = Rect.fromCircle(center: Offset.zero, radius: 1);
    canvas.drawRect(
      unit,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x1FFFFFFF), Color(0x00FFFFFF)],
          stops: [0, 0.7],
        ).createShader(unit),
    );
    canvas.restore();

    // Rim
    final rim = rrect.deflate(0.75);
    canvas.drawRRect(
      rim,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..shader = const SweepGradient(
          transform: GradientRotation(-math.pi / 2),
          colors: [
            Color(0x61FFFFFF),
            Color(0x29FFFFFF),
            Color(0x14FFFFFF),
            Color(0xB322D3EE),
            Color(0xF222D3EE),
            Color(0x4D22D3EE),
            Color(0x1AFFFFFF),
            Color(0x8C22D3EE),
            Color(0xF222D3EE),
            Color(0x8C22D3EE),
            Color(0x61FFFFFF),
          ],
          stops: [0, 0.10, 0.26, 0.37, 0.43, 0.52, 0.59, 0.68, 0.80, 0.91, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(GlassCardPainter oldDelegate) => oldDelegate.radius != radius || oldDelegate.halo != halo;
}

/// A sunken surface: the display screen, fields, lists and trays.
/// `inset 0 2px 10px rgba(0,0,0,.45), inset 0 0 0 1px rgba(255,255,255,.05)`.
class InsetPainter extends CustomPainter {
  const InsetPainter({
    required this.radius,
    this.fill = AppColors.inset,
    this.glowCorner = false,
    this.border,
    this.borderWidth = 1,
    this.shadowBlur = 10,
    this.shadowOpacity = 0.45,
  });

  final double radius;
  final Color fill;

  /// A faint cyan light in the lower right corner, as on the display.
  final bool glowCorner;

  /// A visible edge (fields), drawn over the inner shadow.
  final Color? border;
  final double borderWidth;
  final double shadowBlur;
  final double shadowOpacity;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final r = math.min(radius, size.shortestSide / 2);
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(r));
    canvas.drawRRect(rrect, Paint()..color = fill);

    if (glowCorner) {
      canvas.save();
      canvas.clipRRect(rrect);
      canvas.translate(size.width, size.height);
      canvas.scale(size.width * 0.9, size.height * 0.7);
      final unit = Rect.fromCircle(center: Offset.zero, radius: 1);
      canvas.drawRect(
        unit,
        Paint()
          ..shader = const RadialGradient(
            colors: [Color(0x1722D3EE), Color(0x0022D3EE)],
            stops: [0, 0.7],
          ).createShader(unit),
      );
      canvas.restore();
    }

    // Inner shadow: a blurred frame around a hole offset 2px down
    canvas.save();
    canvas.clipRRect(rrect);
    final hole = rrect.shift(const Offset(0, 2));
    final frame = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(rect.inflate(shadowBlur * 2 + 4))
      ..addRRect(hole);
    canvas.drawPath(
      frame,
      Paint()
        ..color = AppColors.blackA(shadowOpacity)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, shadowBlur / 2),
    );
    canvas.restore();

    final edge = border;
    if (edge != null) {
      canvas.drawRRect(
        rrect.deflate(borderWidth / 2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = borderWidth
          ..color = edge,
      );
    } else {
      canvas.drawRRect(
        rrect.deflate(0.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = AppColors.whiteA(0.05),
      );
    }
  }

  @override
  bool shouldRepaint(InsetPainter oldDelegate) =>
      oldDelegate.radius != radius ||
      oldDelegate.fill != fill ||
      oldDelegate.border != border ||
      oldDelegate.glowCorner != glowCorner ||
      oldDelegate.borderWidth != borderWidth;
}

/// The light top edge and lower shade that make a pill look raised, or the
/// shade at the top that makes it look pressed in.
class PillEdgePainter extends CustomPainter {
  const PillEdgePainter({required this.radius, required this.pressed, this.highlight = 0.9, this.ring});

  final double radius;
  final bool pressed;

  /// Opacity of the white top edge.
  final double highlight;

  /// A 1px inner ring (gray function keys).
  final Color? ring;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final r = math.min(radius, size.shortestSide / 2);
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(r));
    canvas.save();
    canvas.clipRRect(rrect);
    if (pressed) {
      canvas.drawRect(
        rect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x33141E32), Color(0x00141E32)],
            stops: [0, 0.35],
          ).createShader(rect),
      );
    } else {
      canvas.drawRect(
        rect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x00141E32), Color(0x1A141E32)],
            stops: [0.75, 1],
          ).createShader(rect),
      );
      canvas.drawRRect(
        rrect.deflate(0.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.whiteA(highlight), AppColors.whiteA(0)],
            stops: const [0, 0.22],
          ).createShader(rect),
      );
    }
    final ringColor = ring;
    if (ringColor != null) {
      canvas.drawRRect(
        rrect.deflate(0.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = ringColor,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(PillEdgePainter oldDelegate) =>
      oldDelegate.pressed != pressed ||
      oldDelegate.radius != radius ||
      oldDelegate.highlight != highlight ||
      oldDelegate.ring != ring;
}
