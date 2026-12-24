import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../data/csr_models.dart';

/// Emoji the team can add to a reply: friendly and professional.
const replyEmoji = [
  '😊', '🙂', '😀', '😄', '😉', '🙏', '👍', '👏', //
  '🙌', '👌', '✅', '✔️', '❌', '⭐', '✨', '🎉', //
  '💜', '❤️', '🔥', '💡', '📌', '📎', '📅', '⏰', //
  '🚀', '🎨', '🖌️', '💻', '📱', '📦', '💬', '👋',
];

/// A small grid of emoji above [anchor]; returns the one picked.
Future<String?> showEmojiPicker(BuildContext anchor) => _popup<String>(
  anchor,
  width: 312,
  child: (close) => Padding(
    padding: const EdgeInsets.all(10),
    child: Wrap(
      key: const ValueKey('emoji-picker'),
      spacing: 4,
      runSpacing: 4,
      children: [
        for (final emoji in replyEmoji)
          InkWell(
            key: ValueKey('emoji-$emoji'),
            borderRadius: BorderRadius.circular(8),
            onTap: () => close(emoji),
            child: SizedBox(
              width: 32,
              height: 32,
              child: Center(
                child: Text(emoji, style: const TextStyle(fontSize: 20)),
              ),
            ),
          ),
      ],
    ),
  ),
);

/// The team's quick replies above [anchor]: pick one to put it in the reply
/// box, save the current text as a new one, or remove a saved one. Until
/// the team saves their own, a few suggested answers are shown.
Future<String?> showQuickReplies(
  BuildContext anchor, {
  required List<QuickReply> saved,
  required String current,
  required Future<void> Function(String text) onSave,
  required Future<void> Function(QuickReply reply) onRemove,
}) => _popup<String>(
  anchor,
  width: 380,
  child: (close) => _QuickReplies(
    saved: saved,
    current: current,
    onPick: close,
    onSave: onSave,
    onRemove: onRemove,
  ),
);

class _QuickReplies extends StatefulWidget {
  const _QuickReplies({
    required this.saved,
    required this.current,
    required this.onPick,
    required this.onSave,
    required this.onRemove,
  });

  final List<QuickReply> saved;
  final String current;
  final ValueChanged<String> onPick;
  final Future<void> Function(String text) onSave;
  final Future<void> Function(QuickReply reply) onRemove;

  @override
  State<_QuickReplies> createState() => _QuickRepliesState();
}

class _QuickRepliesState extends State<_QuickReplies> {
  late final _saved = [...widget.saved];
  bool _savedNow = false;

  @override
  Widget build(BuildContext context) {
    final text = widget.current.trim();
    final canSave =
        !_savedNow &&
        text.isNotEmpty &&
        !_saved.any((reply) => reply.text == text);
    return Column(
      key: const ValueKey('quick-replies'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 14, 16, 6),
          child: Text(
            'Quick replies',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
          ),
        ),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.symmetric(vertical: 4),
            children: [
              if (_saved.isEmpty)
                for (final suggestion in defaultQuickReplies)
                  _Row(
                    text: suggestion,
                    onTap: () => widget.onPick(suggestion),
                  ),
              for (final reply in _saved)
                _Row(
                  text: reply.text,
                  onTap: () => widget.onPick(reply.text),
                  onRemove: () async {
                    setState(() => _saved.remove(reply));
                    await widget.onRemove(reply);
                  },
                ),
            ],
          ),
        ),
        if (_saved.isEmpty)
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              'Suggestions. Type a reply and save it to keep your own.',
              style: TextStyle(color: ClicksoneColors.mutedText, fontSize: 12),
            ),
          ),
        const Divider(height: 1),
        TextButton.icon(
          key: const ValueKey('quick-save'),
          onPressed: canSave
              ? () async {
                  setState(() => _savedNow = true);
                  await widget.onSave(text);
                  if (mounted) {
                    setState(
                      () => _saved.add(QuickReply(id: 'new', text: text)),
                    );
                  }
                }
              : null,
          icon: const Icon(Icons.bookmark_add_outlined, size: 18),
          label: Text(
            _savedNow
                ? 'Saved'
                : text.isEmpty
                ? 'Type a reply to save it here'
                : 'Save what I typed as a quick reply',
          ),
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.text, required this.onTap, this.onRemove});

  final String text;
  final VoidCallback onTap;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 9, 8, 9),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13),
            ),
          ),
          if (onRemove != null)
            IconButton(
              tooltip: 'Remove',
              visualDensity: VisualDensity.compact,
              iconSize: 18,
              onPressed: onRemove,
              icon: const Icon(Icons.close, color: ClicksoneColors.mutedText),
            ),
        ],
      ),
    ),
  );
}

/// A small card above [anchor] (below it when there is no room).
Future<T?> _popup<T>(
  BuildContext anchor, {
  required double width,
  required Widget Function(ValueChanged<T> close) child,
}) {
  final box = anchor.findRenderObject() as RenderBox?;
  final rect = box == null || !box.hasSize
      ? null
      : box.localToGlobal(Offset.zero) & box.size;
  return showGeneralDialog<T>(
    context: anchor,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 140),
    pageBuilder: (context, _, _) {
      final size = MediaQuery.sizeOf(context);
      final left = ((rect?.left ?? size.width / 2) - 8).clamp(
        8.0,
        (size.width - width - 8).clamp(8.0, double.infinity),
      );
      final bottom = size.height - (rect?.top ?? size.height / 2) + 8;
      return Stack(
        children: [
          Positioned(
            left: left,
            bottom: bottom.clamp(8.0, size.height - 120),
            width: width,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: size.height * 0.6),
              child: Material(
                color: Colors.white,
                elevation: 8,
                shadowColor: const Color(0x331B0E3D),
                borderRadius: BorderRadius.circular(16),
                clipBehavior: Clip.antiAlias,
                child: child((value) => Navigator.of(context).pop(value)),
              ),
            ),
          ),
        ],
      );
    },
    transitionBuilder: (context, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
  );
}
