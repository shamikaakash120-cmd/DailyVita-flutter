import 'package:cloud_firestore/cloud_firestore.dart';

import 'firestore_collection_source.dart';

/// Remote Firestore data source for `users/{uid}/waterLogs`.
class FirestoreWaterLogSource extends FirestoreCollectionSource {
  FirestoreWaterLogSource(FirebaseFirestore firestore)
      : super(firestore, 'waterLogs');
}
