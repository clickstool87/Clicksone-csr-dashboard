import 'package:clicksone_csr_dashboard/csr/data/csr_models.dart';
import 'package:clicksone_csr_dashboard/csr/data/csr_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'csr_dashboard_test.dart' show openDemo;

Future<void> openAyesha(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('client-demo-ayesha')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('A CSR creates an offer: pick a service, fill it in, send', (
    tester,
  ) async {
    final repository = await openDemo(tester);
    await openAyesha(tester);

    await tester.tap(find.byKey(const ValueKey('create-offer')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('select-service')), findsOneWidget);
    expect(find.text('Presentation Design'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('service-presentation-design')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('offer-form')), findsOneWidget);
    expect(find.text('Custom offer for Ayesha Khan'), findsOneWidget);

    // Nothing filled in: it says what is missing.
    await tester.tap(find.byKey(const ValueKey('offer-send')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('offer-error')), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('offer-description')),
      'A 10-slide investor deck with animations.',
    );
    await tester.enterText(find.byKey(const ValueKey('offer-price')), '150');
    await tester.tap(find.byKey(const ValueKey('offer-include-Source file')));
    await tester.tap(find.byKey(const ValueKey('offer-expires')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('offer-send')));
    await tester.pumpAndSettle();

    final offers = await repository.offers().first;
    final sent = offers.firstWhere((o) => o.serviceId == 'presentation-design');
    expect(sent.price, 150);
    expect(sent.includes, ['Source file']);
    expect(sent.expiresAt, isNotNull);
    expect(sent.status, OfferStatus.pending);
    // The offer shows in the chat, with Withdraw while it is open.
    expect(find.byKey(ValueKey('offer-${sent.id}')), findsOneWidget);
    expect(find.text('\$150'), findsOneWidget);
    expect(find.byKey(ValueKey('withdraw-${sent.id}')), findsOneWidget);

    await tester.tap(find.byKey(ValueKey('withdraw-${sent.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('withdraw-confirm')));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('withdraw-${sent.id}')), findsNothing);
    expect(find.text('Withdrawn'), findsOneWidget);
  });

  testWidgets('The bell shows unread chats and answered offers', (
    tester,
  ) async {
    final repository = await openDemo(tester);
    await tester.tap(find.byKey(const ValueKey('csr-bell')));
    await tester.pumpAndSettle();
    expect(find.text('Ayesha Khan accepted your offer'), findsOneWidget);
    expect(find.textContaining('sent 2 messages'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('notice-offer-demo-offer-0')));
    await tester.pumpAndSettle();
    // Opens Ayesha's chat, where the accepted offer is.
    expect(find.byKey(const ValueKey('offer-demo-offer-0')), findsOneWidget);
    expect(find.text('Accepted'), findsWidgets);
    final offer = (await repository.offers().first).single;
    expect(offer.teamSeen, isTrue);

    // A newly declined offer rings the bell again.
    repository.answerOfferAsClient('demo-offer-0', accept: false);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('csr-bell')));
    await tester.pumpAndSettle();
    expect(find.text('Ayesha Khan declined your offer'), findsOneWidget);
  });

  testWidgets('Emoji and quick replies go into the reply box', (tester) async {
    final repository = await openDemo(tester);
    await openAyesha(tester);

    await tester.tap(find.byKey(const ValueKey('reply-emoji')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('emoji-👍')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('reply-field')))
          .controller!
          .text,
      '👍',
    );

    // Suggestions until the team saves its own.
    await tester.tap(find.byKey(const ValueKey('reply-quick')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(defaultQuickReplies.first));
    await tester.pumpAndSettle();
    final field = find.byKey(const ValueKey('reply-field'));
    expect(
      tester.widget<TextField>(field).controller!.text,
      defaultQuickReplies.first,
    );

    await tester.enterText(field, 'Your files are ready for review.');
    await tester.tap(find.byKey(const ValueKey('reply-quick')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('quick-save')));
    await tester.pumpAndSettle();
    final saved = await repository.quickReplies().first;
    expect(saved.map((r) => r.text), ['Your files are ready for review.']);
  });

  test(
    'A live offer is saved, linked in the chat and the client is told',
    () async {
      final db = FakeFirebaseFirestore();
      await db.collection('conversations').doc('c1').set({
        'userId': 'u1',
        'title': 'Pitch deck',
        'lastMessage': 'Hi',
        'lastMessageAt': Timestamp.now(),
        'unreadForTeam': 0,
        'unreadForUser': 0,
      });
      final repository = FirestoreCsrRepository(
        db,
        const CsrMember(uid: 'csr-1', email: 'csr@example.com', name: 'CSR'),
      );
      final chat = (await repository.conversations().first).single;
      await repository.sendOffer(
        chat,
        const OfferDraft(
          serviceId: 'presentation-design',
          serviceTitle: 'Presentation Design',
          description: 'Investor deck',
          price: 15,
          deliveryDays: 2,
          includes: ['Source file'],
          expiresInDays: 3,
        ),
      );

      final offer = (await repository.offers().first).single;
      expect(offer.userId, 'u1');
      expect(offer.conversationId, 'c1');
      expect(offer.status, OfferStatus.pending);
      expect(offer.expiresAt, isNotNull);

      final message = (await repository.messages('c1').first).single;
      expect(message.offerId, offer.id);
      expect(message.fromTeam, isTrue);

      final notices = await db
          .collection('users')
          .doc('u1')
          .collection('notifications')
          .get();
      expect(
        notices.docs.single['title'],
        'New custom offer from ClicksOne Team',
      );
      final conversation = await db.collection('conversations').doc('c1').get();
      expect(conversation['unreadForUser'], 1);

      await repository.withdrawOffer(offer);
      expect(
        (await repository.offers().first).single.status,
        OfferStatus.withdrawn,
      );
    },
  );

  testWidgets('Opening a client clears their unread count everywhere', (
    tester,
  ) async {
    final repository = await openDemo(tester);
    // Ayesha has unread messages in two chats.
    final before = await repository.conversations().first;
    expect(
      before.where((c) => c.userId == 'demo-ayesha' && c.unreadForTeam > 0),
      hasLength(2),
    );
    await openAyesha(tester);
    final after = await repository.conversations().first;
    expect(
      after.where((c) => c.userId == 'demo-ayesha' && c.unreadForTeam > 0),
      isEmpty,
    );
    final row = find.byKey(const ValueKey('client-demo-ayesha'));
    expect(
      find.descendant(of: row, matching: find.byType(Badge)),
      findsNothing,
    );
    await tester.tap(find.byKey(const ValueKey('csr-bell')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Ayesha Khan sent'), findsNothing);
  });
}
