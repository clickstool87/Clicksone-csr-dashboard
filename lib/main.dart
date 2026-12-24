import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'csr/csr_app.dart';
import 'csr/data/csr_auth.dart';
import 'csr/data/csr_repository.dart';
import 'csr/screens/config_error_app.dart';

/// The CSR dashboard (web):
///
///   flutter run -d chrome --dart-define-from-file=csr_web.json
///   flutter build web --release --base-href /team/ --dart-define-from-file=csr_web.json
///
/// csr_web.json holds the Firebase web app's settings (see README.md).
/// Without them the dashboard shows an error page: it only ever works on the
/// live data.
const _apiKey = String.fromEnvironment('CSR_FIREBASE_API_KEY');
const _appId = String.fromEnvironment('CSR_FIREBASE_APP_ID');
const _senderId = String.fromEnvironment('CSR_FIREBASE_SENDER_ID');
const _projectId = String.fromEnvironment(
  'CSR_FIREBASE_PROJECT_ID',
  defaultValue: 'clicksone',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (_apiKey.isEmpty || _appId.isEmpty) {
    runApp(const ConfigErrorApp());
    return;
  }
  await Firebase.initializeApp(
    options: const FirebaseOptions(
      apiKey: _apiKey,
      appId: _appId,
      messagingSenderId: _senderId,
      projectId: _projectId,
      authDomain: '$_projectId.firebaseapp.com',
      storageBucket: '$_projectId.firebasestorage.app',
    ),
  );
  final db = FirebaseFirestore.instance;
  runApp(
    CsrApp(
      auth: FirebaseCsrAuth(FirebaseAuth.instance, db),
      repositoryFor: (member) =>
          FirestoreCsrRepository(db, member, auth: FirebaseAuth.instance),
    ),
  );
}
