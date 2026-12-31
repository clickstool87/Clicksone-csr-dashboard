import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:clicksone_csr_dashboard/csr/csr_app.dart';
import 'package:clicksone_csr_dashboard/csr/data/csr_auth.dart';
import 'support/demo_data.dart';
import 'package:clicksone_csr_dashboard/csr/data/csr_models.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:clicksone_csr_dashboard/csr/data/csr_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Refused implements CsrAuth {
  @override
  Future<CsrMember?> current() async => null;

  @override
  Future<CsrMember> signInWithPassword(String email, String password) =>
      signInWithGoogle();

  @override
  Future<CsrMember> signInWithGoogle() async => throw const NotTeamMember();

  @override
  Future<void> sendSignInLink() async {}

  @override
  Future<CsrMember?> completeSignInLink(Uri link) async => null;

  @override
  Future<void> signOut() async {}
}

/// Signed in before on this browser.
class _Remembered extends _Refused {
  @override
  Future<CsrMember?> current() async => const CsrMember(
    uid: 'admin-1',
    email: 'clicks@example.com',
    name: 'ClicksOne Team',
    role: 'admin',
  );
}

/// Answers when the test says so.
class _Slow extends _Refused {
  int calls = 0;
  (String, String)? sent;
  Completer<CsrMember> answer = Completer();

  @override
  Future<CsrMember> signInWithPassword(String email, String password) {
    calls++;
    sent = (email, password);
    return answer.future;
  }
}

Future<void> submitLogin(WidgetTester tester) async {
  await tester.enterText(
    find.byKey(const ValueKey('csr-email')),
    'team@example.org',
  );
  await tester.enterText(find.byKey(const ValueKey('csr-password')), 'pw');
  await tester.tap(find.byKey(const ValueKey('csr-sign-in')));
  await tester.pumpAndSettle();
}

Future<DemoCsrRepository> openDemo(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1400, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repository = DemoCsrRepository();
  await tester.pumpWidget(
    CsrApp(auth: DemoCsrAuth(), repositoryFor: (_) => repository),
  );
  await tester.pumpAndSettle();
  await submitLogin(tester);
  return repository;
}

void main() {
  testWidgets('One page: clients on the left, a prompt to pick one', (
    tester,
  ) async {
    await openDemo(tester);
    expect(find.text('Clients'), findsOneWidget);
    expect(find.byKey(const ValueKey('client-demo-ayesha')), findsOneWidget);
    expect(find.text('Choose a client to open their chat.'), findsOneWidget);
    // No separate pages any more.
    expect(find.byType(NavigationRail), findsNothing);
    expect(find.text('Overview'), findsNothing);
  });

  testWidgets('Any other account cannot get in', (tester) async {
    await tester.pumpWidget(
      CsrApp(auth: _Refused(), repositoryFor: (_) => DemoCsrRepository()),
    );
    await tester.pumpAndSettle();
    await submitLogin(tester);
    expect(find.textContaining('Only the Clicksone Gmail'), findsOneWidget);
    expect(find.text('Clients'), findsNothing);
  });

  testWidgets('The login checks both fields and shows or hides the password', (
    tester,
  ) async {
    final auth = _Slow();
    await tester.pumpWidget(
      CsrApp(auth: auth, repositoryFor: (_) => DemoCsrRepository()),
    );
    await tester.pumpAndSettle();
    final button = find.byKey(const ValueKey('csr-sign-in'));
    final email = find.byKey(const ValueKey('csr-email'));
    final password = find.byKey(const ValueKey('csr-password'));
    bool hidden() => tester.widget<TextField>(password).obscureText;

    // Only the email and password: none of the old buttons or texts.
    for (final old in ['Google', 'link', 'Every client', 'Authorized']) {
      expect(find.textContaining(old), findsNothing);
    }
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('Email is required'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);

    await tester.enterText(email, 'not-an-email');
    await tester.enterText(password, 'secret');
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(find.text('Password is required'), findsNothing);
    expect(auth.calls, 0);

    expect(hidden(), isTrue);
    await tester.tap(find.text('Show'));
    await tester.pump();
    expect(hidden(), isFalse);
    await tester.tap(find.text('Hide'));
    await tester.pump();
    expect(hidden(), isTrue);
  });

  testWidgets('Enter signs in once; a failure can be tried again', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final auth = _Slow();
    await tester.pumpWidget(
      CsrApp(auth: auth, repositoryFor: (_) => DemoCsrRepository()),
    );
    await tester.pumpAndSettle();
    final button = find.byKey(const ValueKey('csr-sign-in'));
    await tester.enterText(
      find.byKey(const ValueKey('csr-email')),
      ' team@example.org ',
    );
    await tester.enterText(find.byKey(const ValueKey('csr-password')), ' pw ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(button, warnIfMissed: false);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(auth.calls, 1);
    // The email is trimmed; a password may start or end with a space.
    expect(auth.sent, ('team@example.org', ' pw '));

    auth.answer.completeError(FirebaseAuthException(code: 'wrong-password'));
    await tester.pumpAndSettle();
    expect(find.text('Email or password is incorrect.'), findsOneWidget);

    // Ready to type the password again.
    final field = find.byKey(const ValueKey('csr-password'));
    expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);

    auth.answer = Completer();
    await tester.tap(button);
    await tester.pump();
    expect(find.text('Email or password is incorrect.'), findsNothing);
    auth.answer.complete(await DemoCsrAuth().signInWithGoogle());
    await tester.pumpAndSettle();
    expect(find.text('Clients'), findsOneWidget);
  });

  for (final width in [320.0, 375.0, 390.0, 768.0, 1024.0, 1440.0, 1920.0]) {
    testWidgets('The login card is centred and fits at $width px', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, width < 768 ? 640 : 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        CsrApp(auth: _Refused(), repositoryFor: (_) => DemoCsrRepository()),
      );
      await tester.pumpAndSettle();
      final card = tester.getRect(find.byKey(const ValueKey('csr-login-card')));
      expect(card.center.dx, closeTo(width / 2, 0.5));
      expect(card.left, greaterThanOrEqualTo(16));
      final logo = tester.getSize(find.byType(Image));
      expect(logo.width, 170);
      final scroll = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byType(SingleChildScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(scroll.position.maxScrollExtent, 0);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Signed in before: the dashboard opens straight away', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      CsrApp(auth: _Remembered(), repositoryFor: (_) => DemoCsrRepository()),
    );
    await tester.pumpAndSettle();
    expect(find.text('Clients'), findsOneWidget);
    expect(find.text('Team'), findsNothing);
  });

  testWidgets('A CSR replies to a client chat', (tester) async {
    await openDemo(tester);
    await tester.tap(find.byKey(const ValueKey('client-demo-ayesha')));
    await tester.pumpAndSettle();
    expect(find.text('Can we try a darker purple?'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('reply-field')),
      'Sure, sending a darker version today.',
    );
    await tester.tap(find.byKey(const ValueKey('reply-send')));
    await tester.pumpAndSettle();
    expect(find.text('Sure, sending a darker version today.'), findsWidgets);
  });

  testWidgets('The client\'s details: orders, about and active services', (
    tester,
  ) async {
    await openDemo(tester);
    await tester.tap(find.byKey(const ValueKey('client-demo-ayesha')));
    await tester.pumpAndSettle();
    final details = find.byKey(const ValueKey('client-details'));
    expect(details, findsOneWidget);
    for (final text in [
      'Orders with us',
      'About',
      'On Clicksone since',
      'Lahore, Pakistan',
      'Active services',
    ]) {
      expect(
        find.descendant(of: details, matching: find.text(text)),
        findsOneWidget,
        reason: text,
      );
    }

    // The order's status can be changed from the details.
    await tester.tap(find.byKey(const ValueKey('status-DEMOO2')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('In Progress').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('is now In Progress'), findsOneWidget);
  });

  test(
    'Live replies and status changes reach the client in Firestore',
    () async {
      final db = FakeFirebaseFirestore();
      await db.collection('orders').doc('o1').set({
        'userId': 'client-1',
        'serviceTitle': 'UI/UX Design',
        'packageName': 'Basic',
        'price': 120,
        'status': 'pending',
        'conversationId': 'c1',
        'createdAt': Timestamp.now(),
      });
      await db.collection('conversations').doc('c1').set({
        'userId': 'client-1',
        'title': 'UI/UX Design',
        'orderId': 'o1',
        'lastMessage': 'Hi',
        'lastMessageAt': Timestamp.now(),
        'unreadForTeam': 1,
        'unreadForUser': 0,
      });
      final repository = FirestoreCsrRepository(
        db,
        const CsrMember(uid: 'csr-1', email: 'csr@example.com', name: 'CSR'),
      );

      final order = (await repository.orders().first).single;
      await repository.setStatus(order, OrderStatus.inProgress);
      final chat = (await repository.conversations().first).single;
      await repository.reply(chat, 'We have started.');

      expect(
        (await db.collection('orders').doc('o1').get())['status'],
        'in_progress',
      );
      final message =
          (await db
                  .collection('conversations')
                  .doc('c1')
                  .collection('messages')
                  .get())
              .docs
              .single;
      expect(message['senderRole'], 'team');
      expect(message['text'], 'We have started.');
      final conversation = await db.collection('conversations').doc('c1').get();
      expect(conversation['unreadForUser'], 1);
      expect(conversation['unreadForTeam'], 0);
      final notices = await db
          .collection('users')
          .doc('client-1')
          .collection('notifications')
          .get();
      expect(notices.docs.map((doc) => doc['title']).toSet(), {
        'Order in progress',
        'New reply from ClicksOne Team',
      });
    },
  );

  testWidgets('On a phone: clients, then the chat, then the details', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      CsrApp(auth: DemoCsrAuth(), repositoryFor: (_) => DemoCsrRepository()),
    );
    await tester.pumpAndSettle();
    await submitLogin(tester);
    await tester.tap(find.byKey(const ValueKey('client-demo-sara')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('reply-field')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('show-details')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('client-details')), findsOneWidget);
  });

  test('Adding a team member: app users at once, others by invite', () async {
    final db = FakeFirebaseFirestore();
    await db.collection('users').doc('u-1').set({
      'name': 'Ali',
      'email': 'ali@example.com',
    });
    final repository = FirestoreCsrRepository(
      db,
      const CsrMember(
        uid: 'admin-1',
        email: 'boss@example.com',
        name: 'Boss',
        role: 'admin',
      ),
    );

    await repository.addTeamMember(
      email: 'Ali@Example.com',
      name: '',
      role: 'csr',
    );
    await repository.addTeamMember(
      email: 'new@example.com',
      name: 'New Person',
      role: 'admin',
    );

    final ali = await db.collection('team').doc('u-1').get();
    expect(ali['role'], 'csr');
    expect(ali['active'], true);
    final invite = await db
        .collection('teamInvites')
        .doc('new@example.com')
        .get();
    expect(invite['role'], 'admin');
    expect(invite['invitedBy'], 'boss@example.com');

    final team = await repository.team().firstWhere((list) => list.length == 2);
    final entry = team.firstWhere((item) => item.email == 'ali@example.com');
    await repository.setTeamActive(entry, false);
    expect((await db.collection('team').doc('u-1').get())['active'], false);
  });
}
