import 'package:clicksone_csr_dashboard/csr/data/csr_auth.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';

class _User extends Fake implements User {
  _User(this.uid, {this.email = csrAccountEmail, this.emailVerified = true});

  @override
  final String uid;
  @override
  final String? email;
  @override
  final bool emailVerified;
  bool offline = false;

  @override
  Future<void> reload() async {
    if (offline) throw FirebaseAuthException(code: 'network-request-failed');
  }

  @override
  Future<String?> getIdToken([bool forceRefresh = false]) async => 'test';
}

class _Credential extends Fake implements UserCredential {
  _Credential(this.user);

  @override
  final User? user;
}

/// Firebase accepts the password "right" and remembers who signed in.
class _Auth extends Fake implements FirebaseAuth {
  _Auth(this.account);

  final _User account;
  @override
  User? currentUser;

  @override
  Stream<User?> authStateChanges() => Stream.value(currentUser);

  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    if (password != 'right') {
      throw FirebaseAuthException(code: 'invalid-credential');
    }
    currentUser = account;
    return _Credential(account);
  }

  @override
  Future<void> signOut() async => currentUser = null;
}

void main() {
  bool allowed(Map<String, dynamic>? team, {bool verified = true}) =>
      canOpenCsrDashboard(emailVerified: verified, team: team);

  test('A verified, active admin opens the dashboard', () {
    expect(allowed({'role': 'admin', 'active': true}), isTrue);
  });

  test('Everyone else is refused', () {
    expect(allowed(null), isFalse, reason: 'not on the team');
    expect(allowed({'role': 'admin', 'active': false}), isFalse);
    expect(allowed({'role': 'admin'}), isFalse, reason: 'active not set');
    expect(allowed({'role': 'admin', 'active': 'true'}), isFalse);
    expect(allowed({'role': 'csr', 'active': true}), isFalse);
    expect(
      allowed({'role': 'admin', 'active': true}, verified: false),
      isFalse,
      reason: 'email not verified',
    );
  });

  test('The staff session has its own Firebase app, not the default one', () {
    expect(csrFirebaseAppName, 'clicksone-csr');
  });

  group('Email and password', () {
    const admin = {'role': 'admin', 'active': true};
    Future<(_Auth, FirebaseCsrAuth)> open(
      _User user, [
      Map<String, dynamic>? team = admin,
    ]) async {
      final db = FakeFirebaseFirestore();
      if (team != null) await db.collection('team').doc(user.uid).set(team);
      final auth = _Auth(user);
      return (auth, FirebaseCsrAuth(auth, db, approvedUid: 'owner'));
    }

    test('The owner signs in, stays signed in, and signs out', () async {
      final (auth, csr) = await open(_User('owner'));
      final member = await csr.signInWithPassword(csrAccountEmail, 'right');
      expect(member.uid, 'owner');
      expect((await csr.current())?.uid, 'owner', reason: 'after a refresh');
      await csr.signOut();
      expect(auth.currentUser, isNull);
      expect(await csr.current(), isNull);
      await csr.signInWithPassword(csrAccountEmail, 'right');
      expect(auth.currentUser?.uid, 'owner');
    });

    test('A wrong password gives a clear message and no session', () async {
      final (auth, csr) = await open(_User('owner'));
      Object? error;
      try {
        await csr.signInWithPassword(csrAccountEmail, 'wrong');
      } on Object catch (e) {
        error = e;
      }
      expect(csrSignInError(error!), 'Email or password is incorrect.');
      expect(auth.currentUser, isNull);
    });

    for (final (name, user, team) in [
      ('another account, even an active admin', _User('other'), admin),
      ('another email', _User('owner', email: 'a@example.org'), admin),
      ('an unverified email', _User('owner', emailVerified: false), admin),
      ('an inactive owner', _User('owner'), {...admin, 'active': false}),
      ('a non-admin', _User('owner'), {...admin, 'role': 'csr'}),
      ('no team record', _User('owner'), null),
    ]) {
      test('The right password is not enough for $name', () async {
        final (auth, csr) = await open(user, team);
        await expectLater(
          csr.signInWithPassword(user.email!, 'right'),
          throwsA(isA<NotTeamMember>()),
        );
        expect(auth.currentUser, isNull, reason: 'signed straight out');
        expect(await csr.current(), isNull);
      });
    }

    test('Losing the connection mid-check leaves no session', () async {
      final (auth, csr) = await open(_User('owner')..offline = true);
      Object? error;
      try {
        await csr.signInWithPassword(csrAccountEmail, 'right');
      } on Object catch (e) {
        error = e;
      }
      expect(csrSignInError(error!), startsWith('No internet connection'));
      expect(auth.currentUser, isNull);
    });
  });
}
