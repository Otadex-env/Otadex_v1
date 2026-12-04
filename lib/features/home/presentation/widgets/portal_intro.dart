import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// « Le portail » : à la première ouverture de la journée, un anneau de
/// lumière s'ouvre sur l'Accueil, des pétales et des étincelles s'en
/// échappent et le logo apparaît puis s'efface (environ 2,6 s). Un toucher
/// l'interrompt ; il ne joue pas si le téléphone demande moins d'animations.
class PortalIntro extends StatefulWidget {
  final Widget child;
  const PortalIntro({super.key, required this.child});

  static const _prefKey = 'portal_intro_last_day';

  @override
  State<PortalIntro> createState() => _PortalIntroState();
}

class _PortalIntroState extends State<PortalIntro>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  )..addStatusListener((s) {
      if (s == AnimationStatus.completed) _stop();
    });
  bool _show = false;
  final _particles = _Particle.burst(90, math.Random(7));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybePlay());
  }

  Future<void> _maybePlay() async {
    if (!mounted || MediaQuery.disableAnimationsOf(context)) return;
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    final today = '${now.year}-${now.month}-${now.day}';
    if (prefs.getString(PortalIntro._prefKey) == today) return;
    await prefs.setString(PortalIntro._prefKey, today);
    if (!mounted) return;
    setState(() => _show = true);
    _ctrl.forward(from: 0);
  }

  void _stop() {
    if (!mounted) return;
    _ctrl.stop();
    setState(() => _show = false);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        if (_show)
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _stop,
              child: AnimatedBuilder(
                animation: _ctrl,
                builder: (context, _) {
                  final ms = _ctrl.value * 2600;
                  // Material transparent : sans lui, les textes posés hors du
                  // Scaffold s'affichent soulignés en jaune.
                  return Material(
                    type: MaterialType.transparency,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        CustomPaint(painter: _PortalPainter(ms, _particles)),
                        _Title(ms: ms),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
      ],
    );
  }
}

class _Title extends StatelessWidget {
  final double ms;
  const _Title({required this.ms});

  @override
  Widget build(BuildContext context) {
    // 250 → 900 ms : apparition avec léger dépassement ; 2100 → 2600 : fondu.
    final k = ((ms - 250) / 650).clamp(0.0, 1.0);
    final out = ((ms - 2100) / 500).clamp(0.0, 1.0);
    final opacity = (Curves.easeOut.transform(k) * (1 - out)).clamp(0.0, 1.0);
    final scale = 0.6 + 0.4 * Curves.easeOutBack.transform(k) + 0.1 * out;
    return Align(
      alignment: const Alignment(0, -0.1),
      child: Opacity(
        opacity: opacity,
        child: Transform.scale(
          scale: scale,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text.rich(
                TextSpan(children: [
                  const TextSpan(text: 'OTA'),
                  TextSpan(
                      text: 'DEX',
                      style: TextStyle(color: Colors.orange.shade700)),
                ]),
                style: GoogleFonts.rajdhani(
                  fontSize: 44,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  letterSpacing: 1.5,
                  shadows: const [
                    Shadow(color: Colors.black87, blurRadius: 18),
                  ],
                ),
              ),
              Text(
                'Bienvenue dans le monde des animés',
                style: GoogleFonts.nunitoSans(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                  shadows: const [
                    Shadow(color: Colors.black87, blurRadius: 12),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Particle {
  final double vx, vy, g, spin, size, fade;
  final bool petal;
  final Color color;
  const _Particle(this.vx, this.vy, this.g, this.spin, this.size, this.fade,
      this.petal, this.color);

  static const _sparkColors = [
    Color(0xFFFF6B00),
    Color(0xFFFFC94A),
    Color(0xFFFF5C9A),
    Color(0xFF8B5CF6),
    Color(0xFF38D9F5),
    Colors.white,
  ];

  static List<_Particle> burst(int n, math.Random r) {
    double rnd(double a, double b) => a + r.nextDouble() * (b - a);
    return List.generate(n, (i) {
      final petal = r.nextDouble() < 0.45;
      final ang = rnd(0, 2 * math.pi), sp = rnd(1.5, 5.5);
      return _Particle(
        math.cos(ang) * sp,
        math.sin(ang) * sp,
        petal ? 0.03 : 0.01,
        rnd(-0.1, 0.1),
        petal ? rnd(4, 7) : rnd(4, 9),
        rnd(0.006, 0.012),
        petal,
        petal
            ? (r.nextDouble() < 0.7
                ? const Color(0xFFFFB7D0)
                : const Color(0xFFFF8FB8))
            : _sparkColors[i % _sparkColors.length],
      );
    });
  }
}

class _PortalPainter extends CustomPainter {
  final double ms;
  final List<_Particle> parts;
  _PortalPainter(this.ms, this.parts);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.45);
    final maxR = math.sqrt(size.width * size.width + size.height * size.height);

    // Anneau qui s'ouvre (0 → 900 ms) sur un fond nuit.
    final k = (ms / 900).clamp(0.0, 1.0);
    if (k < 1) {
      final e = 1 - math.pow(1 - k, 3).toDouble();
      final r = e * maxR;
      final hole = Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addOval(Rect.fromCircle(center: center, radius: r));
      canvas.drawPath(hole, Paint()..color = const Color(0xFF05050A));
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10
          ..shader = const SweepGradient(
            colors: [Color(0xFFFFC94A), Color(0xFFFF6B00), Color(0xFFFFC94A)],
          ).createShader(Rect.fromCircle(center: center, radius: r + 1))
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
    }

    // Pétales et étincelles à partir de 250 ms (positions calculées à 60 i/s).
    final f = (ms - 250) / 16.67;
    if (f <= 0) return;
    for (final p in parts) {
      final life = 1 - p.fade * f;
      if (life <= 0) continue;
      final drag = (1 - math.pow(0.985, f)) / 0.015;
      final pos = center + Offset(p.vx * drag, p.vy * drag + 0.5 * p.g * f * f);
      final paint = Paint()..color = p.color.withValues(alpha: life);
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(p.spin * f);
      if (p.petal) {
        canvas.drawOval(
            Rect.fromCenter(
                center: Offset.zero, width: p.size * 2, height: p.size * 1.1),
            paint);
      } else {
        final s = Path();
        for (var i = 0; i < 8; i++) {
          final a = i * math.pi / 4;
          final d = i.isEven ? p.size : p.size * 0.22;
          final pt = Offset(math.cos(a) * d, math.sin(a) * d);
          i == 0 ? s.moveTo(pt.dx, pt.dy) : s.lineTo(pt.dx, pt.dy);
        }
        canvas.drawPath(s..close(), paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_PortalPainter old) => old.ms != ms;
}
