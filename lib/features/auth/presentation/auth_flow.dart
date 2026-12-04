import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/otadex_providers.dart';
import '../../../core/router/app_router.dart';
import '../../../core/services/user_profile_sync.dart';

/// Quitte le parcours de connexion : retour à l'écran d'où l'on vient (la
/// fiche où l'on voulait aimer, commenter…), sinon l'Accueil.
void leaveAuthFlow(BuildContext context) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go(AppRouter.home);
  }
}

/// Après une connexion réussie : si le profil n'a pas encore de date de
/// naissance (nouveau compte, ou compte créé avant cette étape), on passe par
/// l'âge puis les centres d'intérêt ; sinon on revient d'où l'on vient.
Future<void> continueAfterAuth(BuildContext context) async {
  final hasBirthDate = await UserProfileSync.restoreFromProfile();
  if (!context.mounted) return;
  // Les intérêts recopiés du profil changent les recommandations.
  ProviderScope.containerOf(context, listen: false)
      .invalidate(recommendedCharactersProvider);
  if (hasBirthDate) {
    leaveAuthFlow(context);
  } else {
    startProfileSetup(context);
  }
}

/// Nouveau compte : l'écran d'âge remplace l'écran d'inscription, pour que
/// la fin du parcours ramène à l'écran d'origine.
void startProfileSetup(BuildContext context) =>
    context.pushReplacement(AppRouter.ageVerification);
