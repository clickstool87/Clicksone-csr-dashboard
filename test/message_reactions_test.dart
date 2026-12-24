import 'package:clicksone_csr_dashboard/csr/data/csr_models.dart';
import 'package:clicksone_csr_dashboard/csr/data/csr_repository.dart';
import 'package:clicksone_csr_dashboard/features/messages/data/message_reactions.dart';
import 'package:clicksone_csr_dashboard/features/messages/widgets/message_reactions.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'csr_dashboard_test.dart' show openDemo;

void main() {
  test('Tapping the same reaction again removes it, another replaces it', () {
    expect(nextReaction(null, '👍'), '👍');
    expect(nextReaction('👍', '👍'), isNull);
    expect(nextReaction('👍', '✅'), '✅');
    expect(reactionsFrom({'u1': '👍', 'u2': 'not-allowed', 3: '✅'}), {
      'u1': '👍',
    });
  });

  test('Client and team each keep one reaction, seen on both sides', () async {
    final db = FakeFirebaseFirestore();
    final chat = db.collection('conversations').doc('c1');
    await chat.set({
      'userId': 'u1',
      'title': 'Logo design',
      'lastMessage': 'Hi',
      'lastMessageAt': Timestamp.now(),
      'unreadForTeam': 0,
      'unreadForUser': 0,
    });
    await chat.collection('messages').doc('m1').set({
      'senderId': 'u1',
      'senderRole': 'customer',
      'text': 'Here is the brief',
      'createdAt': Timestamp.now(),
    });
    // The client's app writes its own reaction straight to the message.
    final message = chat.collection('messages').doc('m1');
    Future<void> clientReacts(String emoji) =>
        message.update({'reactions.u1': emoji});
    Future<Object?> stored() async => (await message.get())['reactions'];
    final csr = FirestoreCsrRepository(
      db,
      const CsrMember(uid: 'csr-1', email: 'csr@example.com', name: 'CSR'),
    );

    await clientReacts('👍');
    await csr.react('c1', 'm1', '✅');
    // A second reaction from the same person replaces the first.
    await clientReacts('😊');

    final seenByTeam = (await csr.messages('c1').first).single;
    expect(seenByTeam.reactions, {'u1': '😊', 'csr-1': '✅'});
    expect(await stored(), {'u1': '😊', 'csr-1': '✅'});

    await csr.react('c1', 'm1', null);
    expect(await stored(), {'u1': '😊'});
  });

  testWidgets('In the dashboard, a CSR reacts with the react button', (
    tester,
  ) async {
    final repository = await openDemo(tester);
    await tester.tap(find.byKey(const ValueKey('client-demo-ayesha')));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('React').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('react-🙏')));
    await tester.pumpAndSettle();

    expect(find.byType(ReactionChips), findsOneWidget);
    final messages = await repository.messages('co1').first;
    expect(messages.where((m) => m.reactions.isNotEmpty).single.reactions, {
      'demo-csr': '🙏',
    });
  });
}
