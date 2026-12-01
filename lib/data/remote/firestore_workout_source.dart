import 'package:cloud_firestore/cloud_firestore.dart';

import '../local/app_database.dart';
import '../models/workout_model.dart';

/// Remote Firestore data source for user workouts.
class FirestoreWorkoutSource {
  FirestoreWorkoutSource(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> _collection(String userId) {
    return _firestore.collection('users').doc(userId).collection('workouts');
  }

  /// Pushes a local workout to Firestore using last-write-wins on `updatedAt`.
  Future<void> pushWorkout(Workout local) async {
    final docRef = _collection(local.userId).doc(local.id);
    final snapshot = await docRef.get();

    if (snapshot.exists) {
      final remoteData = snapshot.data();
      final remoteUpdatedAt = remoteData?['updatedAt'];
      if (remoteUpdatedAt is Timestamp &&
          remoteUpdatedAt.toDate().isAfter(local.updatedAt.toUtc())) {
        // Remote record is newer; skip overwriting it here so pull wins.
        return;
      }
    }

    await docRef.set(WorkoutModel.toFirestore(local), SetOptions(merge: true));
  }

  Future<List<WorkoutsCompanion>> fetchAll(String userId) async {
    final snapshot = await _collection(userId).get();
    return snapshot.docs
        .map((doc) => WorkoutModel.fromFirestore(doc.data()))
        .toList();
  }
}
