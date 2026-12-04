import 'package:cloud_firestore/cloud_firestore.dart';

import 'firestore_collection_source.dart';

class FirestoreBodyMetricSource extends FirestoreCollectionSource {
  FirestoreBodyMetricSource(FirebaseFirestore firestore)
      : super(firestore, 'bodyMetrics');
}
