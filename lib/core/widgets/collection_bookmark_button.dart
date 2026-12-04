import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/character.dart';
import '../providers/anilist_providers.dart';
import '../theme/app_colors.dart';
import 'collection_toggle.dart';

/// Signet des cartes : ajoute ou retire le personnage de la collection.
/// Au passage à « ajouté » : le bouton se remplit d'orange, rebondit, une
/// gerbe de points jaillit et le téléphone vibre légèrement. Le message
/// (« Ajouté à ta collection ») vient de [toggleCollection].
class CollectionBookmarkButton extends ConsumerStatefulWidget {
  final Character character;
  final double size;

  const CollectionBookmarkButton({
    super.key,
    required this.character,
    this.size = 28,
  });

  @override
  ConsumerState<CollectionBookmarkButton> createState() =>
      _CollectionBookmarkButtonState();
}

class _CollectionBookmarkButtonState
    extends ConsumerState<CollectionBookmarkButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 550),
  );

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _onTap(bool wasCollected) async {
    await toggleCollection(context, ref, widget.character);
    if (!mounted) return;
    final nowCollected = ref.read(isCollectedProvider(widget.character.id));
    if (!wasCollected && nowCollected) {
      HapticFeedback.lightImpact();
      if (!MediaQuery.disableAnimationsOf(context)) _ctrl.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final collected = ref.watch(isCollectedProvider(widget.character.id));
    final s = widget.size;
    return Semantics(
      button: true,
      label: collected ? 'Retirer de ta collection' : 'Ajouter à ta collection',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _onTap(collected),
        child: SizedBox.square(
          dimension: s + 12,
          child: AnimatedBuilder(
            animation: _ctrl,
            builder: (context, _) {
              final v = _ctrl.value;
              // Rebond : 0.7 → 1.15 → 1.
              final scale = _ctrl.isAnimating
                  ? (v < 0.35
                      ? 0.7 + 0.45 * Curves.easeOut.transform(v / 0.35)
                      : 1.15 - 0.15 * Curves.easeIn.transform((v - 0.35) / 0.65))
                  : 1.0;
              return Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  if (_ctrl.isAnimating)
                    CustomPaint(
                      size: Size.square(s),
                      painter: _BurstPainter(v),
                    ),
                  Transform.scale(
                    scale: scale,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: s,
                      height: s,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: collected
                            ? AppColors.accent
                            : Colors.black.withValues(alpha: 0.55),
                        border: Border.all(
                          color: collected
                              ? AppColors.accent
                              : Colors.white.withValues(alpha: 0.35),
                          width: 1.4,
                        ),
                      ),
                      child: Icon(
                        collected
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_add_outlined,
                        color: Colors.white,
                        size: s * 0.56,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _BurstPainter extends CustomPainter {
  final double t;
  _BurstPainter(this.t);

  static const _colors = [Color(0xFFFF6B00), Color(0xFFFFC94A)];

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final dist = size.width * (0.45 + 0.75 * Curves.easeOut.transform(t));
    final alpha = (1 - t).clamp(0.0, 1.0);
    for (var i = 0; i < 10; i++) {
      final a = i / 10 * 2 * math.pi;
      canvas.drawCircle(
        c + Offset(math.cos(a), math.sin(a)) * dist,
        2.6 * (1 - 0.6 * t),
        Paint()..color = _colors[i % 2].withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.t != t;
}
