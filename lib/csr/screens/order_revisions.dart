import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../data/csr_models.dart';

/// What the client asked to change on an order: the open request in full,
/// and every request behind "Revision history".
class OrderRevisions extends StatefulWidget {
  const OrderRevisions({
    required this.order,
    required this.revisions,
    super.key,
  });

  final CsrOrder order;
  final Stream<List<OrderRevision>> Function(String orderId) revisions;

  @override
  State<OrderRevisions> createState() => _OrderRevisionsState();
}

class _OrderRevisionsState extends State<OrderRevisions> {
  late final _stream = widget.revisions(widget.order.id);

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: _stream,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const Text(
          'Could not load the revision requests.',
          style: TextStyle(color: ClicksoneColors.mutedText, fontSize: 12),
        );
      }
      final list = snapshot.data ?? const <OrderRevision>[];
      if (list.isEmpty) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.order.order.revisionRequested)
            Text(
              list.first.description,
              key: ValueKey('revision-text-${widget.order.id}'),
              maxLines: 6,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12.5),
            ),
          TextButton(
            key: ValueKey('revision-history-${widget.order.id}'),
            onPressed: () => _showHistory(list),
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: const Size(0, 30),
            ),
            child: Text(
              'Revision history (${list.length})',
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ],
      );
    },
  );

  void _showHistory(List<OrderRevision> list) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('Revisions for ${widget.order.order.number}'),
      content: SizedBox(
        width: 420,
        child: ListView.separated(
          shrinkWrap: true,
          itemCount: list.length,
          separatorBuilder: (_, _) => const Divider(height: 20),
          itemBuilder: (context, i) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Revision ${list[i].number}'
                '${list[i].requestedAt == null ? '' : ' · ${formatOrderDate(list[i].requestedAt!)}'}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 4),
              SelectableText(list[i].description),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}
