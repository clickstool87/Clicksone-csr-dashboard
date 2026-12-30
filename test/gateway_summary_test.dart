import 'package:clicksone_csr_dashboard/csr/data/payment_policy.dart';
import 'package:clicksone_csr_dashboard/csr/screens/gateway_summary.dart';
import 'package:clicksone_csr_dashboard/features/orders/models/service_order.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

ServiceOrder fixture(
  String state, {
  bool review = false,
  String currency = 'PKR',
}) => ServiceOrder.fromMap('offer123', {
  'offerId': 'offer123',
  'paymentFlowVersion': 1,
  'price': 500,
  'currency': currency,
  'status': state == 'paid' ? 'in_progress' : 'awaiting_payment',
  'paymentStatus': state,
  'paymentReviewRequired': review,
  'paymentNextActionAt': DateTime(2020),
  if (state == 'paid') 'paymentTransactionId': 'TEST-123',
});
void main() {
  test('Gateway payments bypass legacy manual controls and expiry', () {
    for (final status in [
      'unpaid',
      'processing',
      'failed',
      'unknown',
      'refunded',
    ]) {
      final o = fixture(status);
      expect(o.paymentLocked, isTrue);
      expect(canRemind(o), isFalse);
    }
    expect(fixture('paid').paymentLocked, isFalse);
    expect(fixture('paid', review: true).paymentLocked, isTrue);
    expect(fixture('paid').copyWith().formattedPrice, 'PKR 500');
    expect(fixture('paid', currency: 'USD').formattedPrice, r'$500');
  });
  testWidgets('Switching orders clears prior payment details', (t) async {
    Future<void> show(ServiceOrder o) =>
        t.pumpWidget(MaterialApp(home: Scaffold(body: GatewaySummary(o))));
    await show(fixture('paid'));
    expect(find.text('Reference: TEST-123'), findsOneWidget);
    await show(fixture('processing', review: true));
    expect(find.textContaining('Reference:'), findsNothing);
    expect(find.textContaining('Review required'), findsOneWidget);
    expect(find.textContaining('Deadline reached'), findsNothing);
    await show(fixture('unpaid', currency: 'USD'));
    expect(find.textContaining('USD 500'), findsOneWidget);
    expect(find.textContaining('Next reminder:'), findsOneWidget);
    await show(fixture('unknown'));
    expect(find.textContaining('Unconfirmed'), findsOneWidget);
  });
}
