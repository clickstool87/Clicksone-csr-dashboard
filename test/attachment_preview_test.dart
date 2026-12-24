import 'dart:typed_data';

import 'package:clicksone_csr_dashboard/csr/data/csr_models.dart';
import 'package:clicksone_csr_dashboard/csr/data/csr_repository.dart';
import 'package:clicksone_csr_dashboard/features/messages/data/chat_attachments.dart';
import 'package:clicksone_csr_dashboard/features/messages/widgets/chat_attachment_widgets.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'csr_dashboard_test.dart' show openDemo;

final _png = Uint8List.fromList(const [
  137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, //
  0, 0, 0, 1, 8, 6, 0, 0, 0, 31, 21, 196, 137, 0, 0, 0, 13, 73, 68, 65, 84, //
  120, 156, 99, 248, 207, 192, 240, 31, 0, 5, 0, 1, 255, 137, 153, 61, 29, //
  0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130,
]);

PickedAttachment _photo(String name) =>
    PickedAttachment(name: name, mime: 'image/png', bytes: _png, isImage: true);

void main() {
  testWidgets('Picked photos and files wait in a tray and can be removed '
      'before sending', (tester) async {
    final files = [
      _photo('one.png'),
      _photo('two.png'),
      PickedAttachment(
        name: 'brief.pdf',
        mime: 'application/pdf',
        bytes: Uint8List(2048),
        isImage: false,
      ),
    ];
    var added = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => AttachmentTray(
              files: files,
              onRemove: (i) => setState(() => files.removeAt(i)),
              onAdd: () => added++,
            ),
          ),
        ),
      ),
    );
    expect(find.byKey(const ValueKey('attachment-tray-item-2')), findsOne);
    expect(find.text('brief.pdf'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('attachment-tray-remove-0')));
    await tester.pump();
    expect(files.map((f) => f.name), ['two.png', 'brief.pdf']);
    expect(find.byKey(const ValueKey('attachment-tray-item-2')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('attachment-tray-add')));
    expect(added, 1);
  });

  test('Files over the limit are named, not sent', () {
    expect(
      const PickedFiles([], tooBig: ['big.mov']).tooBigMessage,
      'big.mov is over 5.0 MB and was left out.',
    );
    expect(
      const PickedFiles([], tooBig: ['a.mov', 'b.mov']).tooBigMessage,
      'a.mov and 1 more are over 5.0 MB and were left out.',
    );
    expect(const PickedFiles([]).tooBigMessage, isNull);
  });

  test('The team sends a photo that the client app can read', () async {
    final db = FakeFirebaseFirestore();
    await db.collection('conversations').doc('c1').set({
      'userId': 'u1',
      'title': 'Logo design',
      'lastMessage': 'Hi',
      'lastMessageAt': Timestamp.now(),
      'unreadForTeam': 0,
      'unreadForUser': 0,
    });
    FirestoreAttachmentStore.clearCache();
    final csr = FirestoreCsrRepository(
      db,
      const CsrMember(uid: 'csr-1', email: 'csr@example.com', name: 'CSR'),
    );
    final chat = (await csr.conversations().first).single;
    await csr.sendAttachment(
      chat,
      name: 'concept.png',
      mime: 'image/png',
      bytes: _png,
      isImage: true,
    );

    final conversation = await db.collection('conversations').doc('c1').get();
    expect(conversation['lastMessage'], 'Sent a photo');
    expect(conversation['lastSenderRole'], 'team');
    expect(conversation['unreadForUser'], 1);

    final message = (await csr.messages('c1').first).single;
    expect(message.fromTeam, isTrue);
    expect(message.attachment?.isImage, isTrue);
    expect(message.visibleText, '');

    // What the client's app reads: the message map and the stored pieces.
    final saved = await db.collection('conversations/c1/messages').get();
    final map = saved.docs.single['attachment'] as Map<String, dynamic>;
    expect(map.keys.toSet(), {'id', 'name', 'mime', 'size', 'parts', 'kind'});
    expect(map['name'], 'concept.png');
    expect(map['kind'], 'image');
    final parts = await db
        .collection('conversations/c1/attachments/${map['id']}/parts')
        .get();
    expect(parts.docs, hasLength(1));
    FirestoreAttachmentStore.clearCache();
    expect(await csr.attachmentBytes('c1', message.attachment!), _png);
  });

  testWidgets('A CSR sends a photo from the inbox and sees it in the chat', (
    tester,
  ) async {
    final repository = await openDemo(tester);
    await tester.tap(find.byKey(const ValueKey('client-demo-ayesha')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('reply-attach')), findsOneWidget);

    final chat = (await repository.conversations().first).firstWhere(
      (c) => c.id == 'co1',
    );
    await tester.runAsync(
      () => repository.sendAttachment(
        chat,
        name: 'concept.png',
        mime: 'image/png',
        bytes: _png,
        isImage: true,
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.byType(ChatPhoto), findsOneWidget);
    expect(find.text('Photo'), findsNothing);
  });
}
