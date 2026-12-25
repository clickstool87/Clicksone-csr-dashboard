import 'package:clicksone_csr_dashboard/csr/csr_app.dart';
import 'package:clicksone_csr_dashboard/csr/data/csr_models.dart';
import 'package:clicksone_csr_dashboard/csr/data/csr_repository.dart';
import 'package:clicksone_csr_dashboard/csr/data/payment_policy.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'csr_dashboard_test.dart' show openDemo;
import 'support/demo_data.dart';

/// A custom offer's order for tests; `orders` document fields.
Map<String, Object?> _doc(Map<String, Object?> over) => {
  'userId': 'u1',
  'offerId': 'o1',
  'serviceTitle': 'Logo',
  'price': 50,
  'revisions': 2,
  'status': 'in_progress',
  'paymentStatus': 'paid',
  'conversationId': 'c1',
  'createdAt': Timestamp.now(),
  ...over,
};

CsrOrder _order(Map<String, Object?> over) => CsrOrder(
  userId: 'demo-ayesha',
  order: ServiceOrder.fromMap('custom-1', _doc(over)),
);

void main() {
  group('Order fields', () {
    ServiceOrder read(Map<String, Object?> over) =>
        ServiceOrder.fromMap('o1', _doc(over));

    test('an order from before revisions reads as unused and seen', () {
      final order = read({});
      expect(order.revisionsUsed, 0);
      expect(order.revisionsLeft, 2);
      expect(order.teamSeen, isTrue);
      expect(order.revisionRequested, isFalse);
      expect(order.lastReminderAt, isNull);
    });

    test('revisions left never go below zero; package orders have none', () {
      expect(read({'revisionsUsed': 5}).revisionsLeft, 0);
      expect(read({'revisions': -3}).revisionsAllowed, 0);
      expect(read({'revisions': null}).revisionsLeft, 0);
      expect(read({'revisionsUsed': -4}).revisionsUsed, 0);
      final package = read({'offerId': null, 'status': 'delivered'});
      expect(package.revisionsAllowed, 0);
      expect(package.canReview, isFalse);
    });

    test('a revision is open until the order is delivered again', () {
      final asked = DateTime(2026, 1, 2);
      final open = {'revisionRequestedAt': asked, 'revisionsUsed': 1};
      expect(
        read({...open, 'deliveredAt': DateTime(2026)}).revisionRequested,
        isTrue,
      );
      expect(
        read({
          ...open,
          'status': 'delivered',
          'deliveredAt': DateTime(2026, 1, 3),
        }).revisionRequested,
        isFalse,
      );
    });
  });

  group('Payment expiry', () {
    final old = {
      'status': 'awaiting_payment',
      'paymentStatus': 'unpaid',
      'createdAt': DateTime(2020),
    };

    test('is off unless the build turns it on', () {
      expect(const PaymentExpiry().enabled, isFalse);
      expect(const PaymentExpiry().isExpired(_order(old).order), isFalse);
    });

    test('never covers paid, moving or payment-requested orders', () {
      const policy = PaymentExpiry(days: 3);
      expect(policy.isExpired(_order(old).order), isTrue);
      expect(
        policy.isExpired(_order({...old, 'createdAt': DateTime.now()}).order),
        isFalse,
      );
      expect(
        policy.isExpired(_order({...old, 'paymentStatus': 'requested'}).order),
        isFalse,
      );
      expect(
        policy.isExpired(_order({...old, 'paymentStatus': 'paid'}).order),
        isFalse,
      );
      for (final status in ['in_progress', 'delivered', 'completed']) {
        expect(
          policy.isExpired(_order({...old, 'status': status}).order),
          isFalse,
        );
      }
    });
  });

  group('Live data', () {
    late FakeFirebaseFirestore db;
    late FirestoreCsrRepository repository;
    setUp(() {
      db = FakeFirebaseFirestore();
      repository = FirestoreCsrRepository(
        db,
        const CsrMember(uid: 'csr-1', email: 'csr@example.com', name: 'CSR'),
      );
    });

    Future<CsrOrder> save(Map<String, Object?> over) async {
      await db.collection('orders').doc('o1').set(_doc(over));
      return (await repository.orders().first).single;
    }

    Future<Map<String, dynamic>> saved() async =>
        (await db.collection('orders').doc('o1').get()).data()!;
    Future<List<Map<String, dynamic>>> notices() async => [
      for (final doc
          in (await db
                  .collection('users')
                  .doc('u1')
                  .collection('notifications')
                  .get())
              .docs)
        doc.data(),
    ];

    test('delivering stamps the time and asks the client to review', () async {
      await repository.setStatus(await save({}), OrderStatus.delivered);
      expect((await saved())['status'], 'delivered');
      expect((await saved())['deliveredAt'], isNotNull);
      final notice = (await notices()).single;
      expect(notice['title'], 'Order delivered');
      expect(notice['body'], contains('2 left'));
    });

    test('delivering from a stale screen does nothing twice', () async {
      final order = await save({});
      await repository.setStatus(order, OrderStatus.delivered);
      await expectLater(
        repository.setStatus(order, OrderStatus.delivered),
        throwsA(isA<OrderChangedException>()),
      );
      expect(await notices(), hasLength(1));
    });

    test('a late Mark as paid does not restart a cancelled order', () async {
      final order = await save({
        'status': 'awaiting_payment',
        'paymentStatus': 'requested',
      });
      await db.collection('orders').doc('o1').update({'status': 'cancelled'});
      await expectLater(
        repository.markPaid(order),
        throwsA(isA<OrderChangedException>()),
      );
      expect((await saved())['status'], 'cancelled');
      expect((await saved())['paymentStatus'], 'requested');
      expect(await notices(), isEmpty);
    });

    test('Mark as paid twice tells the client once', () async {
      final order = await save({
        'status': 'awaiting_payment',
        'paymentStatus': 'requested',
      });
      await repository.markPaid(order);
      await expectLater(
        repository.markPaid(order),
        throwsA(isA<OrderChangedException>()),
      );
      expect(await notices(), hasLength(1));
    });

    test(
      'a completed offer order is not reopened, a package one can be',
      () async {
        await expectLater(
          repository.setStatus(
            await save({'status': 'completed'}),
            OrderStatus.inProgress,
          ),
          throwsA(isA<OrderChangedException>()),
        );
        await repository.setStatus(
          await save({'status': 'completed', 'offerId': null}),
          OrderStatus.inProgress,
        );
        expect((await saved())['status'], 'in_progress');
      },
    );

    test('a package order keeps its old wording', () async {
      await repository.setStatus(
        await save({'offerId': null, 'paymentStatus': null}),
        OrderStatus.delivered,
      );
      expect((await notices()).single['body'], endsWith('is now Delivered.'));
    });

    test('a reminder goes out once a day, only while unpaid', () async {
      final order = await save({
        'status': 'awaiting_payment',
        'paymentStatus': 'unpaid',
      });
      await repository.remindPayment(order);
      expect((await saved())['lastReminderAt'], isNotNull);
      await expectLater(
        repository.remindPayment(order),
        throwsA(isA<ReminderTooSoonException>()),
      );
      expect((await notices()).single['title'], 'Payment reminder');
      await db.collection('orders').doc('o1').update({
        'lastReminderAt': DateTime.now().subtract(const Duration(hours: 25)),
      });
      await repository.remindPayment(order);
      expect(await notices(), hasLength(2));
      await repository.markPaid(order);
      await expectLater(
        repository.remindPayment(order),
        throwsA(isA<OrderChangedException>()),
      );
    });

    test('an expired order is only cancelled when the policy is on', () async {
      final order = await save({
        'status': 'awaiting_payment',
        'paymentStatus': 'unpaid',
        'createdAt': DateTime(2020),
      });
      await expectLater(
        repository.cancelExpired(order),
        throwsA(isA<OrderChangedException>()),
      );
      final strict = FirestoreCsrRepository(
        db,
        repository.member,
        paymentExpiry: const PaymentExpiry(days: 3),
      );
      // The client asks to pay just before: the order stays.
      await db.collection('orders').doc('o1').update({
        'paymentStatus': 'requested',
      });
      await expectLater(
        strict.cancelExpired(order),
        throwsA(isA<OrderChangedException>()),
      );
      await db.collection('orders').doc('o1').update({
        'paymentStatus': 'unpaid',
      });
      await strict.cancelExpired(order);
      expect((await saved())['status'], 'cancelled');
    });

    test('revision requests are read newest first', () async {
      for (final n in [1, 2]) {
        await db
            .collection('orders')
            .doc('o1')
            .collection('revisions')
            .doc('$n')
            .set({'number': n, 'description': 'Change $n', 'userId': 'u1'});
      }
      final list = await repository.revisions('o1').first;
      expect([for (final r in list) r.description], ['Change 2', 'Change 1']);
    });
  });

  testWidgets('Deliver, a revision request, deliver again, accepted', (
    tester,
  ) async {
    final repository = await openDemo(tester);
    repository.addOrder(_order({'offerId': 'custom-1'}));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('client-demo-ayesha')));
    await tester.pumpAndSettle();
    expect(find.text('Paid. 0 of 2 revisions used.'), findsOneWidget);

    Future<void> deliver(String label) async {
      expect(find.text(label), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('deliver-custom-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('deliver-confirm')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('deliver-custom-1')), findsNothing);
    }

    await deliver('Deliver');
    repository.clientRequestsRevision('custom-1', 'Make the logo darker');
    await tester.pumpAndSettle();
    expect(find.text('Revision 1 of 2 requested'), findsOneWidget);
    expect(find.text('Make the logo darker'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('revision-history-custom-1')));
    await tester.pumpAndSettle();
    expect(find.text('Make the logo darker'), findsNWidgets(2));
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('csr-bell')));
    await tester.pumpAndSettle();
    expect(find.text('Ayesha Khan asked for a revision'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    await deliver('Deliver again');
    repository.clientAcceptsDelivery('custom-1');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('csr-bell')));
    await tester.pumpAndSettle();
    expect(find.text('Ayesha Khan asked for a revision'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('notice-completed-custom-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('csr-bell')));
    await tester.pumpAndSettle();
    expect(find.text('Ayesha Khan accepted the delivery'), findsNothing);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    // Final: the menu offers nothing but the current status.
    await tester.tap(find.byKey(const ValueKey('status-custom-1')));
    await tester.pumpAndSettle();
    expect(find.byType(PopupMenuItem<OrderStatus>), findsOneWidget);
  });

  testWidgets('Reminder: sent once, then the button rests', (tester) async {
    final repository = await openDemo(tester);
    repository.addOrder(
      _order({
        'offerId': 'custom-1',
        'status': 'awaiting_payment',
        'paymentStatus': 'unpaid',
        'createdAt': DateTime(2020),
      }),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('client-demo-ayesha')));
    await tester.pumpAndSettle();
    // Expiry is off: no cancel-expired button, however old the order is.
    expect(find.byKey(const ValueKey('cancel-expired-custom-1')), findsNothing);
    final button = find.byKey(const ValueKey('remind-custom-1'));
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('Last reminder: Just now'), findsOneWidget);
    expect(tester.widget<TextButton>(button).onPressed, isNull);
  });

  testWidgets('Expiry on: the CSR can cancel an expired order', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = DemoCsrRepository(
      paymentExpiry: const PaymentExpiry(days: 3),
    );
    await tester.pumpWidget(
      CsrApp(auth: DemoCsrAuth(), repositoryFor: (_) => repository),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('csr-sign-in')));
    await tester.pumpAndSettle();
    repository.addOrder(
      _order({
        'offerId': 'custom-1',
        'status': 'awaiting_payment',
        'paymentStatus': 'unpaid',
        'createdAt': DateTime(2020),
      }),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('client-demo-ayesha')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('cancel-expired-custom-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('cancel-expired-confirm')));
    await tester.pumpAndSettle();
    final order = (await repository.orders().first).first;
    expect(order.order.status, OrderStatus.cancelled);
  });
}
