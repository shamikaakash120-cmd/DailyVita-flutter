import 'package:cloud_firestore/cloud_firestore.dart';

import 'firestore_collection_source.dart';

/// Remote Firestore data source for `users/{uid}/customFoods`.
class FirestoreCustomFoodSource extends FirestoreCollectionSource {
  FirestoreCustomFoodSource(FirebaseFirestore firestore)
      : super(firestore, 'customFoods');
}
