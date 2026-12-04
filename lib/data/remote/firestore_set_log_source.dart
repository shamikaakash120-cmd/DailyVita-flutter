import 'package:cloud_firestore/cloud_firestore.dart';

import 'firestore_collection_source.dart';

class FirestoreSetLogSource extends FirestoreCollectionSource {
  FirestoreSetLogSource(FirebaseFirestore firestore)
      : super(firestore, 'setLogs');
}
