import 'dart:typed_data';

import 'package:clicksone_csr_dashboard/csr/data/csr_models.dart';
import 'package:clicksone_csr_dashboard/csr/data/csr_repository.dart';
import 'package:clicksone_csr_dashboard/features/messages/data/chat_attachments.dart';
import 'package:clicksone_csr_dashboard/features/messages/widgets/chat_attachment_widgets.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:file_picker/file_picker.dart' show PlatformFile;
import 'package:flutter_test/flutter_test.dart';

const _mb = 1024 * 1024;

Uint8List _file(int size) {
  final bytes = Uint8List(size);
  for (var i = 0; i < size; i += 997) {
    bytes[i] = i % 251;
  }
  return bytes;
}

void main() {
  setUp(FirestoreAttachmentStore.clearCache);

  test('The team upload limit is fixed at 5 MB', () {
    expect(maxAttachmentBytes, 5 * _mb);
  });

  for (final size in [_mb, 5 * _mb]) {
    test('${size ~/ _mb} MB is stored and read back unchanged', () async {
      final store = FirestoreAttachmentStore(FakeFirebaseFirestore());
      final bytes = _file(size);
      final upload = AttachmentUpload();
      final seen = <double>[];
      upload.progress.addListener(() => seen.add(upload.progress.value));
      final (id, parts) = await store.save('c1', 'team', bytes, upload: upload);
      expect(parts, (size / attachmentPartBytes).ceil());
      expect(parts, lessThanOrEqualTo(8));
      expect(seen, hasLength(parts));
      expect(seen.last, 1);
      FirestoreAttachmentStore.clearCache();
      final back = await store.load(
        'c1',
        MessageAttachment(
          id: id,
          name: 'a',
          mime: 'a/b',
          size: size,
          parts: parts,
          isImage: false,
        ),
      );
      expect(back.length, size);
      var same = true;
      for (var i = 0; i < size && same; i++) {
        same = back[i] == bytes[i];
      }
      expect(same, isTrue);
    });
  }

  test('5 MB plus one byte is refused before anything is stored', () async {
    final db = FakeFirebaseFirestore();
    await expectLater(
      FirestoreAttachmentStore(db).save('c1', 'team', Uint8List(5 * _mb + 1)),
      throwsA(
        isA<AttachmentTooBig>().having(
          (e) => '$e',
          'text',
          contains('5 MB limit'),
        ),
      ),
    );
    expect(db.dump(), '{}');
    expect(
      const PickedFiles([], tooBig: ['a.zip']).tooBigMessage,
      'a.zip is over 5 MB and was left out.',
    );
  });

  test('An interrupted upload goes on where it stopped', () async {
    final db = FakeFirebaseFirestore();
    final store = FirestoreAttachmentStore(db);
    final bytes = _file(3 * _mb);
    final upload = AttachmentUpload()
      ..id = 'a1'
      ..savedParts = 2;
    final (id, parts) = await store.save('c1', 'team', bytes, upload: upload);
    expect(id, 'a1');
    expect(parts, 5);
    final saved = await db
        .collection('conversations/c1/attachments/a1/parts')
        .get();
    // Pieces 0 and 1 were already there; only the rest is written.
    expect(saved.docs.map((d) => d.id), unorderedEquals(['2', '3', '4']));
  });

  test('Sending again does not make a second message', () async {
    final db = FakeFirebaseFirestore();
    await db.collection('conversations').doc('c1').set({
      'userId': 'u1',
      'title': 'Clicks Team',
      'unreadForUser': 0,
    });
    final csr = FirestoreCsrRepository(
      db,
      const CsrMember(uid: 'csr-1', email: 'csr@example.com', name: 'CSR'),
    );
    const chat = CsrConversation(
      id: 'c1',
      userId: 'u1',
      title: 'x',
      lastMessage: '',
    );
    final upload = AttachmentUpload();
    for (var i = 0; i < 2; i++) {
      await csr.sendAttachment(
        chat,
        name: 'a.pdf',
        mime: 'application/pdf',
        bytes: _file(_mb),
        isImage: false,
        upload: upload,
      );
    }
    final messages = await db.collection('conversations/c1/messages').get();
    expect(messages.docs.single.id, upload.id);
    final notices = await db.collection('users/u1/notifications').get();
    expect(notices.docs, hasLength(1));
    final stored = await db.collection('conversations').doc('c1').get();
    expect(stored.data()?['unreadForUser'], 1);
  });

  test('A picked file is read once, into a buffer of its own size', () async {
    PlatformFile file(int size) => PlatformFile(
      name: 'a.bin',
      size: size,
      readStream: Stream.fromIterable([
        [1, 2, 3],
        [4, 5],
      ]),
    );
    expect(await readPickedFile(file(5)), [1, 2, 3, 4, 5]);
    // Cut short, or changed while reading: not sent half.
    expect(await readPickedFile(file(6)), isNull);
    expect(await readPickedFile(file(4)), isNull);
  });

  test('Old default chat titles show the corrected name', () {
    expect(chatTitle('Clicks Team'), 'ClicksOne Team');
    expect(chatTitle('Clicks Team logo'), 'Clicks Team logo');
  });
}
