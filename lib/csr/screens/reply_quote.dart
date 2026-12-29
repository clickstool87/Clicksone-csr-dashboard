import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../data/csr_models.dart';

class CsrReplyQuote {
  const CsrReplyQuote(this.label, this.text, {this.originalId});

  final String label;
  final String text;
  final String? originalId;

  static String _sender(CsrMessage message, String clientName) {
    if (message.system) return 'Quoted message';
    return message.fromTeam ? 'ClicksOne Team' : clientName;
  }

  static String _preview(CsrMessage message) {
    if (message.deleted) return 'This message was deleted';
    return _parts(message)?.body ??
        (message.visibleText.isNotEmpty
            ? message.visibleText
            : message.attachment?.name ?? message.text);
  }

  factory CsrReplyQuote.original(CsrMessage message, String clientName) =>
      CsrReplyQuote(
        _sender(message, clientName),
        _preview(message),
        originalId: message.id,
      );

  static (String, CsrReplyQuote?) display(
    CsrMessage message,
    List<CsrMessage> messages,
    int index,
    Map<String, CsrMessage> byId,
    String clientName,
  ) {
    if (message.deleted || message.system) return (message.visibleText, null);
    final reference = message.replyTo;
    if (reference != null) {
      final target = reference == message.id ? null : byId[reference];
      return (
        message.visibleText,
        target == null
            ? const CsrReplyQuote(
                'Quoted message',
                'Original message unavailable',
              )
            : CsrReplyQuote.original(target, clientName),
      );
    }
    final legacy = _parts(message);
    if (legacy == null) return (message.visibleText, null);
    CsrMessage? first;
    bool ambiguous = false;
    for (var i = 0; i < index; i++) {
      final candidate = messages[i];
      if (candidate.system ||
          candidate.deleted ||
          _snippet(candidate.text) != legacy.quote)
        continue;
      if (first != null) {
        ambiguous = true;
        if (first.fromTeam != candidate.fromTeam) {
          return (legacy.body, CsrReplyQuote('Quoted message', legacy.quote));
        }
      }
      first ??= candidate;
    }
    final original = first;
    return (
      legacy.body,
      original == null
          ? CsrReplyQuote('Quoted message', legacy.quote)
          : CsrReplyQuote(
              _sender(original, clientName),
              _parts(original)?.body ?? legacy.quote,
              originalId: ambiguous ? null : original.id,
            ),
    );
  }

  static final _prefix = RegExp(r'^↪ “([^\r\n]{1,400})”\r?\n');

  static String _snippet(String text) => text
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim()
      .characters
      .take(100)
      .toString();

  static ({String quote, String body})? _parts(CsrMessage message) {
    if (!message.fromTeam ||
        message.system ||
        message.deleted ||
        message.replyTo != null ||
        message.offerId != null ||
        message.attachment != null) {
      return null;
    }
    final match = _prefix.firstMatch(message.text);
    if (match == null) return null;
    final quote = match.group(1)!;
    final body = message.text.substring(match.end);
    if (body.trim().isEmpty || _snippet(quote) != quote) return null;
    return (quote: quote, body: body);
  }
}

class ReplyInset extends StatelessWidget {
  const ReplyInset(this.quote, {this.outgoing = false, this.onOpen, super.key});

  final CsrReplyQuote quote;
  final bool outgoing;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final accent = outgoing ? const Color(0xFFF1DDFF) : ClicksoneColors.purple;
    return Material(
      key: const ValueKey('csr-quote-inset'),
      color: outgoing ? const Color(0x32FFFFFF) : const Color(0xFFF2ECFD),
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(10, 6, 9, 6),
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: accent, width: 3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                quote.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: accent,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                quote.text,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: outgoing ? Colors.white : ClicksoneColors.text,
                  fontSize: 12,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
