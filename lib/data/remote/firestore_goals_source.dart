import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/firestore_mapper_utils.dart';

/// Remote Firestore data source for the user's goals document at
/// `users/{uid}/settings/goals`.
class FirestoreGoalsSource {
  FirestoreGoalsSource(this._firestore);

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _doc(String userId) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('settings')
        .doc('goals');
  }

  /// Upserts [data] using last-write-wins comparison on `updatedAt`.
  Future<void> upsert(Map<String, dynamic> data) async {
    final userId = FirestoreMapperUtils.parseString(data['userId']);
    if (userId.isEmpty) {
      throw ArgumentError('userId is required for FirestoreGoalsSource.upsert.');
    }

    final docRef = _doc(userId);
    final snapshot = await docRef.get();
    final localUpdatedAt =
        FirestoreMapperUtils.parseTimestamp(data['updatedAt']).toUtc();

    if (snapshot.exists) {
      final remoteUpdatedAt = snapshot.data()?['updatedAt'];
      if (remoteUpdatedAt is Timestamp &&
          remoteUpdatedAt.toDate().toUtc().isAfter(localUpdatedAt)) {
        return;
      }
    }

    await docRef.set(data, SetOptions(merge: true));
  }

  Future<void> softDelete(String userId, {DateTime? deletedAt}) async {
    await _doc(userId).set(
      {
        'userId': userId,
        'isDeleted': true,
        'updatedAt': FirestoreMapperUtils.toTimestamp(
          deletedAt ?? DateTime.now(),
        ),
      },
      SetOptions(merge: true),
    );
  }

  Future<List<Map<String, dynamic>>> fetchChangedSince(
    String userId,
    DateTime since,
  ) async {
    final snapshot = await _doc(userId).get();
    if (!snapshot.exists) return const [];
    final data = snapshot.data();
    if (data == null) return const [];

    final updatedAt = FirestoreMapperUtils.parseTimestamp(data['updatedAt']);
    if (!updatedAt.isAfter(since)) return const [];
    return [data];
  }
}
