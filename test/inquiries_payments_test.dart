import 'package:clicksone_csr_dashboard/csr/data/csr_models.dart';
import 'package:clicksone_csr_dashboard/csr/data/website_inquiries.dart';
import 'package:clicksone_csr_dashboard/csr/screens/inquiries_button.dart';
import 'package:clicksone_csr_dashboard/csr/screens/payments_view.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Preview shows three samples and never writes to Firestore', (
    t,
  ) async {
    final repo = WebsiteInquiries(FakeFirebaseFirestore());
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: InquiriesButton(
            items: const [],
            repository: repo,
            demoNames: const ['Alex', 'Sam', 'Mary'],
          ),
        ),
      ),
    );
    Future<void> tap(Finder f) async {
      await t.ensureVisible(f);
      await t.pumpAndSettle();
      await t.tap(f);
      await t.pumpAndSettle();
    }

    await tap(find.byTooltip('Enquiries'));
    expect(find.text('New (2)'), findsOneWidget);
    expect(find.text('Mary · Demo'), findsOneWidget);
    await tap(find.text('Alex · Demo'));
    await tap(find.text('Mark contacted'));
    expect(find.text('New (1)'), findsOneWidget);
    await tap(find.text('Contacted'));
    expect(find.text('Alex · Demo'), findsOneWidget);
    expect(find.text('Sam · Demo'), findsNothing);
    expect((await repo.collection.get()).docs, isEmpty);
  });

  testWidgets('Empty, loading and denied enquiry states', (t) async {
    final repo = WebsiteInquiries(FakeFirebaseFirestore());
    Future<void> show(List<WebsiteInquiry>? items, {bool failed = false}) =>
        t.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: InquiriesButton(
                items: items,
                repository: repo,
                failed: failed,
              ),
            ),
          ),
        );
    await show(const []);
    await t.tap(find.byTooltip('Enquiries'));
    await t.pumpAndSettle();
    expect(find.text('No website enquiries yet'), findsOneWidget);
    await show(null);
    await t.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await show(null, failed: true);
    await t.pump();
    expect(
      find.text('Website enquiries unavailable. Check team access.'),
      findsOneWidget,
    );
  });

  for (final width in [320.0, 1200.0]) {
    testWidgets('Standalone inquiry inbox at $width', (t) async {
      t.view.physicalSize = Size(width, 780);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final db = WebsiteInquiries(FakeFirebaseFirestore());
      await db.collection.doc('a').set({
        'name': 'Visitor',
        'email': 'hello@example.org',
        'service': 'Design',
        'message': 'Question',
        'teamSeen': false,
        'phone': '+44 20 7946 0000',
        'createdAt': DateTime(2026, 3, 5, 9, 7),
      });
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topRight,
              child: StreamBuilder(
                stream: db.watch(),
                builder: (_, snap) =>
                    InquiriesButton(items: snap.data, repository: db),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      Future<void> tap(Finder f) async {
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await tap(
        width < 820 ? find.byTooltip('Enquiries') : find.text('Enquiries'),
      );
      expect(find.text('Website Enquiries'), findsOneWidget);
      await tap(find.text('New (1)'));
      expect(find.text('5 Mar 2026, 9:07 AM · Unread'), findsOneWidget);
      await tap(find.text('Visitor'));
      expect(find.text('Reply by email'), findsOneWidget);
      expect(find.text('5 Mar 2026, 9:07 AM · Read'), findsOneWidget);
      expect(find.text('hello@example.org · +44 20 7946 0000'), findsOneWidget);
      expect((await db.collection.doc('a').get()).data()!['teamSeen'], true);
      await tap(find.text('Mark contacted'));
      expect(find.text('New (0)'), findsOneWidget);
      await tap(find.text('Contacted'));
      expect(find.text('✓ Contacted'), findsOneWidget);
      await tap(find.byTooltip('Close enquiries'));
      expect(find.text('Website Enquiries'), findsNothing);
      expect(t.takeException(), isNull);
    });
    testWidgets('Payment filters and details at $width', (t) async {
      t.view.physicalSize = Size(width, 960);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      String? opened;
      bool closed = false;
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PaymentsView(
              orders: [
                for (final id in ['paid', 'unpaid'])
                  CsrOrder(
                    userId: id,
                    order: ServiceOrder.fromMap(id, {
                      'offerId': id,
                      'price': 900,
                      'currency': 'PKR',
                      'paymentStatus': id,
                      'serviceTitle': 'Design',
                      'paymentFlowVersion': 1,
                      'paymentTransactionId': 'ref-$id',
                    }),
                  ),
              ],
              client: (id) => CsrClient(uid: id, name: 'Client $id'),
              onOpen: (c) => opened = c.id,
              onClose: () => closed = true,
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      Future<void> tap(Finder f) async {
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await tap(find.byKey(const ValueKey('filter-Paid')));
      expect(find.text('Client unpaid'), findsNothing);
      await tap(find.text('Payment details'));
      expect(find.text('Reference: ref-paid'), findsOneWidget);
      await tap(find.text('Open client'));
      expect(opened, 'paid');
      await tap(find.text('Reset filters'));
      await t.enterText(find.byType(TextField), 'ref-unpaid');
      await t.pumpAndSettle();
      expect(find.text('Client unpaid'), findsOneWidget);
      await tap(find.byTooltip('Clear search'));
      await tap(find.text('Inbox'));
      expect(closed, true);
      expect(t.takeException(), isNull);
    });
  }
}
