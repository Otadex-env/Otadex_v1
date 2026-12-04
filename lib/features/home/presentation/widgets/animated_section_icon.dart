import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Petites icônes animées en boucle douce qui remplacent les émojis fixes des
/// titres de l'Accueil.
enum SectionIconKind { flame, bars, sparkles, star, live }

class AnimatedSectionIcon extends StatefulWidget {
  final SectionIconKind kind;
  final double size;

  const AnimatedSectionIcon({super.key, required this.kind, this.size = 26});

  /// Reconnaît l'émoji placé en tête d'un titre (« 🔥 Tendances ») et renvoie
  /// l'icône animée qui le remplace, ou `null`.
  static ({SectionIconKind kind, String title})? fromTitle(String title) {
    const map = {
      '🔥': SectionIconKind.flame,
      '📈': SectionIconKind.bars,
      '🕐': SectionIconKind.sparkles,
      '⭐': SectionIconKind.star,
      '📺': SectionIconKind.live,
    };
    for (final e in map.entries) {
      if (title.startsWith(e.key)) {
        return (kind: e.value, title: title.substring(e.key.length).trim());
      }
    }
    return null;
  }

  @override
  State<AnimatedSectionIcon> createState() => _AnimatedSectionIconState();
}

class _AnimatedSectionIconState extends State<AnimatedSectionIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  Duration get _period => switch (widget.kind) {
        SectionIconKind.flame => const Duration(milliseconds: 900),
        SectionIconKind.bars => const Duration(milliseconds: 1400),
        SectionIconKind.sparkles => const Duration(milliseconds: 1600),
        SectionIconKind.star => const Duration(milliseconds: 2000),
        SectionIconKind.live => const Duration(milliseconds: 1800),
      };

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: _period);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Respecte « Supprimer les animations » du téléphone.
    if (MediaQuery.disableAnimationsOf(context)) {
      _ctrl
        ..stop()
        ..value = 0.5;
    } else if (!_ctrl.isAnimating) {
      _ctrl.repeat();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox.square(
        dimension: widget.size,
        child: CustomPaint(
          painter: _SectionIconPainter(widget.kind, _ctrl),
        ),
      ),
    );
  }
}

class _SectionIconPainter extends CustomPainter {
  final SectionIconKind kind;
  final Animation<double> t;

  _SectionIconPainter(this.kind, this.t) : super(repaint: t);

  static const _orange = Color(0xFFFF6B00);
  static const _gold = Color(0xFFFFC94A);
  static const _pink = Color(0xFFFF5C9A);
  static const _violet = Color(0xFF8B5CF6);
  static const _cyan = Color(0xFF38D9F5);
  static const _green = Color(0xFF22C55E);

  /// Va-et-vient 0 → 1 → 0 sur une période, décalé de [delay] (0..1).
  double _wave(double delay) =>
      0.5 - 0.5 * math.cos(2 * math.pi * ((t.value + delay) % 1));

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 30);
    switch (kind) {
      case SectionIconKind.flame:
        _flame(canvas);
      case SectionIconKind.bars:
        _bars(canvas);
      case SectionIconKind.sparkles:
        _sparkles(canvas);
      case SectionIconKind.star:
        _star(canvas);
      case SectionIconKind.live:
        _live(canvas);
    }
    canvas.restore();
  }

  void _flicker(Canvas c, double k, double tilt, void Function() draw) {
    c.save();
    c.translate(15, 27);
    c.rotate(tilt);
    c.scale(1 - 0.06 * k, 1 + 0.12 * k);
    c.translate(-15, -27);
    draw();
    c.restore();
  }

  void _flame(Canvas c) {
    final outer = Path()
      ..moveTo(15, 3)
      ..cubicTo(17, 8, 23, 11, 23, 18)
      ..arcToPoint(const Offset(7, 18), radius: const Radius.circular(8))
      ..cubicTo(7, 14, 9, 12, 11, 10)
      ..cubicTo(11, 13, 12, 14, 14, 15)
      ..cubicTo(13, 11, 14, 7, 15, 3)
      ..close();
    final inner = Path()
      ..moveTo(15, 14)
      ..cubicTo(16, 17, 19, 18, 19, 22)
      ..arcToPoint(const Offset(11, 22), radius: const Radius.circular(4))
      ..cubicTo(11, 20, 12, 19, 13, 18)
      ..cubicTo(13, 19, 14, 20, 15, 20)
      ..cubicTo(14, 18, 15, 16, 15, 14)
      ..close();
    final a = _wave(0), b = _wave(0.5);
    _flicker(c, a, (a - 0.5) * 0.09,
        () => c.drawPath(outer, Paint()..color = _orange));
    _flicker(c, b, (0.5 - b) * 0.09,
        () => c.drawPath(inner, Paint()..color = _gold));
  }

  void _bars(Canvas c) {
    const xs = [4.0, 10.0, 16.0, 22.0];
    const hs = [18.0, 22.0, 16.0, 20.0];
    const cs = [_cyan, _violet, _pink, _orange];
    for (var i = 0; i < 4; i++) {
      final h = hs[i] * (0.45 + 0.55 * _wave(i * 0.15));
      c.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(xs[i], 26 - h, 4, h), const Radius.circular(2)),
        Paint()..color = cs[i],
      );
    }
  }

  Path _spark(Offset o, double r) {
    final p = Path();
    for (var i = 0; i < 8; i++) {
      final ang = -math.pi / 2 + i * math.pi / 4;
      final d = i.isEven ? r : r * 0.3;
      final pt = o + Offset(math.cos(ang) * d, math.sin(ang) * d);
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    return p..close();
  }

  void _sparkles(Canvas c) {
    const items = [
      (Offset(15, 13), 10.0, _gold, 0.0),
      (Offset(24, 23), 4.0, _cyan, 0.33),
      (Offset(6, 23), 3.0, _pink, 0.66),
    ];
    for (final (o, r, color, delay) in items) {
      final k = _wave(delay);
      c.save();
      c.translate(o.dx, o.dy);
      c.rotate(k * math.pi / 4);
      c.scale(0.3 + 0.7 * k);
      c.drawPath(_spark(Offset.zero, r),
          Paint()..color = color.withValues(alpha: 0.3 + 0.7 * k));
      c.restore();
    }
  }

  void _star(Canvas c) {
    final p = Path();
    for (var i = 0; i < 10; i++) {
      final ang = -math.pi / 2 + i * math.pi / 5;
      final d = i.isEven ? 12.0 : 5.2;
      final pt = Offset(math.cos(ang) * d, math.sin(ang) * d);
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    p.close();
    // Petit « pop » au début de chaque cycle, puis repos.
    final v = t.value;
    final k = v < 0.4 ? math.sin(v / 0.4 * math.pi) : 0.0;
    c.save();
    c.translate(15, 15.5);
    c.rotate(-0.21 * k);
    c.scale(1 + 0.18 * k);
    c.drawPath(p, Paint()..color = _gold);
    c.restore();
  }

  void _live(Canvas c) {
    for (final delay in [0.0, 0.33]) {
      final k = (t.value + delay) % 1;
      c.drawCircle(
        const Offset(15, 15),
        6 + 7 * k,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = _green.withValues(alpha: 0.9 * (1 - k)),
      );
    }
    c.drawCircle(const Offset(15, 15), 5,
        Paint()..color = _green.withValues(alpha: 0.45 + 0.55 * _wave(0)));
  }

  @override
  bool shouldRepaint(_SectionIconPainter old) => old.kind != kind;
}
