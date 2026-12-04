import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/providers/otadex_providers.dart';
import '../../../core/router/app_router.dart';
import '../../../core/services/user_profile_sync.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/skeleton_loader.dart';
import 'widgets/profile_setup_steps.dart';

class _Category {
  final String name;
  final String asset;
  final String example;

  const _Category(this.name, this.asset, this.example);
}

const List<_Category> _categories = [
  _Category('Shōnen', 'assets/images/categories/shonen.svg', 'One Piece, Naruto, MHA'),
  _Category('Shōjo', 'assets/images/categories/shojo.svg', 'Fruits Basket, Sailor Moon'),
  _Category('Seinen', 'assets/images/categories/seinen.svg', 'Berserk, Vinland Saga'),
  _Category('Josei', 'assets/images/categories/josei.svg', 'Nana, Chihayafuru'),
  _Category('Manhwa', 'assets/images/categories/manhwa.svg', 'Solo Leveling, Tower of God'),
  _Category('Webtoon', 'assets/images/categories/webtoon.svg', 'Lore Olympus, True Beauty'),
  _Category('Donghua', 'assets/images/categories/donghua.svg', "The King's Avatar, MDZS"),
  _Category('Isekai', 'assets/images/categories/isekai.svg', 'Re:Zero, Sword Art Online'),
  _Category('Mecha', 'assets/images/categories/mecha.svg', 'Gundam, Evangelion'),
  _Category('Slice of Life', 'assets/images/categories/slice_of_life.svg', 'Your Lie in April, Clannad'),
];

class InterestsScreen extends StatefulWidget {
  const InterestsScreen({super.key});

  @override
  State<InterestsScreen> createState() => _InterestsScreenState();
}

class _InterestsScreenState extends State<InterestsScreen> {
  final Set<int> _selected = {};
  bool _isLoading = false;

  bool get _canValidate => _selected.length >= 3;

  void _toggle(int idx) {
    setState(() {
      if (_selected.contains(idx)) {
        _selected.remove(idx);
      } else {
        _selected.add(idx);
      }
    });
  }

  Future<void> _onConfirm() async {
    if (!_canValidate || _isLoading) return;
    setState(() => _isLoading = true);

    final interests = _selected.map((i) => _categories[i].name).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.keyUserInterests, jsonEncode(interests));
    UserProfileSync.saveInterests(interests);
    if (mounted) {
      ProviderScope.containerOf(context, listen: false)
          .invalidate(recommendedCharactersProvider);
    }
    await prefs.setBool(AppConstants.keyOnboardingCompleted, true);

    if (!mounted) return;
    setState(() => _isLoading = false);

    final username = prefs.getString('user_pseudo') ?? 'fan';

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Bienvenue sur OTADEX, $username 🔥',
          style: GoogleFonts.nunitoSans(color: AppColors.textPrimary),
        ),
        backgroundColor: AppColors.backgroundCard,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 3),
      ),
    );

    // L'écran d'âge attend ce `true` pour ramener à l'écran d'origine.
    if (context.canPop()) {
      context.pop(true);
    } else {
      context.go(AppRouter.home);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundDeep,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(),
            _buildCounter(),
            Expanded(child: _buildGrid()),
            _buildCTA(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () => context.pop(),
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.backgroundCard,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: const Icon(
                Icons.arrow_back_ios_new_rounded,
                color: AppColors.textPrimary,
                size: 18,
              ),
            ),
          ),
          const SizedBox(height: 16),
          const ProfileSetupSteps(
            step: 3,
            reason: 'Dernière étape : tes goûts remplissent la section '
                '« Recommandés pour toi » de l’accueil. Tu pourras les '
                'changer plus tard.',
          ),
          const SizedBox(height: 14),
          Text(
            'Tes univers préférés',
            style: GoogleFonts.rajdhani(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Sélectionne au moins 3 catégories pour personnaliser ton expérience OTADEX',
            maxLines: 2,
            style: GoogleFonts.nunitoSans(
              fontSize: 14,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCounter() {
    final count = _selected.length;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Center(
        child: Text(
          '$count / 3 minimum',
          style: GoogleFonts.nunitoSans(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: _canValidate ? AppColors.accent : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildGrid() {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    return LayoutBuilder(
      builder: (context, constraints) {
        // Largeur d'une tuile : (largeur - 2×16 de marge - 2×12 d'espacement) / 3.
        final tileWidth = (constraints.maxWidth - 32 - 24) / 3;
        // Le ratio 111/130 vaut pour la largeur seule ; le contenu (emoji +
        // nom sur 2 lignes + exemple) grandit avec la police système, d'où un
        // plancher en hauteur absolue.
        final tileHeight =
            math.max(tileWidth * 170 / 111, 90 + 50 * textScale);
        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            mainAxisExtent: tileHeight,
          ),
          itemCount: _categories.length,
          itemBuilder: (_, i) => _CategoryCard(
            category: _categories[i],
            isSelected: _selected.contains(i),
            onTap: () => _toggle(i),
          ),
        );
      },
    );
  }

  Widget _buildCTA() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 350),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeIn,
        transitionBuilder: (child, animation) => SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.35),
            end: Offset.zero,
          ).animate(animation),
          child: FadeTransition(opacity: animation, child: child),
        ),
        child: _canValidate
            ? SizedBox(
                key: const ValueKey('active'),
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _onConfirm,
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size.fromHeight(56),
                    backgroundColor: AppColors.accent,
                    foregroundColor: AppColors.backgroundDeep,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: _isLoading
                      ? shimmerBox(width: 22, height: 22, radius: 11)
                      : Text(
                          "C'est parti ! →",
                          style: GoogleFonts.nunitoSans(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: AppColors.backgroundDeep,
                          ),
                        ),
                ),
              )
            : SizedBox(
                key: const ValueKey('disabled'),
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: null,
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size.fromHeight(56),
                    backgroundColor: AppColors.backgroundCard,
                    disabledBackgroundColor: AppColors.backgroundCard,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    'Sélectionne 3 catégories minimum',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.nunitoSans(
                      fontSize: 14,
                      color: AppColors.textDisabled,
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _CategoryCard extends StatefulWidget {
  final _Category category;
  final bool isSelected;
  final VoidCallback onTap;

  const _CategoryCard({
    required this.category,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<_CategoryCard> createState() => _CategoryCardState();
}

class _CategoryCardState extends State<_CategoryCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 120),
    );
    _scale = Tween<double>(begin: 1.0, end: 0.94).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _onTap() async {
    await _ctrl.forward();
    widget.onTap();
    await _ctrl.reverse();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _onTap,
      child: AnimatedBuilder(
        animation: _scale,
        builder: (_, child) =>
            Transform.scale(scale: _scale.value, child: child),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            color: widget.isSelected
                ? AppColors.accentGlow.withValues(alpha: 0.18)
                : AppColors.backgroundCard,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color:
                  widget.isSelected ? AppColors.accent : AppColors.borderSubtle,
              width: widget.isSelected ? 1.5 : 1.0,
            ),
          ),
          child: Stack(
            children: [
              Center(
                child: Padding(
                  padding:
                      const EdgeInsets.fromLTRB(6, 8, 6, 10),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Expanded(
                        child: SvgPicture.asset(
                          widget.category.asset,
                          fit: BoxFit.contain,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.category.name,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: GoogleFonts.rajdhani(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.category.example,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.nunitoSans(
                          fontSize: 9,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (widget.isSelected)
                Positioned(
                  top: 7,
                  right: 7,
                  child: Container(
                    width: 18,
                    height: 18,
                    decoration: const BoxDecoration(
                      color: AppColors.accent,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_rounded,
                      color: Colors.white,
                      size: 11,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
