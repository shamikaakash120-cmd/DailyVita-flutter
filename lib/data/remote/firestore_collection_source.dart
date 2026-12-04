import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/firestore_mapper_utils.dart';

/// Shared Firestore collection data source implementing last-write-wins upsert,
/// soft delete, and incremental delta fetches under `users/{uid}/{collection}`.
abstract class FirestoreCollectionSource {
  FirestoreCollectionSource(this._firestore, this.collectionName);

  final FirebaseFirestore _firestore;
  final String collectionName;

  static const Duration _remoteTimeout = Duration(seconds: 15);

  CollectionReference<Map<String, dynamic>> collectionForUser(String userId) {
    return _firestore.collection('users').doc(userId).collection(collectionName);
  }

  /// Upserts [data] using last-write-wins comparison on `updatedAt`.
  Future<void> upsert(Map<String, dynamic> data) async {
    final userId = FirestoreMapperUtils.parseString(data['userId']);
    final id = FirestoreMapperUtils.parseString(data['id']);
    if (userId.isEmpty || id.isEmpty) {
      throw ArgumentError('Both userId and id are required for Firestore upsert.');
    }

    final docRef = collectionForUser(userId).doc(id);
    final snapshot = await docRef.get().timeout(_remoteTimeout);
    final localUpdatedAt =
        FirestoreMapperUtils.parseTimestamp(data['updatedAt']).toUtc();

    if (snapshot.exists) {
      final remoteUpdatedAt = snapshot.data()?['updatedAt'];
      if (remoteUpdatedAt is Timestamp &&
          remoteUpdatedAt.toDate().toUtc().isAfter(localUpdatedAt)) {
        // Remote record is newer; skip overwriting so pull sync wins.
        return;
      }
    }

    await docRef.set(data, SetOptions(merge: true)).timeout(_remoteTimeout);
  }

  /// Marks the remote document [id] as soft-deleted with a fresh `updatedAt`.
  Future<void> softDelete(
    String userId,
    String id, {
    DateTime? deletedAt,
  }) async {
    final timestamp =
        FirestoreMapperUtils.toTimestamp(deletedAt ?? DateTime.now());
    await collectionForUser(userId)
        .doc(id)
        .set(
          {
            'id': id,
            'userId': userId,
            'isDeleted': true,
            'updatedAt': timestamp,
          },
          SetOptions(merge: true),
        )
        .timeout(_remoteTimeout);
  }

  /// Fetches all documents modified strictly after [since], ordered by `updatedAt`.
  Future<List<Map<String, dynamic>>> fetchChangedSince(
    String userId,
    DateTime since,
  ) async {
    final snapshot = await collectionForUser(userId)
        .where('updatedAt', isGreaterThan: FirestoreMapperUtils.toTimestamp(since))
        .orderBy('updatedAt')
        .get()
        .timeout(_remoteTimeout);

    return snapshot.docs.map((doc) => doc.data()).toList();
  }
}
