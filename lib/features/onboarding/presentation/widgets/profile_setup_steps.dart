import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_colors.dart';

/// Repère affiché après l'inscription : 1 compte (fait), 2 âge, 3 goûts.
/// Il dit où l'on en est et pourquoi on pose ces questions.
class ProfileSetupSteps extends StatelessWidget {
  final int step;
  final String reason;

  const ProfileSetupSteps({
    super.key,
    required this.step,
    required this.reason,
  });

  static const _labels = ['Compte', 'Âge', 'Goûts'];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (var i = 0; i < _labels.length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      height: 4,
                      decoration: BoxDecoration(
                        color: i < step
                            ? AppColors.accent
                            : AppColors.borderSubtle,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      i + 1 < step ? '${_labels[i]} ✓' : _labels[i],
                      style: GoogleFonts.nunitoSans(
                        fontSize: 11,
                        fontWeight:
                            i + 1 == step ? FontWeight.w800 : FontWeight.w600,
                        color: i < step
                            ? AppColors.textPrimary
                            : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 14),
        Text(
          'Étape $step sur ${_labels.length}',
          style: GoogleFonts.nunitoSans(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: AppColors.accent,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          reason,
          style: GoogleFonts.nunitoSans(
            fontSize: 13,
            color: AppColors.textSecondary,
            height: 1.4,
          ),
        ),
      ],
    );
  }
}
