import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_provider.dart';
import '../../../core/theme/otadex_theme.dart';
import '../../../core/providers/anilist_providers.dart';
import '../../../core/providers/fan_score_provider.dart';
import '../../../core/subscription/rank_providers.dart';
import '../../../core/providers/user_profile_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/theme_mode_provider.dart';
import 'widgets/change_password_sheet.dart';
import 'widgets/edit_profile_sheet.dart';
import 'widgets/kage_banner.dart';
import 'widgets/plan_section.dart';
import 'widgets/profile_hero.dart';
import 'widgets/profile_logout_footer.dart';
import 'widgets/profile_stat_row.dart';
import 'widgets/profile_tab_bar.dart';
import 'widgets/profile_tab_content.dart';
import 'widgets/settings_section.dart';
import 'widgets/subscription_card.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  int _selectedTab = 0;
  // Désactivé tant que l'utilisateur n'a pas explicitement accepté (la
  // permission Android n'est demandée qu'à l'activation de l'interrupteur).
  bool _notificationsEnabled = false;
  bool _showKageBanner = true;
  String _billingCycle = 'mensuel';
  int _devTapCount = 0;

  @override
  void initState() {
    super.initState();
    _loadNotificationPref();
  }

  Future<void> _loadNotificationPref() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getBool(AppConstants.keyNotificationsEnabled);
    var granted = false;
    try {
      granted = OneSignal.Notifications.permission;
    } catch (_) {
      // SDK non prêt : on reste sur « désactivé ».
    }
    // L'interrupteur ne peut être ON que si la permission Android est accordée.
    if (mounted) setState(() => _notificationsEnabled = (saved ?? false) && granted);
  }

  Future<void> _onNotificationsChanged(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    if (!enabled) {
      setState(() => _notificationsEnabled = false);
      try {
        await OneSignal.User.pushSubscription.optOut();
      } catch (_) {}
      await prefs.setBool(AppConstants.keyNotificationsEnabled, false);
      return;
    }

    // Tap explicite sur l'interrupteur : c'est ici, et seulement ici, que la
    // permission POST_NOTIFICATIONS est demandée.
    var granted = false;
    try {
      granted = await OneSignal.Notifications.requestPermission(true);
      if (granted) await OneSignal.User.pushSubscription.optIn();
    } catch (_) {
      granted = false;
    }
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _notificationsEnabled = granted);
    await prefs.setBool(AppConstants.keyNotificationsEnabled, granted);
    if (!granted) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            "Notifications non autorisées. Active-les pour OTADEX dans les "
            "réglages d'Android.",
          ),
        ),
      );
    }
  }

  void _showEditProfile() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const EditProfileSheet(),
    );
  }

  void _showChangePassword() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const ChangePasswordSheet(),
    );
  }

  // ── Menu développeur ─────────────────────────────────────────────────────
  // Réservé aux développeurs déclarés (`.env`). Garde-fou release : en build
  // release, seuls ces comptes y ont accès ; ailleurs, n'importe quel build
  // debug/profile de ces comptes le débloque.

  void _onHeroTap() {
    // Garde-fou release : le menu est inerte si kReleaseMode ET UID non
    // développeur (devToolsEnabledProvider). On exige de toute façon une
    // identité développeur déclarée (isDeveloperProvider) — en debug comme
    // en release.
    if (!ref.read(devToolsEnabledProvider)) return;
    if (!ref.read(isDeveloperProvider)) return;
    _devTapCount++;
    if (_devTapCount >= 7) {
      _devTapCount = 0;
      _showDevMenu();
    }
  }

  void _showDevMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => Consumer(
        builder: (_, ref, __) {
          return Container(
            decoration: const BoxDecoration(
              color: AppColors.backgroundElevated,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 40),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.borderSubtle,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  '🛠 Mode Développeur',
                  style: GoogleFonts.rajdhani(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  "Tester l'UI selon le rang",
                  style: GoogleFonts.nunitoSans(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    _devRankButton(ref, sheetCtx,
                        rank: UserRank.genin,
                        label: 'Genin',
                        color: AppColors.rankGenin,
                        bg: AppColors.rankGeninBg),
                    const SizedBox(width: 12),
                    _devRankButton(ref, sheetCtx,
                        rank: UserRank.jonin,
                        label: 'Jonin',
                        color: AppColors.rankJonin,
                        bg: AppColors.rankJoninBg),
                    const SizedBox(width: 12),
                    _devRankButton(ref, sheetCtx,
                        rank: UserRank.kage,
                        label: 'Kage',
                        color: AppColors.rankKage,
                        bg: AppColors.rankKageBg),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () {
                      ref.read(devRankOverrideProvider.notifier).set(null);
                      Navigator.of(sheetCtx).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('Mode dev : simulation désactivée '
                                '(rang réel rétabli)')),
                      );
                    },
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppColors.borderSubtle),
                      foregroundColor: AppColors.textSecondary,
                    ),
                    child: Text(
                      'Réinitialiser (rang réel)',
                      style: GoogleFonts.nunitoSans(fontSize: 14),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _devRankButton(
    WidgetRef ref,
    BuildContext sheetCtx, {
    required UserRank rank,
    required String label,
    required Color color,
    required Color bg,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: () {
          ref.read(devRankOverrideProvider.notifier).set(rank);
          Navigator.of(sheetCtx).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text('Mode dev : affichage simulé en ${rank.label}')),
          );
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.6), width: 1.5),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: GoogleFonts.rajdhani(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    // Le score vient de Firestore ; `fanLevel` / `fanLevelName` en découlent.
    final profile = ref.watch(userProfileProvider).copyWith(
          fanScore: ref.watch(fanScoreProvider).valueOrNull ?? 0,
        );
    // Compteur & personnages : MÊME source unique que l'écran Collection.
    final collectCount = ref.watch(collectionCountProvider);
    final collectionItems = ref
            .watch(collectedCharactersProvider)
            .valueOrNull
            ?.map((c) => (c.name, c.cardColor, c.accentColor, true, c.imagePath))
            .toList() ??
        const <(String, Color, Color, bool, String?)>[];
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GestureDetector(
            onTap: _onHeroTap,
            child: ProfileHero(
              username: profile.pseudo,
              bio: profile.bio.isEmpty ? 'Nouveau Genin' : profile.bio,
              avatarPath: profile.avatarUrl,
            ),
          ),
          const SizedBox(height: 20),
          ProfileStatRow(
            collectCount: collectCount,
            fanScore: profile.fanScore,
            rankCount: profile.rankCount,
          ),
          const SizedBox(height: 20),
          ProfileTabBar(
            selectedTab: _selectedTab,
            onTabChanged: (i) => setState(() => _selectedTab = i),
          ),
          ProfileTabContent(
            selectedTab: _selectedTab,
            // Calculés depuis le vrai score (les champs progressPct /
            // currentPts du profil sont des valeurs de démonstration).
            progressPct: profile.levelProgress,
            currentPts: profile.fanScore,
            maxPts: profile.nextLevelScore,
            collectCount: collectCount,
            collectionItems: collectionItems,
            fanLevel: profile.fanLevel,
            fanLevelName:
                AppStrings.of(context).fanLevelNames[profile.fanLevel - 1],
          ),
          if (_showKageBanner && kEnablePaidPlans) ...[
            const SizedBox(height: 20),
            KageBanner(
                onDismiss: () => setState(() => _showKageBanner = false)),
          ],
          const SizedBox(height: 24),
          const SubscriptionCard(),
          const SizedBox(height: 20),
          // Sans achat dans l'app, les cartes de plans restent repliées :
          // les testeurs trouvaient qu'elles prenaient trop de place pour une
          // offre qu'on ne peut pas souscrire ici.
          if (kEnablePaidPlans)
            PlanSection(
              billingCycle: _billingCycle,
              onBillingChanged: (v) => setState(() => _billingCycle = v),
            )
          else
            Theme(
              data: Theme.of(context)
                  .copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: const EdgeInsets.symmetric(horizontal: 16),
                iconColor: OtadexTheme.of(context).textSecondary,
                collapsedIconColor: OtadexTheme.of(context).textSecondary,
                title: Text(
                  AppStrings.of(context).seeRanks,
                  style: GoogleFonts.rajdhani(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: OtadexTheme.of(context).textPrimary,
                  ),
                ),
                children: [
                  PlanSection(
                    billingCycle: _billingCycle,
                    onBillingChanged: (v) =>
                        setState(() => _billingCycle = v),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 28),
          SettingsSection(
            notificationsEnabled: _notificationsEnabled,
            onNotificationsChanged: _onNotificationsChanged,
            currentLanguage: locale,
            onLanguageSelect: (lang) =>
                ref.read(localeProvider.notifier).state = lang,
            isDarkMode: ref.watch(themeModeProvider) == ThemeMode.dark,
            onThemeToggle: () {
              final current = ref.read(themeModeProvider);
              ref.read(themeModeProvider.notifier).state =
                  current == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
            },
            onEditProfile: _showEditProfile,
            onChangePassword: _showChangePassword,
            email: profile.email,
          ),
          const SizedBox(height: 28),
          const ProfileLogoutFooter(),
          const SizedBox(height: 100),
        ],
      ),
    );
  }
}
