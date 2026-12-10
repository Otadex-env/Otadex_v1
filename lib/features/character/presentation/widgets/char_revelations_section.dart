import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/models/character.dart';
import '../../../../core/theme/app_colors.dart';
import 'char_section_header.dart';

/// Faits qui dévoilent l'histoire (`revelations`) et état du personnage
/// (`etat`) : flous tant qu'on ne les touche pas, pour ne rien gâcher à ceux
/// qui n'ont pas fini la série.
class CharRevelationsSection extends StatelessWidget {
  final Character character;
  const CharRevelationsSection({super.key, required this.character});

  @override
  Widget build(BuildContext context) {
    final c = character;
    final state = c.lifeState == null
        ? null
        : kLifeStateLabels[c.lifeState!.toLowerCase()];
    final items = [
      if (c.hiddenRoleLabel != null) 'Rôle : ${c.hiddenRoleLabel}',
      if (state != null) 'État : $state',
      ...c.revelations,
    ];
    if (items.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CharSectionHeader(
            icon: Icons.visibility_off_rounded,
            title: 'Révélations',
            accent: c.accentColor,
            count: items.length,
          ),
          const SizedBox(height: 6),
          Text(
            'Contient des spoilers. Touche un élément pour le lire.',
            style: GoogleFonts.nunitoSans(
                fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < items.length; i++)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
              child: SpoilerTile(text: items[i], accent: c.accentColor),
            ),
        ],
      ),
    );
  }
}

/// Texte flouté qui se dévoile au toucher (et se recache au second toucher).
class SpoilerTile extends StatefulWidget {
  final String text;
  final Color accent;
  const SpoilerTile({super.key, required this.text, required this.accent});

  @override
  State<SpoilerTile> createState() => _SpoilerTileState();
}

class _SpoilerTileState extends State<SpoilerTile> {
  bool _revealed = false;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      widget.text,
      style: GoogleFonts.nunitoSans(
        fontSize: 14,
        color: AppColors.textPrimary,
        height: 1.4,
      ),
    );
    return Semantics(
      button: true,
      label: _revealed ? null : 'Révélation masquée, toucher pour afficher',
      child: GestureDetector(
        onTap: () => setState(() => _revealed = !_revealed),
        behavior: HitTestBehavior.opaque,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.backgroundElevated,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: widget.accent.withValues(alpha: 0.25)),
          ),
          child: _revealed
              ? text
              : Stack(
                  alignment: Alignment.center,
                  children: [
                    ExcludeSemantics(
                      child: ImageFiltered(
                        imageFilter: ImageFilter.blur(sigmaX: 7, sigmaY: 7),
                        child: text,
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.visibility_rounded,
                            size: 16, color: widget.accent),
                        const SizedBox(width: 6),
                        Text(
                          'Afficher',
                          style: GoogleFonts.nunitoSans(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: widget.accent,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
