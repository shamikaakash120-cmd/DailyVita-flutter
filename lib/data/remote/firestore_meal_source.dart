import 'package:cloud_firestore/cloud_firestore.dart';

import 'firestore_collection_source.dart';

/// Remote Firestore data source for `users/{uid}/meals`.
class FirestoreMealSource extends FirestoreCollectionSource {
  FirestoreMealSource(FirebaseFirestore firestore)
      : super(firestore, 'meals');
}
