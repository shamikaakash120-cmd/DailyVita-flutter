import 'package:cloud_firestore/cloud_firestore.dart';

import 'firestore_collection_source.dart';

class FirestoreWeeklyPlanSource extends FirestoreCollectionSource {
  FirestoreWeeklyPlanSource(FirebaseFirestore firestore)
      : super(firestore, 'weeklyPlans');
}
