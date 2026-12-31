import 'dart:async';

import 'package:clicksone_csr_dashboard/csr/csr_app.dart';
import 'package:clicksone_csr_dashboard/csr/data/csr_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/demo_data.dart';

CsrConversation chat({DateTime? typedAt, DateTime? sentAt}) => CsrConversation(
  id: 'typing-chat',
  userId: 'demo-ayesha',
  title: 'ClicksOne Team',
  lastMessage: 'hi',
  lastMessageAt: sentAt,
  customerTypingAt: typedAt,
);

DateTime ago(int seconds) =>
    DateTime.now().subtract(Duration(seconds: seconds));

class _TypingRepository extends DemoCsrRepository {
  final live = StreamController<List<CsrConversation>>();

  @override
  Stream<List<CsrConversation>> conversations() => live.stream;
}

void main() {
  test('Typing ends when the message is sent, or after a few seconds', () {
    expect(chat().clientTyping, isFalse);
    expect(chat(typedAt: ago(1)).clientTyping, isTrue);
    expect(chat(typedAt: ago(1), sentAt: ago(60)).clientTyping, isTrue);
    // Sent right after typing.
    expect(chat(typedAt: ago(2), sentAt: ago(1)).clientTyping, isFalse);
    // Typing the next message.
    expect(chat(typedAt: ago(1), sentAt: ago(2)).clientTyping, isTrue);
    expect(chat(typedAt: ago(7)).clientTyping, isFalse);
  });

  testWidgets('"Typing..." goes away by itself; an empty box is not typing', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = _TypingRepository();
    repository.live.add([chat()]);
    await tester.pumpWidget(
      CsrApp(auth: DemoCsrAuth(), repositoryFor: (_) => repository),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('csr-email')),
      'team@example.org',
    );
    await tester.enterText(find.byKey(const ValueKey('csr-password')), 'pw');
    await tester.tap(find.byKey(const ValueKey('csr-sign-in')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('client-demo-ayesha')));
    repository.live.add([chat(typedAt: DateTime.now(), sentAt: ago(60))]);
    await tester.pump();
    await tester.pump();
    expect(find.text('Typing...'), findsWidgets);

    // No new data arrives; only time passes.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 6)),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.text('Typing...'), findsNothing);

    final field = find.byKey(const ValueKey('reply-field'));
    await tester.enterText(field, 'H');
    expect(repository.typingSent, hasLength(1));
    await tester.enterText(field, '');
    expect(repository.typingSent, hasLength(1));
  });
}
