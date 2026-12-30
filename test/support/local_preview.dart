// Local-only UI preview. No Firebase initialization or remote operations.
import 'package:clicksone_csr_dashboard/csr/csr_app.dart';
import 'package:clicksone_csr_dashboard/csr/data/csr_models.dart';
import 'package:flutter/material.dart';
import 'demo_data.dart';
import 'package:clicksone_csr_dashboard/csr/data/gateway_schedule.dart';

class _PreviewAuth extends DemoCsrAuth {
  bool signedIn = true;

  @override
  Future<CsrMember?> current() async => signedIn ? signInWithGoogle() : null;

  @override
  Future<void> signOut() async => signedIn = false;
}

void main() {
  final repository = _PaymentsPreview();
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

class _PaymentsPreview extends DemoCsrRepository {
  _PaymentsPreview() {
    final now = DateTime.now();
    for (final (id, uid, state, hours, service) in [
      ('overdue', 'demo-sara', 'unpaid', 100, 'Brand identity'),
      ('refund', 'demo-bilal', 'refunded', 54, 'Presentation design'),
      ('review', 'demo-ayesha', 'processing', 97, 'Social media'),
      ('failed', 'demo-sara', 'failed', 80, 'Logo design'),
      ('paid', 'demo-bilal', 'paid', 10, 'Website development'),
      ('offer123', 'demo-ayesha', 'unpaid', 30, 'Website development'),
    ]) {
      final accepted = now.subtract(Duration(hours: hours));
      final pkr = uid == 'demo-bilal';
      final paid = state == 'paid' || state == 'refunded';
      final doc = <String, dynamic>{
        'offerId': id,
        'serviceTitle': service,
        'price': pkr ? 75000 : 500,
        'currency': pkr ? 'PKR' : 'USD',
        'paymentFlowVersion': 1,
        'paymentProvider': 'Mock bank',
        'createdAt': accepted,
        ...const GatewaySchedule().dates(accepted),
        'status': paid ? 'in_progress' : 'awaiting_payment',
        'paymentStatus': state,
        if (paid) ...{
          'paidAt': accepted.add(const Duration(hours: 2)),
          'paymentTransactionId': 'TEST-$id',
        },
        if (state == 'refunded') 'refundedAt': now,
        if (id == 'review') 'paymentReviewRequired': true,
      };
      for (var t = 24; t <= hours && !paid && state != 'processing'; t += 48) {
        final at = accepted.add(Duration(hours: t));
        doc['firstReminderAt'] ??= at;
        doc['lastReminderAt'] = at;
        doc['paymentNextActionAt'] = at.add(const Duration(hours: 48));
      }
      addOrder(CsrOrder(userId: uid, order: ServiceOrder.fromMap(id, doc)));
    }
  }
}
