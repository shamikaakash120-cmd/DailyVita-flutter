import 'package:cloud_firestore/cloud_firestore.dart';

import 'firestore_collection_source.dart';

/// Remote Firestore data source for `users/{uid}/moodEntries`.
class FirestoreMoodEntrySource extends FirestoreCollectionSource {
  FirestoreMoodEntrySource(FirebaseFirestore firestore)
      : super(firestore, 'moodEntries');
}
