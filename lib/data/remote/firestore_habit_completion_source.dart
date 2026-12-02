import 'package:cloud_firestore/cloud_firestore.dart';

import 'firestore_collection_source.dart';

/// Remote Firestore data source for `users/{uid}/habitCompletions`.
class FirestoreHabitCompletionSource extends FirestoreCollectionSource {
  FirestoreHabitCompletionSource(FirebaseFirestore firestore)
      : super(firestore, 'habitCompletions');
}
