import 'package:clicksone_csr_dashboard/csr/csr_app.dart';
import 'package:clicksone_csr_dashboard/csr/data/csr_models.dart';
import 'package:clicksone_csr_dashboard/csr/data/notice_dismissals.dart';
import 'package:clicksone_csr_dashboard/csr/screens/reply_quote.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/demo_data.dart';

class _Remembered extends DemoCsrAuth {
  _Remembered(String uid)
    : member = CsrMember(uid: uid, email: 'test@example.test', name: 'CSR');

  final CsrMember member;
  bool signedIn = true;

  @override
  Future<CsrMember?> current() async => signedIn ? member : null;

  @override
  Future<CsrMember> signInWithGoogle() async {
    signedIn = true;
    return member;
  }

  @override
  Future<void> signOut() async => signedIn = false;
}

const bell = ValueKey('csr-bell');
const clear = ValueKey('csr-clear-notices');
const confirm = ValueKey('csr-clear-notices-confirm');
const chat = ValueKey('client-demo-ayesha');

CsrOrder _payment(String id, DateTime at) => CsrOrder(
  userId: 'demo-ayesha',
  order: ServiceOrder(
    id: id,
    offerId: id,
    conversationId: 'co1',
    serviceId: 'presentation-design',
    serviceTitle: 'Presentation Design',
    specialistName: 'Lyra',
    packageId: 'custom',
    packageName: 'Custom offer',
    packageDetails: '',
    price: 15,
    deliveryTime: '2 days',
    requirements: '',
    status: OrderStatus.awaitingPayment,
    paymentStatus: 'requested',
    paymentRequestedAt: at,
    createdAt: at.subtract(const Duration(days: 3)),
  ),
);

void main() {
  test(
    'Opening one event survives reload and allows a new event with the same ID',
    () {
      NoticeDismissals store(String account) =>
          NoticeDismissals(projectId: 'test-read', accountId: account)
            ..restoreOpened();
      final at = DateTime.utc(2026);
      store('one').open('chat-1', at);
      expect(store('one').wasOpened('chat-1', at), isTrue);
      expect(
        store('one').wasOpened('chat-1', at.add(const Duration(seconds: 1))),
        isFalse,
      );
      expect(store('two').wasOpened('chat-1', at), isFalse);
    },
  );

  testWidgets(
    'Opening an alert removes only that item and decrements the badge',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = DemoCsrRepository();
      final auth = _Remembered('read-one');
      await tester.pumpWidget(CsrApp(auth: auth, repositoryFor: (_) => repo));
      await tester.pumpAndSettle();
      int count() => int.parse(
        (tester
                    .widget<Badge>(
                      find.descendant(
                        of: find.byKey(bell),
                        matching: find.byType(Badge),
                      ),
                    )
                    .label!
                as Text)
            .data!,
      );
      Future<void> tap(String key) async {
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
      }

      final before = count();
      await tap('csr-bell');
      expect(count(), before);
      await tap('notice-chat-co2');
      expect(count(), before - 1);
      expect(
        (await repo.conversations().first)
            .firstWhere((c) => c.id == 'co2')
            .needsReply,
        isTrue,
      );
      await tap('csr-bell');
      expect(find.byKey(const ValueKey('notice-chat-co2')), findsNothing);
      expect(
        find.byKey(const ValueKey('notice-offer-demo-offer-0')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'Dismissal cutoff is scoped by project and account and never moves backwards',
    () {
      final base = DateTime(2026, 12, 1);
      final scope = NoticeDismissals(
        projectId: 'project-a',
        accountId: 'staff-a',
      );
      expect(scope.read(), isNull);
      scope.clearThrough(base);
      final restored = NoticeDismissals(
        projectId: 'project-a',
        accountId: 'staff-a',
      );
      expect(restored.read()!.isAtSameMomentAs(base), isTrue);
      expect(
        restored
            .clearThrough(base.subtract(const Duration(days: 1)))
            .isAtSameMomentAs(base),
        isTrue,
      );
      expect(
        NoticeDismissals(projectId: 'project-b', accountId: 'staff-a').read(),
        isNull,
      );
      expect(
        NoticeDismissals(projectId: 'project-a', accountId: 'staff-b').read(),
        isNull,
      );
    },
  );

  for (final width in [1400.0, 390.0]) {
    testWidgets('Clear All dismisses only the bell in a $width px viewport', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = DemoCsrRepository();
      final auth = _Remembered('notification-owner-$width');
      final older = DateTime.now().subtract(const Duration(hours: 1));
      for (var i = 0; i < 24; i++) {
        repo.addOrder(
          _payment('payment-$i', older.subtract(Duration(minutes: i))),
        );
      }
      Future<void> launch(_Remembered current) async {
        await tester.pumpWidget(
          CsrApp(auth: current, repositoryFor: (_) => repo),
        );
        await tester.pumpAndSettle();
      }

      Future<void> tap(Finder target) async {
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      Future<void> openBell() async {
        if (find.text('Notifications').evaluate().isEmpty)
          await tap(find.byKey(bell));
      }

      bool badgeVisible() => tester
          .widget<Badge>(
            find.descendant(of: find.byKey(bell), matching: find.byType(Badge)),
          )
          .isLabelVisible;

      await launch(auth);
      final ordersBefore = (await repo.orders().first)
          .map((item) => item.id)
          .toSet();
      final chatsBefore = {
        for (final c in await repo.conversations().first) c.id: c.unreadForTeam,
      };
      final messagesBefore = (await repo.messages('co1').first)
          .map((m) => m.id)
          .toList();
      expect(badgeVisible(), isTrue);
      await openBell();
      expect(tester.getRect(find.byKey(clear)).right, lessThanOrEqualTo(width));
      await tap(find.byKey(clear));
      expect(find.text('Clear all notifications?'), findsOneWidget);
      await tap(find.text('Cancel'));
      expect(badgeVisible(), isTrue);

      await openBell();
      await tap(find.byKey(clear));
      await tap(find.byKey(confirm));
      expect(find.text('Notifications cleared.'), findsOneWidget);
      expect(badgeVisible(), isFalse);
      await openBell();
      expect(find.text("You're all caught up!"), findsOneWidget);
      expect(find.byKey(clear), findsNothing);
      expect(
        (await repo.orders().first).map((item) => item.id).toSet(),
        ordersBefore,
      );
      expect({
        for (final c in await repo.conversations().first) c.id: c.unreadForTeam,
      }, chatsBefore);
      expect(
        (await repo.messages('co1').first).map((m) => m.id),
        messagesBefore,
      );
      expect(
        (await repo.orders().first)
            .where((order) => order.id.startsWith('payment-'))
            .every((order) => order.order.paymentRequested),
        isTrue,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await launch(auth);
      expect(badgeVisible(), isFalse);
      await tap(find.byKey(const ValueKey('csr-sign-out')));
      final signout = find.widgetWithText(FilledButton, 'Sign out');
      if (signout.evaluate().isNotEmpty) await tap(signout);
      await tester.enterText(
        find.byKey(const ValueKey('csr-email')),
        'team@example.org',
      );
      await tester.enterText(find.byKey(const ValueKey('csr-password')), 'pw');
      await tap(find.byKey(const ValueKey('csr-sign-in')));
      expect(badgeVisible(), isFalse);

      // The new event uses the same order ID as a cleared event.
      repo.addOrder(_payment('payment-0', DateTime.now()));
      await tester.pumpAndSettle();
      expect(badgeVisible(), isTrue);
      await openBell();
      expect(
        find.byKey(const ValueKey('notice-payment-payment-0')),
        findsOneWidget,
      );
      await tap(find.byKey(clear));
      repo.addOrder(_payment('new-during-confirmation', DateTime.now()));
      await tester.pumpAndSettle();
      await tap(find.byKey(confirm));
      await openBell();
      expect(
        find.byKey(const ValueKey('notice-payment-new-during-confirmation')),
        findsOneWidget,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await launch(_Remembered('different-notification-owner-$width'));
      await openBell();
      expect(find.byKey(clear), findsOneWidget);
      expect(badgeVisible(), isTrue);
      expect(tester.takeException(), isNull);
    });
  }

  group('Reply presentation', () {
    final at = DateTime(2026, 12, 1);
    CsrMessage row(
      String id,
      String text, {
      bool team = false,
      bool deleted = false,
      String? replyTo,
      MessageAttachment? attachment,
    }) => CsrMessage(
      id: id,
      text: text,
      fromTeam: team,
      at: at,
      deleted: deleted,
      replyTo: replyTo,
      attachment: attachment,
    );

    test(
      'Structured and historical replies separate bodies and resolve the original sender',
      () {
        final messages = [
          row('client', 'Hello from the client'),
          row('team', '↪ “Hello from the client”\nhi', team: true),
          row('short', 'A short client reply 😊', replyTo: 'team'),
          row(
            'nested',
            '↪ “↪ “Hello from the client” hi”\nAnother reply\nSecond line',
            team: true,
          ),
          row('gone', 'Message deleted', team: true, deleted: true),
          row('deleted-reply', 'Reply to deleted text', replyTo: 'gone'),
          row('missing-reply', 'Reply to a missing photo', replyTo: 'missing'),
          row('plain', '↪ “Looks similar”\nOrdinary client text'),
          row(
            'file',
            'Sent a file: brief.pdf',
            attachment: const MessageAttachment(
              id: 'file',
              name: 'brief.pdf',
              mime: 'application/pdf',
              size: 10,
              parts: 1,
              isImage: false,
            ),
          ),
          row('file-reply', 'Received the file', replyTo: 'file', team: true),
        ];
        final byId = {for (final m in messages) m.id: m};
        (String, CsrReplyQuote?) show(int index) => CsrReplyQuote.display(
          messages[index],
          messages,
          index,
          byId,
          'Ayesha Khan',
        );
        expect(show(1).$1, 'hi');
        expect(show(1).$2?.label, 'Ayesha Khan');
        expect(show(1).$2?.originalId, 'client');
        expect(show(2).$2?.label, 'ClicksOne Team');
        expect(show(2).$2?.text, 'hi');
        expect(show(3).$1, 'Another reply\nSecond line');
        expect(show(3).$2?.text, 'hi');
        expect(show(5).$2?.text, 'This message was deleted');
        expect(show(6).$2?.text, 'Original message unavailable');
        expect(show(6).$2?.originalId, isNull);
        expect(show(7).$2, isNull);
        expect(show(9).$2?.label, 'Ayesha Khan');
      },
    );

    for (final width in [320.0, 1440.0]) {
      testWidgets(
        'Reply preview, cancellation and short bubble fit at $width px',
        (tester) async {
          tester.view.physicalSize = Size(width, 920);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final repo = DemoCsrRepository();
          await tester.pumpWidget(
            CsrApp(
              auth: _Remembered('reply-owner-$width'),
              repositoryFor: (_) => repo,
            ),
          );
          await tester.pumpAndSettle();
          Future<void> tap(Finder f) async {
            await tester.tap(f);
            await tester.pumpAndSettle();
          }

          await tap(find.byKey(chat));
          final options = find.byKey(const ValueKey('options-co1-3'));
          await tester.ensureVisible(options);
          await tap(options);
          await tap(find.text('Reply'));
          final preview = find.byKey(const ValueKey('csr-quote-inset'));
          expect(
            find.descendant(of: preview, matching: find.text('Ayesha Khan')),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: preview,
              matching: find.textContaining('tagline'),
            ),
            findsOneWidget,
          );
          final previous = (await repo.messages('co1').first).length;
          await tap(find.text('Cancel'));
          expect((await repo.messages('co1').first).length, previous);
          await tap(options);
          await tap(find.text('Reply'));
          await tester.enterText(find.byType(TextFormField), 'hi');
          await tester.pump();
          await tap(find.widgetWithText(FilledButton, 'Send'));
          final reply = find.byKey(const ValueKey('csr-reply-bubble'));
          expect(reply, findsOneWidget);
          expect(tester.getRect(reply).left, greaterThanOrEqualTo(0));
          expect(tester.getRect(reply).right, lessThanOrEqualTo(width));
          expect(tester.getSize(reply).width, greaterThan(155));
          expect(
            find.descendant(of: reply, matching: find.text('hi')),
            findsOneWidget,
          );
          expect(
            find.descendant(of: reply, matching: find.textContaining('↪ “')),
            findsNothing,
          );
          expect(
            (await repo.messages('co1').first).last.text,
            startsWith('↪ “'),
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  });
}
