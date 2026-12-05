import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;

/// Default [FirebaseOptions] for DailyVita.
///
/// Replace these values by running `flutterfire configure` once your Firebase
/// project is linked.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are configured for Android in this project.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyBUz7V7LNUnLeQiVNE2N80xer2nnv9j-LQ',
    appId: '1:1060841505088:android:18064fc256fc0b95e47aa5',
    messagingSenderId: '1060841505088',
    projectId: 'dailyvita-9e5a7',
    storageBucket: 'dailyvita-9e5a7.firebasestorage.app',
  );
}
