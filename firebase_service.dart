import 'package:cloud_firestore/cloud_firestore.dart';

class FirebaseService {
  final _db = FirebaseFirestore.instance;

  Future<List<Map<String, dynamic>>> fetchEleves() async {
    final snap = await _db.collection('eleves').orderBy('nom').get();
    return snap.docs.map((d) => {'id': d.id, ...d.data()}).toList();
  }

  Future<void> addAbsence({
    required String eleveId,
    required DateTime date,
  }) async {
    await _db.collection('absences').add({
      'eleve_id': eleveId,
      'date': Timestamp.fromDate(date),
      'notif_envoyee': false,
      'created_at': FieldValue.serverTimestamp(),
    });
  }

  Future<void> seedDemoIfEmpty() async {
    final snap = await _db.collection('eleves').limit(1).get();
    if (snap.docs.isNotEmpty) return;
    final batch = _db.batch();
    final data = [
      {'nom': 'DURAND', 'prenom': 'Charlotte', 'classe': '5A', 'tel_parent': '+33600000001', 'email_parent': 'parent.charlotte@example.com'},
      {'nom': 'MARTIN', 'prenom': 'Emma', 'classe': '4C', 'tel_parent': '+33600000002', 'email_parent': 'parent.emma@example.com'},
      {'nom': 'LEROY', 'prenom': 'Lucas', 'classe': '3B', 'tel_parent': '+33600000003', 'email_parent': 'parent.lucas@example.com'},
    ];
    for (final e in data) {
      final ref = _db.collection('eleves').doc();
      batch.set(ref, e);
    }
    await batch.commit();
  }
}