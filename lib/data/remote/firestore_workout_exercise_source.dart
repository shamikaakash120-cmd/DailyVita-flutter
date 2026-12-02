import 'package:cloud_firestore/cloud_firestore.dart';

import 'firestore_collection_source.dart';

/// Remote Firestore data source for `users/{uid}/workoutExercises`.
class FirestoreWorkoutExerciseSource extends FirestoreCollectionSource {
  FirestoreWorkoutExerciseSource(FirebaseFirestore firestore)
      : super(firestore, 'workoutExercises');
}
