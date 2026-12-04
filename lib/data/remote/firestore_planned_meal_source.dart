import 'package:cloud_firestore/cloud_firestore.dart';

import 'firestore_collection_source.dart';

/// Remote Firestore data source for `users/{uid}/plannedMeals`.
class FirestorePlannedMealSource extends FirestoreCollectionSource {
  FirestorePlannedMealSource(FirebaseFirestore firestore)
      : super(firestore, 'plannedMeals');
}
