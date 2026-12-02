import 'package:cloud_firestore/cloud_firestore.dart';

import 'firestore_collection_source.dart';

/// Remote Firestore data source for `users/{uid}/workouts`.
class FirestoreWorkoutSource extends FirestoreCollectionSource {
  FirestoreWorkoutSource(FirebaseFirestore firestore)
      : super(firestore, 'workouts');
}
