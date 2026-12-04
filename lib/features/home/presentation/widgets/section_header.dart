import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../../core/theme/otadex_theme.dart';
import 'animated_section_icon.dart';

class SectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  const SectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final theme = OtadexTheme.of(context);
    final animated = AnimatedSectionIcon.fromTitle(title);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
      child: Row(
        children: [
          // Flexible + ellipsis : sur petit écran / police agrandie, le titre
          // cède la place au lien d'action au lieu de déborder de la Row.
          if (animated != null) ...[
            AnimatedSectionIcon(kind: animated.kind),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              animated?.title ?? title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.rajdhani(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: theme.textPrimary,
                letterSpacing: -0.3,
              ),
            ),
          ),
          if (actionLabel != null) ...[
            const SizedBox(width: 12),
            GestureDetector(
              onTap: onAction,
              child: Text(
                actionLabel!,
                style: GoogleFonts.nunitoSans(
                  fontSize: 13,
                  color: theme.textLink,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
