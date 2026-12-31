import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'csr_models.dart';
import 'dashboard_url.dart';

/// Thrown when the email and password are right but the person is not on
/// the Clicksone team.
class NotTeamMember implements Exception {
  const NotTeamMember();

  @override
  String toString() =>
      'Only the Clicksone Gmail can open the dashboard. Sign in with that '
      'account.';
}

/// The one Clicksone account that signs in to the dashboard. Every CSR
/// uses it (the Clicksone admin Gmail).
const csrAccountEmail = 'clickstool87@gmail.com';

/// The dashboard's own Firebase app. Firebase saves a login per app name, so
/// staff and client logins on clicksone.com never touch each other. Changing
/// this name signs the team out once.
const csrFirebaseAppName = 'clicksone-csr';

/// Whether a signed-in account may open the dashboard: a verified email, and
/// a `team/{uid}` document ([team]) with the admin role and `active: true`.
bool canOpenCsrDashboard({
  required bool emailVerified,
  required Map<String, dynamic>? team,
}) => emailVerified && team?['role'] == 'admin' && team?['active'] == true;

/// Signs the team in with the one Clicksone Gmail account and its password
/// (Google and emailed sign-in links still work, but have no button). The browser stays signed in, so the
/// dashboard opens straight away next time. Only the admin account in
/// `team/{uid}` gets in; anyone else is signed straight out again.
abstract class CsrAuth {
  Future<CsrMember?> current();

  /// Signs in with the team account's email and password.
  Future<CsrMember> signInWithPassword(String email, String password);

  /// Signs in with Google (pick the Clicksone Gmail).
  Future<CsrMember> signInWithGoogle();

  /// Emails a sign-in link to the Clicksone Gmail.
  Future<void> sendSignInLink();

  /// If the dashboard was opened from the emailed link: signs in and
  /// returns the member. Null when the address is not such a link.
  Future<CsrMember?> completeSignInLink(Uri link);

  Future<void> signOut();
}

class FirebaseCsrAuth implements CsrAuth {
  FirebaseCsrAuth(this.auth, this.db, {required this.approvedUid});

  final FirebaseAuth auth;
  final FirebaseFirestore db;
  final String approvedUid;

  Future<Never> _deny(User user) async {
    if (auth.currentUser?.uid == user.uid) await auth.signOut();
    throw const NotTeamMember();
  }

  Future<CsrMember> _member(User user) async {
    if (user.uid != approvedUid) return _deny(user);
    const server = GetOptions(source: Source.server);
    try {
      await user.reload();
      final current = auth.currentUser;
      if (current == null ||
          current.uid != approvedUid ||
          current.email?.toLowerCase() != csrAccountEmail ||
          !current.emailVerified) {
        return _deny(user);
      }
      await current.getIdToken(true);
      final team = await db.collection('team').doc(current.uid).get(server);
      if (!canOpenCsrDashboard(
        emailVerified: current.emailVerified,
        team: team.data(),
      )) {
        return _deny(user);
      }
      await db.collection('orders').limit(1).get(server);
      if (auth.currentUser?.uid != approvedUid) return _deny(user);
      return CsrMember(
        uid: current.uid,
        email: current.email!,
        name: 'ClicksOne Team',
        role: 'admin',
      );
    } on FirebaseException catch (error) {
      if (error.code == 'permission-denied') return _deny(user);
      rethrow;
    }
  }

  @override
  Future<CsrMember?> current() async {
    final user = auth.currentUser ?? await auth.authStateChanges().first;
    if (user == null) return null;
    try {
      return await _member(user);
    } on Exception {
      return null;
    }
  }

  @override
  Future<CsrMember> signInWithPassword(String email, String password) async {
    final credential = await auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    try {
      return await _member(credential.user!);
    } on Object {
      // Never keep a session whose access could not be confirmed.
      if (auth.currentUser?.uid == credential.user?.uid) await auth.signOut();
      rethrow;
    }
  }

  @override
  Future<CsrMember> signInWithGoogle() async {
    final provider = GoogleAuthProvider()
      ..setCustomParameters({
        'login_hint': csrAccountEmail,
        'prompt': 'select_account',
      });
    final credential = await auth.signInWithPopup(provider);
    return _member(credential.user!);
  }

  @override
  Future<void> sendSignInLink() {
    final back = dashboardUrl({'signin': '1'});
    return auth.sendSignInLinkToEmail(
      email: csrAccountEmail,
      actionCodeSettings: ActionCodeSettings(
        url: back.toString(),
        handleCodeInApp: true,
      ),
    );
  }

  @override
  Future<CsrMember?> completeSignInLink(Uri link) async {
    final url = link.toString();
    if (!auth.isSignInWithEmailLink(url)) return null;
    final credential = await auth.signInWithEmailLink(
      email: csrAccountEmail,
      emailLink: url,
    );
    return _member(credential.user!);
  }

  @override
  Future<void> signOut() => auth.signOut();
}

/// Friendly text for a sign-in failure.
String csrSignInError(Object error) {
  if (error is NotTeamMember) {
    return error.toString();
  }
  if (error is FirebaseException) {
    return switch (error.code) {
      'invalid-credential' ||
      'invalid-login-credentials' ||
      'wrong-password' ||
      'user-not-found' => 'Email or password is incorrect.',
      'invalid-email' => 'Enter a valid email address.',
      'user-disabled' => 'This account has been disabled.',
      'popup-closed-by-user' ||
      'cancelled-popup-request' => 'Sign-in was closed. Please try again.',
      'popup-blocked' =>
        'The browser blocked the Google window. Allow pop-ups for this '
            'site, or use the email link instead.',
      'too-many-requests' => 'Too many tries. Please wait a minute.',
      'network-request-failed' ||
      'unavailable' => 'No internet connection. Please check it and try again.',
      'invalid-action-code' || 'expired-action-code' =>
        'This sign-in link was already used or has expired. Sign in with '
            'your email and password.',
      _ => 'Could not sign in. Please try again.',
    };
  }
  return 'Could not sign in. Please try again.';
}
