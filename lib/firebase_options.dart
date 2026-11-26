// Firebase client options for the configured project.
// Client API keys identify a Firebase project; protect data with Auth,
// App Check, IAM, and Firestore rules. Never place service-account keys here.
//
// The trial build uses an isolated Firebase project selected at compile time
// via --dart-define=LOCENTRA_TRIAL_RELEASE=true. This is the only place that
// flag is read; it has no effect on any other app behavior.

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

const _trialBuild = bool.fromEnvironment('LOCENTRA_TRIAL_RELEASE');

class DefaultFirebaseOptions {
  /// Whether this build has a complete Firebase configuration for its target.
  ///
  /// Firebase client keys are safe to ship in a public app when the Firebase
  /// project is protected by Authentication, App Check, and security rules.
  /// Do not put service-account credentials in this file.
  static bool get configured {
    final options = currentPlatform;
    return options.apiKey != 'REPLACE_ME' &&
        options.appId != 'REPLACE_ME' &&
        options.projectId.isNotEmpty;
  }

  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return _trialBuild ? _trialAndroid : android;
      case TargetPlatform.iOS:
        return ios;
      default:
        return android;
    }
  }

  // Web — add values here if you register a web app in Firebase console.
  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'REPLACE_ME',
    appId: 'REPLACE_ME',
    messagingSenderId: '861968082342',
    projectId: 'capstone-project-561a2',
    authDomain: 'capstone-project-561a2.firebaseapp.com',
  );

  // Android — primary production project.
  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyAL-uWj749EvIp-jjVjmATqGqGtivVzidk',
    appId: '1:861968082342:android:943b0ffe95be5bb6fd9b67',
    messagingSenderId: '861968082342',
    projectId: 'capstone-project-561a2',
  );

  // Android — isolated trial project (locentra-spark-trial-20261117).
  // Only used when LOCENTRA_TRIAL_RELEASE=true is passed at build time.
  static const FirebaseOptions _trialAndroid = FirebaseOptions(
    apiKey: 'AIzaSyAa7RrkdATLxwqbnU327CORZXkBOiZqBgg',
    appId: '1:295175740638:android:5c69d12e29c215ca51f64f',
    messagingSenderId: '295175740638',
    projectId: 'locentra-spark-trial-20261117',
  );

  // iOS — add values here if you register an iOS app in Firebase console.
  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'REPLACE_ME',
    appId: 'REPLACE_ME',
    messagingSenderId: '861968082342',
    projectId: 'capstone-project-561a2',
    iosBundleId: 'com.example.test1',
  );
}
