import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../app/theme.dart';
import '../data/website_inquiries.dart';
import '../data/csr_models.dart';
import '../data/compose_stub.dart'
    if (dart.library.js_interop) '../data/compose_web.dart';

class InquiriesButton extends StatefulWidget {
  const InquiriesButton({
    super.key,
    required this.items,
    required this.repository,
    this.failed = false,
    this.demoNames = const [],
  });
  final List<WebsiteInquiry>? items;
  final WebsiteInquiries? repository;
  final bool failed;
  final List<String> demoNames;
  @override
  State<InquiriesButton> createState() => _InquiriesButtonState();
}

class _InquiriesButtonState extends State<InquiriesButton> {
  final menu = MenuController();
  String? expanded;
  String tab = 'All';
  String? error;
  final busy = <String>{};
  final _start = DateTime.now();
  final _read = <String>{};
  final _contacted = <String>{'demo/2'};

  List<WebsiteInquiry> get _samples {
    final names = widget.demoNames;
    if (names.isEmpty) return const [];
    const samples = [
      (
        'Website & Web Design',
        'We are opening a design studio. Could you send a quote for a five-page website with a portfolio and a booking form?',
        2,
      ),
      (
        'Logo Design',
        'Could you refresh our logo and include versions for social media? We would like to launch in two weeks.',
        16,
      ),
      (
        'Social Media Design',
        'We need six Instagram posts for our January campaign. Can you share your packages and turnaround time?',
        1500,
      ),
    ];
    return [
      for (var i = 0; i < samples.length; i++)
        WebsiteInquiry('demo/$i', {
          'name': '${names[i % names.length]} · Demo',
          'email': 'inquiry${i + 1}@example.invalid',
          'service': samples[i].$1,
          'message': samples[i].$2,
          'createdAt': _start.subtract(Duration(minutes: samples[i].$3)),
          'teamSeen': _read.contains('demo/$i'),
          if (_contacted.contains('demo/$i')) 'contactedAt': _start,
        }),
    ];
  }

  Future<void> save(WebsiteInquiry item, {bool contacted = false}) async {
    // Firestore document IDs cannot contain a slash.
    if (item.id.startsWith('demo/')) {
      setState(() {
        _read.add(item.id);
        if (contacted) _contacted.add(item.id);
      });
      return;
    }
    if (!busy.add(item.id)) return;
    setState(() => error = null);
    try {
      final db = widget.repository!;
      if (contacted) {
        await db.markContacted(item.id);
      } else {
        await db.markSeen(item.id);
      }
    } catch (_) {
      if (mounted)
        setState(() => error = 'Could not save this update. Please try again.');
    } finally {
      if (mounted) setState(() => busy.remove(item.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final compact = size.width < 820;
    final samples = _samples;
    final all = [...samples, ...?widget.items];
    final count = all.where((e) => e.unread).length;
    final pending = all.where((e) => !e.contacted).length;
    final shown = all
        .where((e) => tab == 'All' || (tab == 'Contacted') == e.contacted)
        .toList();
    return MenuAnchor(
      controller: menu,
      alignmentOffset: const Offset(0, 8),
      reservedPadding: const EdgeInsets.all(8),
      style: MenuStyle(
        alignment: AlignmentDirectional.bottomEnd,
        elevation: const WidgetStatePropertyAll(10),
        shadowColor: const WidgetStatePropertyAll(Color(0x55271062)),
        padding: const WidgetStatePropertyAll(EdgeInsets.zero),
        backgroundColor: const WidgetStatePropertyAll(Colors.white),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: ClicksoneColors.border),
          ),
        ),
      ),
      menuChildren: [
        SizedBox(
          width: math.min(464.0, size.width - 24),
          height: math.min(580.0, math.max(180.0, size.height - 124)),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 8, 14),
                child: Row(
                  children: [
                    if (size.width >= 380) ...[
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(13),
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFF956AFF), ClicksoneColors.purple],
                          ),
                        ),
                        child: const Icon(
                          Icons.mark_email_unread_outlined,
                          color: Colors.white,
                          size: 23,
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Website Enquiries',
                            style: TextStyle(
                              fontSize: 18,
                              letterSpacing: -0.4,
                              fontWeight: FontWeight.w800,
                              color: ClicksoneColors.text,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '$count unread  ·  $pending awaiting contact',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF645D78),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close enquiries',
                      onPressed: menu.close,
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 20,
                        color: Color(0xFF625972),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(4),
                margin: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F1F9),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Row(
                  children: [
                    for (final name in ['All', 'New', 'Contacted'])
                      Expanded(
                        child: Semantics(
                          selected: tab == name,
                          child: Material(
                            color: tab == name
                                ? Colors.white
                                : Colors.transparent,
                            elevation: tab == name ? 2 : 0,
                            shadowColor: const Color(0x44291C53),
                            borderRadius: BorderRadius.circular(10),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: () => setState(() {
                                tab = name;
                                expanded = null;
                                error = null;
                              }),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 11,
                                ),
                                child: Text(
                                  name == 'New' ? 'New ($pending)' : name,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: tab == name
                                        ? ClicksoneColors.purple
                                        : const Color(0xFF625972),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    error!,
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
              Expanded(
                child:
                    samples.isEmpty &&
                        (widget.failed || widget.repository == null)
                    ? const Center(
                        child: Text(
                          'Website enquiries unavailable. Check team access.',
                          textAlign: TextAlign.center,
                        ),
                      )
                    : samples.isEmpty && widget.items == null
                    ? const Center(child: CircularProgressIndicator())
                    : shown.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.mark_email_read_outlined,
                              color: ClicksoneColors.purple,
                              size: 34,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              switch (tab) {
                                'New' => 'No enquiries waiting for contact',
                                'Contacted' => 'No contacted enquiries yet',
                                _ => 'No website enquiries yet',
                              },
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.separated(
                        primary: false,
                        key: ValueKey(tab),
                        padding: const EdgeInsets.all(12),
                        itemCount: shown.length,
                        separatorBuilder: (_, i) => const SizedBox(height: 10),
                        itemBuilder: (_, i) => _row(shown[i]),
                      ),
              ),
            ],
          ),
        ),
      ],
      builder: (context, controller, _) {
        void toggle() =>
            controller.isOpen ? controller.close() : controller.open();
        final icon = Badge(
          backgroundColor: ClicksoneColors.purple,
          isLabelVisible: compact && count > 0,
          label: Text('$count'),
          child: const Icon(Icons.mail_outline_rounded, size: 21),
        );
        if (compact)
          return IconButton(
            tooltip: 'Enquiries',
            onPressed: toggle,
            color: ClicksoneColors.purple,
            icon: icon,
          );
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
              backgroundColor: ClicksoneColors.purpleSoft,
              side: const BorderSide(color: Color(0xFFB69AFF)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            onPressed: toggle,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                icon,
                const SizedBox(width: 7),
                const Text(
                  'Enquiries',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                if (count > 0) ...[
                  const SizedBox(width: 8),
                  Badge(
                    backgroundColor: ClicksoneColors.purple,
                    label: Text('$count'),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _row(WebsiteInquiry item) {
    final open = expanded == item.id;
    final address = item.reply;
    final contact = [
      item.email,
      item.phone,
    ].where((s) => s.isNotEmpty).join(' · ');
    return Material(
      key: ValueKey('inquiry-${item.id}'),
      color: open ? const Color(0xFFF9F7FF) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: BorderSide(
          color: open
              ? const Color(0xFFBBA3FF)
              : item.unread
              ? ClicksoneColors.border
              : const Color(0xFFECEAF2),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () {
              setState(() {
                expanded = open ? null : item.id;
                error = null;
              });
              if (!open && item.unread) save(item);
            },
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 10, top: 2),
                    child: Badge(
                      isLabelVisible: item.unread,
                      backgroundColor: ClicksoneColors.purple,
                      smallSize: 9,
                      child: CircleAvatar(
                        radius: 18,
                        backgroundColor: item.contacted
                            ? const Color(0xFFDDF7EE)
                            : const Color(0xFFEDE6FF),
                        child: Text(
                          item.name.characters.first.toUpperCase(),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: item.contacted
                                ? const Color(0xFF08785D)
                                : ClicksoneColors.purple,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                item.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            Text(
                              timeAgo(item.at),
                              style: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFF6B637C),
                              ),
                            ),
                            Icon(
                              open ? Icons.expand_less : Icons.expand_more,
                              size: 18,
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          item.service,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            color: ClicksoneColors.purple,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          [
                            if (item.at != null)
                              formatOrderDate(item.at!.toLocal()),
                            item.unread ? 'Unread' : 'Read',
                          ].join(' · '),
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF6B637C),
                          ),
                        ),
                        if (!open && item.message.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            item.message,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              height: 1.4,
                              color: Color(0xFF625972),
                            ),
                          ),
                        ],
                        if (item.contacted)
                          Container(
                            margin: const EdgeInsets.only(top: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE0F8F0),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text(
                              '✓ Contacted',
                              style: TextStyle(
                                color: Color(0xFF08785D),
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (open)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Divider(height: 12, color: ClicksoneColors.border),
                  if (contact.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: SelectableText(
                        contact,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF504767),
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  SelectableText(
                    item.message.isEmpty ? 'No message provided' : item.message,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.48,
                      color: ClicksoneColors.text,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (address != null)
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: ClicksoneColors.purple,
                            padding: const EdgeInsets.symmetric(horizontal: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () {
                            try {
                              compose(address);
                            } catch (_) {
                              setState(
                                () => error =
                                    'Open your mail app and copy the email address above.',
                              );
                            }
                          },
                          icon: const Icon(Icons.mail_outline, size: 17),
                          label: const Text('Reply by email'),
                        ),
                      if (!item.contacted)
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 13),
                            foregroundColor: ClicksoneColors.text,
                            backgroundColor: Colors.white,
                            side: const BorderSide(color: Color(0xFFD6CEE8)),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: busy.contains(item.id)
                              ? null
                              : () => save(item, contacted: true),
                          child: const Text('Mark contacted'),
                        ),
                      if (contact.isNotEmpty)
                        IconButton(
                          tooltip: 'Copy contact',
                          onPressed: () async {
                            try {
                              await Clipboard.setData(
                                ClipboardData(text: contact),
                              );
                              if (mounted)
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Contact copied.'),
                                  ),
                                );
                            } catch (_) {
                              if (mounted)
                                setState(
                                  () => error =
                                      'Select and copy the contact above.',
                                );
                            }
                          },
                          icon: const Icon(Icons.copy_rounded, size: 17),
                        ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
