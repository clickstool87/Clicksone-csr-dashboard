import 'package:clicksone_csr_dashboard/csr/data/alert_stub.dart'
    if (dart.library.js_interop) 'package:clicksone_csr_dashboard/csr/data/alert_web.dart';
import 'package:clicksone_csr_dashboard/csr/data/alert_feed.dart';
import 'package:clicksone_csr_dashboard/csr/data/website_inquiries.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Disposing during overlapping audio unlocks leaves no timer', (
    tester,
  ) async {
    final player = AlertPlayer();
    final first = player.unlock();
    final second = player.unlock();
    player.dispose();
    await tester.pump();
    expect(await first, await second);
    expect(player.ready, isFalse);
    expect(await player.unlock(), isFalse);
  });

  test('Only new events ring, including later messages in the same chat', () {
    final feed = AlertFeed();
    for (final source in ['chats', 'orders', 'offers', 'website']) {
      expect(feed.update(source, ['existing']), isFalse);
      expect(feed.update(source, ['existing', 'chat:1']), isTrue);
      expect(feed.update(source, ['chat:1']), isFalse);
      expect(feed.update(source, ['chat:2']), isTrue);
      expect(feed.update(source, []), isFalse);
      expect(feed.update(source, ['chat:2']), isFalse);
    }
  });
  test('Unread website submission appears and can be acknowledged', () async {
    final inbox = WebsiteInquiries(FakeFirebaseFirestore());
    expect(await inbox.watch().first, isEmpty);
    await inbox.collection.doc('abc').set({
      'name': 'Visitor',
      'createdAt': DateTime.now(),
      'message': 'Question',
      'teamSeen': false,
      'email': 'a@example.org',
    });
    final notice = (await inbox.watch().first).single;
    expect(notice.message, 'Question');
    expect(notice.unread, isTrue);
    expect(notice.reply!.scheme, 'mailto');
    await inbox.markSeen(notice.id);
    final read = (await inbox.watch().first).single;
    expect(read.unread, isFalse);
    expect(read.contacted, isFalse);
    await inbox.markContacted(read.id);
    expect((await inbox.watch().first).single.contacted, isTrue);
  });
}
