import 'package:clicksone_csr_dashboard/csr/data/csr_models.dart';
import 'package:clicksone_csr_dashboard/csr/data/csr_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'csr_dashboard_test.dart' show openDemo;

CsrOrder _awaiting({String paymentStatus = 'requested'}) => CsrOrder(
  userId: 'demo-ayesha',
  order: ServiceOrder(
    id: 'custom-1',
    offerId: 'custom-1',
    serviceId: 'presentation-design',
    serviceTitle: 'Presentation Design',
    specialistName: 'Lyra',
    packageId: 'custom',
    packageName: 'Custom offer',
    packageDetails: 'Source file',
    price: 15,
    deliveryTime: '2 days',
    requirements: '',
    status: OrderStatus.awaitingPayment,
    paymentStatus: paymentStatus,
    createdAt: DateTime.now(),
  ),
);

void main() {
  testWidgets('A client who wants to pay is in the bell; the CSR marks the '
      'order as paid', (tester) async {
    final repository = await openDemo(tester);
    repository.addOrder(_awaiting());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('csr-bell')));
    await tester.pumpAndSettle();
    expect(find.text('Ayesha Khan wants to pay'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('notice-payment-custom-1')));
    await tester.pumpAndSettle();

    // Awaiting payment: the status menu cannot start the work.
    await tester.tap(find.byKey(const ValueKey('status-custom-1')));
    await tester.pumpAndSettle();
    final choices = find.byType(PopupMenuItem<OrderStatus>);
    expect(choices, findsOneWidget);
    expect(
      tester.widget<PopupMenuItem<OrderStatus>>(choices).value,
      OrderStatus.awaitingPayment,
    );
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('mark-paid-custom-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('mark-paid-confirm')));
    await tester.pumpAndSettle();
    final order = (await repository.orders().first).firstWhere(
      (o) => o.id == 'custom-1',
    );
    expect(order.order.isPaid, isTrue);
    expect(order.order.status, OrderStatus.inProgress);
    expect(find.byKey(const ValueKey('mark-paid-custom-1')), findsNothing);
  });

  test(
    'Live data: marking as paid starts the order and tells the client',
    () async {
      final db = FakeFirebaseFirestore();
      await db.collection('orders').doc('o1').set({
        'userId': 'u1',
        'offerId': 'o1',
        'serviceTitle': 'Logo',
        'price': 50,
        'status': 'awaiting_payment',
        'paymentStatus': 'requested',
        'conversationId': 'c1',
        'createdAt': Timestamp.now(),
      });
      final repository = FirestoreCsrRepository(
        db,
        const CsrMember(uid: 'csr-1', email: 'csr@example.com', name: 'CSR'),
      );
      final order = (await repository.orders().first).single;
      expect(order.order.paymentRequested, isTrue);
      await repository.markPaid(order);
      final saved = await db.collection('orders').doc('o1').get();
      expect(saved['status'], 'in_progress');
      expect(saved['paymentStatus'], 'paid');
      expect(saved['paymentConfirmedBy'], 'csr-1');
      expect(saved['paidAt'], isNotNull);
      final notices = await db
          .collection('users')
          .doc('u1')
          .collection('notifications')
          .get();
      expect(notices.docs.single['title'], 'Payment received');
    },
  );
}
