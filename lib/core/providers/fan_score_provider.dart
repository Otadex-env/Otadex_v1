import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Identifiant Firebase de l'utilisateur connecté (`null` hors connexion).
final authUidProvider = StreamProvider.autoDispose<String?>(
  (_) => FirebaseAuth.instance.authStateChanges().map((u) => u?.uid),
);

/// Document `users/{uid}` de l'utilisateur connecté, en direct. Une seule
/// écoute partagée par le score fan, les utilisateurs bloqués et
/// l'acceptation des règles de la communauté.
final currentUserDocProvider =
    StreamProvider.autoDispose<Map<String, dynamic>?>((ref) {
  final uid = ref.watch(authUidProvider).valueOrNull;
  if (uid == null) return Stream.value(null);
  return FirebaseFirestore.instance
      .collection('users')
      .doc(uid)
      .snapshots()
      .map((d) => d.data());
});

/// Score fan réel de l'utilisateur connecté (`users/{uid}.score_fan`), en
/// direct : commentaires, votes, likes et quiz l'incrémentent dans Firestore.
final fanScoreProvider = Provider.autoDispose<AsyncValue<int>>((ref) => ref
    .watch(currentUserDocProvider)
    .whenData((d) => (d?['score_fan'] as num?)?.toInt() ?? 0));

/// Utilisateurs bloqués : `uid → pseudo` (champ `users/{uid}.blocked_users`).
/// Leurs commentaires ne sont plus affichés.
final blockedUsersProvider = Provider.autoDispose<Map<String, String>>((ref) {
  final raw = ref.watch(currentUserDocProvider).valueOrNull?['blocked_users'];
  if (raw is! Map) return const {};
  return raw.map((k, v) => MapEntry(k.toString(), v?.toString() ?? ''));
});

/// Vrai une fois les règles de la communauté acceptées
/// (`users/{uid}.community_rules_accepted_at`).
final communityRulesAcceptedProvider = Provider.autoDispose<bool>((ref) =>
    ref.watch(currentUserDocProvider).valueOrNull?[
        'community_rules_accepted_at'] !=
    null);
