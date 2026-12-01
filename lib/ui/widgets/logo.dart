import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme.dart';

/// Which part of the SmartGrama mark to paint.
///
/// [full] is the complete icon. The other layers exist for Android adaptive
/// icons, where the launcher composes a [background] and a [foreground]
/// itself and uses [monochrome] for themed (Material You) icons.
enum LogoLayer { full, background, foreground, monochrome }

/// The SmartGrama mark: a gold map pin (surveying, GPS) holding a village
/// house, standing on green paddy terraces (land), on the brand's brown
/// with a soft sunrise glow — the same scene as the app's headers, reduced
/// to a symbol that still reads at 16 px.
///
/// Pure vector. The in-app [AppLogo] and every launcher icon
/// (tool/generate_icons.dart) are painted from this one class, so they
/// always match.
class SmartGramaMarkPainter extends CustomPainter {
  const SmartGramaMarkPainter({
    this.layer = LogoLayer.full,
    this.inset = 0,
    this.cornerRadius = 0,
    this.border = false,
  });

  final LogoLayer layer;

  /// Fraction of the canvas left empty on each side; the artwork is drawn
  /// in the square inside it. Background colours still fill the full
  /// canvas for the adaptive [LogoLayer.background] layer.
  final double inset;

  /// Corner radius of the tile as a fraction of its side (0 = square, for
  /// platforms that mask the icon themselves).
  final double cornerRadius;

  /// Thin gold rim, so the tile stands out on the brown app headers.
  final bool border;

  // Palette (brand colours plus two greens for the paddy terraces).
  static const _bgTop = Color(0xFF6E5131);
  static const _paddyLight = Color(0xFF86A53F);
  static const _paddy = Color(0xFF5E7A2E);
  static const _paddyDark = Color(0xFF3F5620);
  static const _pinLight = Color(0xFFF2D38E);
  static const _pinDark = Color(0xFFB7842F);

  @override
  void paint(Canvas canvas, Size size) {
    final full = Offset.zero & size;
    final side = size.shortestSide * (1 - 2 * inset);
    final r = Rect.fromCenter(center: full.center, width: side, height: side);
    // Maps artwork coordinates (0–1 inside r) to canvas points.
    Offset p(double x, double y) => Offset(r.left + x * side, r.top + y * side);

    switch (layer) {
      case LogoLayer.monochrome:
        _paintMonochrome(canvas, p, side);
        return;
      case LogoLayer.foreground:
        _paintPin(canvas, p, side);
        return;
      case LogoLayer.background:
        _paintBackdrop(canvas, full, p, side);
        return;
      case LogoLayer.full:
        final tile = RRect.fromRectAndRadius(r, Radius.circular(side * cornerRadius));
        canvas.save();
        canvas.clipRRect(tile);
        _paintBackdrop(canvas, r, p, side);
        _paintPin(canvas, p, side);
        canvas.restore();
        if (border) {
          canvas.drawRRect(
            tile.deflate(side * 0.012),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = side * 0.024
              ..color = Brand.goldLight.withValues(alpha: 0.55),
          );
        }
    }
  }

  /// Brown sky with sunrise glow, and the terraced paddy hills.
  void _paintBackdrop(Canvas canvas, Rect area, Offset Function(double, double) p, double side) {
    canvas.drawRect(
      area,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_bgTop, Brand.brown, Brand.brownDark],
          stops: [0, 0.55, 1],
        ).createShader(area),
    );
    // Sunrise glow behind the pin.
    final glowC = p(0.5, 0.42);
    canvas.drawCircle(
      glowC,
      side * 0.48,
      Paint()
        ..shader = RadialGradient(colors: [
          Brand.gold.withValues(alpha: 0.60),
          Brand.gold.withValues(alpha: 0.16),
          Brand.gold.withValues(alpha: 0),
        ], stops: const [0, 0.55, 1])
            .createShader(Rect.fromCircle(center: glowC, radius: side * 0.48)),
    );

    final left = area.left - 1, right = area.right + 1, bottom = area.bottom + 1;

    // Rising sun behind the far hill, as in the app headers.
    final sun = p(0.20, 0.585);
    canvas.drawCircle(sun, side * 0.15, Paint()..color = Brand.gold.withValues(alpha: 0.18));
    canvas.drawCircle(sun, side * 0.085, Paint()..color = const Color(0xFFE2B45C));

    // Far hill (left), darker for depth.
    final far = Path()
      ..moveTo(left, p(0, 0.70).dy)
      ..quadraticBezierTo(p(0.30, 0.60).dx, p(0.30, 0.60).dy, p(0.78, 0.80).dx, p(0.78, 0.80).dy)
      ..lineTo(right, bottom)
      ..lineTo(left, bottom)
      ..close();
    canvas.drawPath(far, Paint()..color = _paddyDark);

    // Coconut palm on the right, as in the app headers.
    _paintPalm(canvas, p, side);

    // Near hill with terraces.
    final hill = Path()
      ..moveTo(left, p(0, 0.86).dy)
      ..quadraticBezierTo(p(0.52, 0.64).dx, p(0.52, 0.64).dy, right, p(1, 0.80).dy)
      ..lineTo(right, bottom)
      ..lineTo(left, bottom)
      ..close();
    final hillTop = p(0.5, 0.72).dy;
    canvas.drawPath(
      hill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const [_paddyLight, _paddy],
        ).createShader(Rect.fromLTRB(area.left, hillTop, area.right, area.bottom)),
    );
    final terrace = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = side * 0.016
      ..strokeCap = StrokeCap.round
      ..color = Brand.goldLight.withValues(alpha: 0.45);
    for (final dy in [0.085, 0.165]) {
      canvas.drawPath(
        Path()
          ..moveTo(left, p(0, 0.86 + dy).dy)
          ..quadraticBezierTo(p(0.52, 0.64 + dy).dx, p(0.52, 0.64 + dy).dy, right, p(1, 0.80 + dy).dy),
        terrace,
      );
    }
  }

  void _paintPalm(Canvas canvas, Offset Function(double, double) p, double side) {
    const ink = _paddyDark;
    final base = p(0.80, 0.80), top = p(0.835, 0.515);
    canvas.drawPath(
      Path()
        ..moveTo(base.dx, base.dy)
        ..quadraticBezierTo(p(0.795, 0.63).dx, p(0.795, 0.63).dy, top.dx, top.dy),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = side * 0.022
        ..color = ink,
    );
    final frond = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = side * 0.018
      ..color = ink;
    const len = 0.13;
    for (var i = 0; i < 6; i++) {
      final a = -math.pi * 0.98 + i * (math.pi * 0.96 / 5);
      final end = top + Offset(math.cos(a) * len * side, (math.sin(a) * 0.45 + 0.42) * len * side);
      final ctrl = top + Offset(math.cos(a) * len * 0.55 * side, (math.sin(a) * 0.8 - 0.05) * len * side);
      canvas.drawPath(
          Path()
            ..moveTo(top.dx, top.dy)
            ..quadraticBezierTo(ctrl.dx, ctrl.dy, end.dx, end.dy),
          frond);
    }
  }

  /// Pin outline: a circle that narrows to a point standing on the hill.
  static Path _pinPath(Offset Function(double, double) p, double side) {
    const cx = 0.5, cy = 0.40, rad = 0.215, tipY = 0.80;
    final d = tipY - cy;
    final beta = math.acos(rad / d); // angle between "down" and each tangent
    final start = math.pi / 2 - beta; // right tangent point (y-down angles)
    final c = p(cx, cy);
    return Path()
      ..moveTo(p(cx, tipY).dx, p(cx, tipY).dy)
      ..lineTo(c.dx + math.cos(start) * rad * side, c.dy + math.sin(start) * rad * side)
      ..arcTo(Rect.fromCircle(center: c, radius: rad * side), start, -(2 * math.pi - 2 * beta), false)
      ..close();
  }

  void _paintPin(Canvas canvas, Offset Function(double, double) p, double side) {
    final pin = _pinPath(p, side);

    // Contact shadow on the hill, and a soft drop shadow.
    canvas.drawOval(
      Rect.fromCenter(center: p(0.5, 0.80), width: side * 0.20, height: side * 0.045),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.35)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, side * 0.008),
    );
    canvas.drawPath(
      pin.shift(Offset(0, side * 0.016)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.30)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, side * 0.014),
    );

    final bounds = pin.getBounds();
    canvas.drawPath(
      pin,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_pinLight, Brand.gold, _pinDark],
          stops: [0, 0.5, 1],
        ).createShader(bounds),
    );

    // Soft light along the upper-left edge for a little depth.
    canvas.save();
    canvas.clipPath(pin);
    canvas.drawPath(
      pin.shift(Offset(side * 0.012, side * 0.014)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = side * 0.022
        ..color = Colors.white.withValues(alpha: 0.18),
    );
    canvas.restore();

    // Cream window with the house.
    final win = p(0.5, 0.40);
    canvas.drawCircle(win, side * 0.150, Paint()..color = Brand.cream);
    _paintHouse(canvas, p, side, roof: Brand.terracotta, body: Brand.brownDark, door: Brand.gold);
  }

  void _paintHouse(Canvas canvas, Offset Function(double, double) p, double side,
      {required Color roof, required Color body, Color? door}) {
    // Body.
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromPoints(p(0.418, 0.392), p(0.582, 0.488)), Radius.circular(side * 0.008)),
      Paint()..color = body,
    );
    // Roof with eaves.
    canvas.drawPath(
      Path()
        ..moveTo(p(0.388, 0.402).dx, p(0.388, 0.402).dy)
        ..lineTo(p(0.5, 0.318).dx, p(0.5, 0.318).dy)
        ..lineTo(p(0.612, 0.402).dx, p(0.612, 0.402).dy)
        ..close(),
      Paint()
        ..color = roof
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.fill,
    );
    if (door != null) {
      canvas.drawRRect(
        RRect.fromRectAndCorners(Rect.fromPoints(p(0.478, 0.428), p(0.522, 0.488)),
            topLeft: Radius.circular(side * 0.012), topRight: Radius.circular(side * 0.012)),
        Paint()..color = door,
      );
    }
  }

  /// Single-colour silhouette for Android themed icons: pin with a hole and
  /// the house inside it.
  void _paintMonochrome(Canvas canvas, Offset Function(double, double) p, double side) {
    final white = Paint()..color = Colors.white;
    canvas.saveLayer(null, Paint());
    canvas.drawPath(_pinPath(p, side), white);
    canvas.drawCircle(p(0.5, 0.40), side * 0.150, Paint()..blendMode = BlendMode.clear);
    _paintHouse(canvas, p, side, roof: Colors.white, body: Colors.white);
    canvas.drawRRect(
      RRect.fromRectAndCorners(Rect.fromPoints(p(0.478, 0.428), p(0.522, 0.488)),
          topLeft: Radius.circular(side * 0.012), topRight: Radius.circular(side * 0.012)),
      Paint()..blendMode = BlendMode.clear,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant SmartGramaMarkPainter old) =>
      old.layer != layer || old.inset != inset || old.cornerRadius != cornerRadius || old.border != border;
}

/// The app mark as a rounded tile, for use inside the app.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 48});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.235),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.30), blurRadius: size * 0.22, offset: Offset(0, size * 0.07)),
          ],
        ),
        child: CustomPaint(
          painter: const SmartGramaMarkPainter(cornerRadius: 0.235, border: true),
          size: Size.square(size),
        ),
      );
}

/// "SmartGrama" set in two tones: Smart in white (or brown on light
/// backgrounds), Grama in the brand gold.
class BrandWordmark extends StatelessWidget {
  const BrandWordmark({super.key, this.fontSize = 24, this.onDark = true, this.suffix});
  final double fontSize;
  final bool onDark;

  /// Optional plain text after the name, e.g. a version number.
  final String? suffix;

  @override
  Widget build(BuildContext context) => Text.rich(
        TextSpan(
          style: TextStyle(
            fontFamily: AppFonts.latin,
            fontSize: fontSize,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.02 * fontSize,
            height: 1.15,
          ),
          children: [
            TextSpan(text: 'Smart', style: TextStyle(color: onDark ? Colors.white : Brand.brownDark)),
            TextSpan(text: 'Grama', style: TextStyle(color: onDark ? Brand.gold : const Color(0xFFA9792B))),
            if (suffix != null)
              TextSpan(
                text: ' $suffix',
                style: TextStyle(
                    fontWeight: FontWeight.w500, color: onDark ? Colors.white70 : Brand.muted, letterSpacing: 0),
              ),
          ],
        ),
        maxLines: 1,
      );
}
