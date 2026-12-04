import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/ads/otadex_banner_ad.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/subscription/rank_providers.dart';
import '../../../core/providers/anilist_providers.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/user_profile_provider.dart';
import '../../../core/theme/otadex_theme.dart';
import '../../../core/widgets/auth_gate_modal.dart';
import 'widgets/portal_intro.dart';
import 'widgets/anime_trends_section.dart';
import 'widgets/bottom_nav_bar.dart';
import 'widgets/category_chips.dart';
import 'widgets/character_grid_section.dart';
import 'widgets/hero_featured_slider.dart';
import 'widgets/home_app_bar.dart';
import 'widgets/search_bar_widget.dart';
import 'widgets/trending_section.dart';
import 'widgets/upsell_banner.dart';
import '../../collection/presentation/collection_screen.dart';
import '../../newsletter/presentation/newsletter_invite.dart';
import '../../profile/presentation/profile_screen.dart';
import '../../search/presentation/search_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int _navIndex = 0;
  late Stream<int> _unreadCountStream;

  @override
  void initState() {
    super.initState();
    _syncAuthState();
    _initUnreadStream();
    _inviteToNewsletter();
  }

  /// Invitation facultative, une fois la connexion connue (jamais en invité).
  void _inviteToNewsletter() {
    ref.listenManual(isLoggedInProvider, (_, isLoggedIn) {
      if (!isLoggedIn) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) maybeShowNewsletterInvite(context, ref);
      });
    }, fireImmediately: true);
  }

  void _initUnreadStream() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      _unreadCountStream = Stream.value(0);
      return;
    }
    _unreadCountStream = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('notifications')
        .where('read', isEqualTo: false)
        .snapshots()
        .map((snap) => snap.docs.length);
  }

  Future<void> _syncAuthState() async {
    final prefs = await SharedPreferences.getInstance();
    final isLoggedIn = prefs.getBool(AppConstants.keyIsLoggedIn) ?? false;
    if (mounted) {
      ref.read(isLoggedInProvider.notifier).state = isLoggedIn;
      if (isLoggedIn) {
        ref.read(userProfileProvider.notifier).updateIdentity(
              id: prefs.getString(AppConstants.keyUserId),
              pseudo: prefs.getString(AppConstants.keyUserPseudo),
              email: prefs.getString(AppConstants.keyUserEmail),
              rank: prefs.getString(AppConstants.keyUserRank),
            );
        ref.read(storedRankProvider.notifier).state =
            UserRankX.fromString(prefs.getString(AppConstants.keyUserRank));
      }
    }
  }

  Future<void> _onNavTap(int index) async {
    if (index == 2 || index == 3) {
      final prefs = await SharedPreferences.getInstance();
      final isLoggedIn = prefs.getBool(AppConstants.keyIsLoggedIn) ?? false;
      if (!isLoggedIn) {
        if (mounted) showAuthGateModal(context);
        return;
      }
    }
    if (mounted) setState(() => _navIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final theme = OtadexTheme.of(context);
    final rank = OtadexTheme.rankOf(context);
    final isLoggedIn = ref.watch(isLoggedInProvider);
    final profile = ref.watch(userProfileProvider);
    // Bannière sur Accueil, Recherche et Collection (pas sur Profil).
    final showsAds = ref.watch(effectiveRankProvider).showsAds;
    final bannerTab = _navIndex != 3;

    return PortalIntro(
        child: Scaffold(
      backgroundColor: Colors.transparent,
      extendBody: true,
      body: Container(
        decoration: BoxDecoration(gradient: theme.backgroundGradient),
        child: SafeArea(
          // Avec une bannière, le contenu s'arrête au-dessus : une annonce ne
          // doit jamais recouvrir des éléments cliquables.
          bottom: showsAds && bannerTab,
          child: IndexedStack(
            index: _navIndex,
            children: [
              // Tab 0 — Accueil
              CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: StreamBuilder<int>(
                      stream: _unreadCountStream,
                      initialData: 0,
                      builder: (_, snap) => HomeAppBar(
                        rank: rank,
                        isLoggedIn: isLoggedIn,
                        pseudo: profile.pseudo,
                        unreadCount: isLoggedIn ? (snap.data ?? 0) : 0,
                        onLoginTap: () => showAuthGateModal(context),
                        onNotificationTap: () {
                          if (isLoggedIn) {
                            context.push('/notifications');
                          } else {
                            showAuthGateModal(context);
                          }
                        },
                        onProfileTap: () => setState(() => _navIndex = 3),
                      ),
                    ),
                  ),
                  SliverPersistentHeader(
                    delegate: SearchBarSliverDelegate(
                      onTap: () {
                        ref.read(searchFocusRequestProvider.notifier).state++;
                        _onNavTap(1);
                      },
                    ),
                    pinned: true,
                  ),
                  const SliverToBoxAdapter(child: HeroFeaturedSlider()),
                  const SliverToBoxAdapter(child: TrendingSection()),
                  const SliverToBoxAdapter(child: AnimeTrendsSection()),
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: CategoryChips(),
                    ),
                  ),
                  if (rank == UserRank.genin)
                    const SliverToBoxAdapter(child: UpsellBanner()),
                  const SliverToBoxAdapter(child: CharacterGridSection()),
                  const SliverToBoxAdapter(child: SizedBox(height: 100)),
                ],
              ),
              // Tab 1 — Recherche
              const RechercheScreen(),
              // Tab 2 — Collection
              const CollectionScreen(),
              // Tab 3 — Profil
              const ProfileScreen(),
            ],
          ),
        ),
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showsAds)
            // Masquée sur Profil sans être détruite : pas de rechargement à
            // chaque changement d'onglet.
            Visibility(
              visible: bannerTab,
              maintainState: true,
              // La marge basse éloigne l'annonce des boutons de navigation
              // (clics accidentels, interdits par AdMob).
              child: const OtadexBannerAd(
                padding: EdgeInsets.symmetric(vertical: 6),
              ),
            ),
          OtadexBottomNavBar(
            currentIndex: _navIndex,
            onTap: _onNavTap,
          ),
        ],
      ),
    ));
  }
}
