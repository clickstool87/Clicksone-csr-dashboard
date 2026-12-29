// Local-only UI preview. No Firebase initialization or remote operations.
import 'package:clicksone_csr_dashboard/csr/csr_app.dart';
import 'package:clicksone_csr_dashboard/csr/data/csr_models.dart';
import 'package:flutter/material.dart';
import 'demo_data.dart';

class _PreviewAuth extends DemoCsrAuth {
  bool signedIn = true;

  @override
  Future<CsrMember?> current() async => signedIn ? signInWithGoogle() : null;

  @override
  Future<void> signOut() async => signedIn = false;
}

void main() {
  final repository = DemoCsrRepository();
  runApp(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Banner(
        message: 'DEMO',
        location: BannerLocation.bottomEnd,
        child: CsrApp(auth: _PreviewAuth(), repositoryFor: (_) => repository),
      ),
    ),
  );
}
