import 'package:cloud_firestore/cloud_firestore.dart';

import 'firestore_collection_source.dart';

/// Remote Firestore data source for `users/{uid}/sleepLogs`.
class FirestoreSleepLogSource extends FirestoreCollectionSource {
  FirestoreSleepLogSource(FirebaseFirestore firestore)
      : super(firestore, 'sleepLogs');
}
