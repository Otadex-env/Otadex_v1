import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/app_constants.dart';

/// Date de naissance et centres d'intérêt, gardés dans le profil Firestore
/// (`users/{uid}`, champs `birth_date` et `interests`) et recopiés en local,
/// où la pub (âge) et les recommandations (intérêts) les lisent.
class UserProfileSync {
  UserProfileSync._();

  static const fieldBirthDate = 'birth_date';
  static const fieldInterests = 'interests';

  static DocumentReference<Map<String, dynamic>>? _doc() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return null;
    return FirebaseFirestore.instance.collection('users').doc(uid);
  }

  static String formatDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  static int ageAt(DateTime birth, DateTime now) {
    var age = now.year - birth.year;
    if (now.month < birth.month ||
        (now.month == birth.month && now.day < birth.day)) {
      age--;
    }
    return age;
  }

  /// Écrit dans le profil sans attendre l'accusé du serveur : hors ligne,
  /// Firestore garde l'écriture et l'envoie au retour du réseau.
  static void _write(Map<String, dynamic> data) {
    final doc = _doc();
    if (doc == null) return;
    unawaited(doc
        .set(data, SetOptions(merge: true))
        .catchError((Object e) => debugPrint('UserProfileSync: $e')));
  }

  static void saveBirthDate(DateTime birth) =>
      _write({fieldBirthDate: formatDate(birth)});

  static void saveInterests(List<String> interests) =>
      _write({fieldInterests: interests});

  /// Après une connexion : recopie en local la date de naissance et les
  /// intérêts du profil. Renvoie `false` seulement si le serveur répond que
  /// la date de naissance manque (il faut alors la demander). Hors ligne, on
  /// ne bloque pas : elle sera demandée à la prochaine connexion.
  static Future<bool> restoreFromProfile() async {
    final doc = _doc();
    if (doc == null) return true;
    try {
      final snap = await doc
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 8));
      final data = snap.data();
      final prefs = await SharedPreferences.getInstance();

      final interests =
          (data?[fieldInterests] as List?)?.whereType<String>().toList();
      if (interests != null && interests.isNotEmpty) {
        await prefs.setString(
            AppConstants.keyUserInterests, jsonEncode(interests));
      }

      final birth = DateTime.tryParse(data?[fieldBirthDate] as String? ?? '');
      if (birth == null) return false;
      await prefs.setString(AppConstants.keyBirthDate, formatDate(birth));
      await prefs.setInt(
          AppConstants.keyUserAge, ageAt(birth, DateTime.now()));
      return true;
    } catch (e) {
      debugPrint('UserProfileSync: $e');
      return true;
    }
  }
}
