import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/character.dart';

/// Couleur et icône de chaque rôle narratif (`role` Firestore).
const Map<String, (Color, IconData)> kNarrativeRoleStyle = {
  'principal': (Color(0xFFFFC94A), Icons.star_rounded),
  'antagoniste': (Color(0xFFFF4D5E), Icons.dangerous_rounded),
  'allié': (Color(0xFF22C55E), Icons.handshake_rounded),
  'rival': (Color(0xFF38BDF8), Icons.bolt_rounded),
  'mentor': (Color(0xFFA78BFA), Icons.school_rounded),
  'ambivalent': (Color(0xFFE879F9), Icons.contrast_rounded),
  'secondaire': (Color(0xFF9CA3AF), Icons.person_rounded),
};

/// Badge « Protagoniste », « Antagoniste »… du personnage.
///
/// Si le rôle dévoile l'intrigue (`role_masque`), le badge reste flou et
/// n'affiche le rôle qu'au toucher. En mode [compact] (cartes de grille), le
/// rôle masqué n'est pas montré du tout.
class NarrativeRoleBadge extends StatefulWidget {
  final Character character;
  final bool compact;

  const NarrativeRoleBadge({
    super.key,
    required this.character,
    this.compact = false,
  });

  @override
  State<NarrativeRoleBadge> createState() => _NarrativeRoleBadgeState();
}

class _NarrativeRoleBadgeState extends State<NarrativeRoleBadge> {
  bool _revealed = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.character;
    final visibleKey = c.narrativeRole?.toLowerCase();
    final hiddenKey = c.hiddenRole?.toLowerCase();

    if (visibleKey != null && kNarrativeRoleStyle.containsKey(visibleKey)) {
      return _pill(visibleKey, c.narrativeRoleLabel!);
    }
    if (widget.compact ||
        hiddenKey == null ||
        !kNarrativeRoleStyle.containsKey(hiddenKey)) {
      return const SizedBox.shrink();
    }

    final pill = _pill(hiddenKey, c.hiddenRoleLabel!);
    return Semantics(
      button: true,
      label: _revealed ? null : 'Rôle masqué (spoiler), toucher pour afficher',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _revealed = !_revealed),
        child: _revealed
            ? pill
            : Stack(
                alignment: Alignment.center,
                children: [
                  ExcludeSemantics(
                    child: ImageFiltered(
                      imageFilter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                      child: pill,
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.visibility_rounded,
                          size: 12, color: Colors.white),
                      const SizedBox(width: 4),
                      Text(
                        'RÔLE · SPOILER',
                        style: GoogleFonts.nunitoSans(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }

  Widget _pill(String key, String label) {
    final (color, icon) = kNarrativeRoleStyle[key]!;
    final compact = widget.compact;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 5 : 8,
        vertical: compact ? 2 : 4,
      ),
      decoration: BoxDecoration(
        color: Color.lerp(Colors.black, color, 0.28)!.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(compact ? 5 : 4),
        border: Border.all(color: color.withValues(alpha: 0.9)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: compact ? 10 : 12, color: color),
          SizedBox(width: compact ? 3 : 4),
          Text(
            label.toUpperCase(),
            maxLines: 1,
            style: GoogleFonts.nunitoSans(
              fontSize: compact ? 8.5 : 10,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}
