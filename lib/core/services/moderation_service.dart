import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Motifs proposés lors d'un signalement (valeur stockée → libellé affiché).
const Map<String, String> kReportReasons = {
  'haine': 'Propos haineux ou harcèlement',
  'sexuel': 'Contenu sexuel',
  'spam': 'Spam ou publicité',
  'spoiler': 'Spoiler non signalé',
  'autre': 'Autre',
};

/// Signalement, blocage et suppression des commentaires (règle Google Play
/// sur le contenu créé par les utilisateurs).
///
/// Les signalements vont dans `reports/{signaleur}_{commentaire}` : un seul
/// par personne et par commentaire. Ils ne sont lisibles que depuis la
/// console Firebase, où TilStack les examine.
class ModerationService {
  final FirebaseFirestore _db;
  ModerationService([FirebaseFirestore? db])
      : _db = db ?? FirebaseFirestore.instance;

  String? get _uid => FirebaseAuth.instance.currentUser?.uid;

  Future<bool> reportComment({
    required Map<String, dynamic> comment,
    required String reason,
  }) async {
    final uid = _uid;
    final commentId = comment['id'] as String?;
    if (uid == null || commentId == null) return false;
    try {
      await _db.collection('reports').doc('${uid}_$commentId').set({
        'reporter_id': uid,
        'comment_id': commentId,
        'reported_user_id': comment['user_id'],
        'character_id': comment['character_id'],
        // Copie du texte : il reste lisible même si l'auteur le modifie.
        'texte': comment['texte'],
        'reason': reason,
        'created_at': FieldValue.serverTimestamp(),
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> blockUser(String userId, String pseudo) async {
    final uid = _uid;
    if (uid == null || userId == uid) return false;
    try {
      await _db.collection('users').doc(uid).set({
        'blocked_users': {userId: pseudo},
      }, SetOptions(merge: true));
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> unblockUser(String userId) async {
    final uid = _uid;
    if (uid == null) return false;
    try {
      await _db.collection('users').doc(uid).update({
        'blocked_users.$userId': FieldValue.delete(),
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> deleteOwnComment(String commentId) async {
    if (_uid == null) return false;
    try {
      await _db.collection('comments').doc(commentId).delete();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> acceptCommunityRules() async {
    final uid = _uid;
    if (uid == null) return false;
    try {
      await _db.collection('users').doc(uid).set({
        'community_rules_accepted_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      return true;
    } catch (_) {
      return false;
    }
  }
}

final moderationServiceProvider =
    Provider<ModerationService>((_) => ModerationService());
