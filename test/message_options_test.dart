import 'package:clicksone_csr_dashboard/csr/data/csr_models.dart';
import 'package:clicksone_csr_dashboard/csr/data/csr_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'csr_dashboard_test.dart' show openDemo;

void main() {
  test('Edits expire at 15 minutes. No edits to offers or other senders', () {
    final now = DateTime.now();
    CsrMessage msg(int minutes, {String? offer}) => CsrMessage(
      id: 'id',
      text: 'text',
      fromTeam: true,
      at: now.subtract(Duration(minutes: minutes)),
      senderId: 'a',
      offerId: offer,
    );
    expect(msg(14).canChange('a', now: now), isTrue);
    expect(msg(15).canChange('a', now: now), isFalse);
    expect(msg(0, offer: 'x').canChange('a', now: now), isFalse);
    expect(msg(0).canChange('b', now: now), isFalse);
  });
  test(
    'Edit and remove latest text, preserving message identity and preview',
    () async {
      final db = FakeFirebaseFirestore();
      final repository = FirestoreCsrRepository(
        db,
        const CsrMember(uid: 'a', email: 'a@example.org', name: 'A'),
      );
      final chat = db.collection('conversations').doc('c');
      await chat.set({'userId': 'u'});
      await repository.reply(
        const CsrConversation(
          id: 'c',
          userId: 'u',
          title: 'C',
          lastMessage: '',
        ),
        'First',
      );
      Future<CsrMessage> read() async =>
          (await repository.messages('c').first).single;
      final original = await read();
      await repository.changeMessage('c', original, 'Second');
      expect((await read()).edited, isTrue);
      expect((await chat.get())['lastMessage'], 'Second');
      await repository.changeMessage('c', await read(), null);
      expect((await read()).deleted, isTrue);
      expect((await read()).id, original.id);
      expect((await chat.get())['lastMessage'], 'Message deleted');
    },
  );
  testWidgets(
    'Read chats still need replies. A quoted answer leaves the other chat waiting',
    (t) async {
      final repo = await openDemo(t);
      Future<void> tap(Finder f) async {
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await tap(find.byKey(const ValueKey('clients-waiting')));
      expect(find.text('Sara Malik'), findsNothing);
      await tap(find.byKey(const ValueKey('client-demo-ayesha')));
      expect(find.text('Needs Reply (1)'), findsOneWidget);
      await tap(find.byKey(const ValueKey('options-co1-3')));
      expect(find.text('Delete'), findsNothing);
      await tap(find.text('Reply'));
      await t.enterText(find.byType(TextFormField), 'Yes');
      await t.pump();
      await tap(find.widgetWithText(FilledButton, 'Send'));
      expect((await repo.messages('co1').first).last.text, contains('tagline'));
      expect(find.text('Needs Reply (1)'), findsOneWidget);
      await tap(find.byKey(const ValueKey('options-m5')));
      await tap(find.text('Edit'));
      await t.enterText(find.byType(TextFormField), 'Sure');
      await tap(find.widgetWithText(FilledButton, 'Save'));
      expect(find.textContaining('Edited'), findsOneWidget);
      await tap(find.byKey(const ValueKey('options-m5')));
      await tap(find.text('Delete'));
      await tap(find.widgetWithText(FilledButton, 'Delete'));
      expect(find.text('Message deleted'), findsOneWidget);
    },
  );
}
