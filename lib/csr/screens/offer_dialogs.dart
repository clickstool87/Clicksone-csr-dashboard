import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../data/csr_models.dart';
import 'csr_widgets.dart';

/// Create an offer: pick one of Clicksone's services, then fill in the
/// offer. Returns what to send, or null if the team closes it.
Future<OfferDraft?> showCreateOffer(
  BuildContext context, {
  required List<CsrService> services,
  required CsrClient client,
}) async {
  while (true) {
    final service = await showDialog<CsrService>(
      context: context,
      builder: (_) => _SelectService(services: services),
    );
    if (service == null || !context.mounted) return null;
    final result = await showDialog<_FormResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _OfferForm(service: service, client: client),
    );
    if (result == null) return null;
    if (result.draft != null) return result.draft;
    // Back: choose another service.
  }
}

class _SelectService extends StatelessWidget {
  const _SelectService({required this.services});

  final List<CsrService> services;

  @override
  Widget build(BuildContext context) => Dialog(
    key: const ValueKey('select-service'),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560, maxHeight: 640),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 12, 4),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Choose a service',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 0, 24, 12),
            child: Text(
              'Which Clicksone service is this offer for?',
              style: TextStyle(color: ClicksoneColors.mutedText),
            ),
          ),
          Flexible(
            child: services.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    itemCount: services.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final service = services[i];
                      return Material(
                        color: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: const BorderSide(color: Color(0xFFEDE8F8)),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          key: ValueKey('service-${service.id}'),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 4,
                          ),
                          leading: _ServiceBadge(service: service),
                          title: Text(
                            service.title,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: service.specialistName.isEmpty
                              ? null
                              : Text('Specialist: ${service.specialistName}'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.pop(context, service),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    ),
  );
}

class _ServiceBadge extends StatelessWidget {
  const _ServiceBadge({required this.service, this.size = 44});

  final CsrService service;
  final double size;

  @override
  Widget build(BuildContext context) => ServiceThumb(
    serviceId: service.id,
    label: service.specialistName.isNotEmpty
        ? service.specialistName
        : service.title,
    color: service.color,
    size: size,
  );
}

class _FormResult {
  const _FormResult.back() : draft = null;
  const _FormResult.send(OfferDraft this.draft);

  final OfferDraft? draft;
}

class _OfferForm extends StatefulWidget {
  const _OfferForm({required this.service, required this.client});

  final CsrService service;
  final CsrClient client;

  @override
  State<_OfferForm> createState() => _OfferFormState();
}

class _OfferFormState extends State<_OfferForm> {
  static const _maxDescription = 1500;
  static const _deliveryChoices = [1, 2, 3, 4, 5, 7, 10, 14, 21, 30];

  final _description = TextEditingController();
  final _price = TextEditingController();
  int _revisions = 0;
  int _delivery = 3;
  bool _expires = false;
  int _expiresIn = 3;
  bool _askRequirements = true;
  final _includes = <String>{};
  String? _error;

  @override
  void initState() {
    super.initState();
    _description.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _description.dispose();
    _price.dispose();
    super.dispose();
  }

  void _send() {
    final description = _description.text.trim();
    final price = int.tryParse(_price.text.trim());
    final problem = description.isEmpty
        ? 'Describe what the client gets with this offer.'
        : price == null
        ? 'Enter the price in whole US dollars.'
        : price < 5
        ? 'The price must be at least \$5.'
        : price > 20000
        ? 'The price can be at most \$20,000.'
        : null;
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    Navigator.pop(
      context,
      _FormResult.send(
        OfferDraft(
          serviceId: widget.service.id,
          serviceTitle: widget.service.title,
          specialistName: widget.service.specialistName,
          description: description,
          price: price!,
          deliveryDays: _delivery,
          revisions: _revisions,
          includes: [
            for (final choice in offerIncludeChoices)
              if (_includes.contains(choice)) choice,
          ],
          askRequirements: _askRequirements,
          expiresInDays: _expires ? _expiresIn : null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Dialog(
    key: const ValueKey('offer-form'),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 620, maxHeight: 760),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 12, 8),
            child: Row(
              children: [
                _ServiceBadge(service: widget.service, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.service.title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Custom offer for ${widget.client.name}',
                        style: const TextStyle(
                          color: ClicksoneColors.mutedText,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  key: const ValueKey('offer-change-service'),
                  onPressed: () =>
                      Navigator.pop(context, const _FormResult.back()),
                  child: const Text('Change service'),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(24, 18, 24, 18),
              children: [
                TextField(
                  key: const ValueKey('offer-description'),
                  controller: _description,
                  minLines: 4,
                  maxLines: 7,
                  maxLength: _maxDescription,
                  maxLengthEnforcement: MaxLengthEnforcement.enforced,
                  decoration: const InputDecoration(
                    labelText: 'Describe your offer',
                    hintText:
                        'What will the client get? E.g. 3 logo concepts in '
                        'purple tones, with a version without the tagline.',
                    alignLabelWithHint: true,
                    counterText: '',
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    '${_description.text.length}/$_maxDescription characters',
                    style: const TextStyle(
                      color: ClicksoneColors.mutedText,
                      fontSize: 12,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Set up a single payment offer',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                const Text(
                  'What the offer costs and includes.',
                  style: TextStyle(color: ClicksoneColors.mutedText),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 14,
                  runSpacing: 14,
                  crossAxisAlignment: WrapCrossAlignment.end,
                  children: [
                    SizedBox(
                      width: 150,
                      child: DropdownButtonFormField<int>(
                        isExpanded: true,
                        key: const ValueKey('offer-revisions'),
                        initialValue: _revisions,
                        decoration: const InputDecoration(
                          labelText: 'Revisions',
                        ),
                        items: [
                          for (var i = 0; i <= 10; i++)
                            DropdownMenuItem(value: i, child: Text('$i')),
                        ],
                        onChanged: (value) =>
                            setState(() => _revisions = value ?? 0),
                      ),
                    ),
                    SizedBox(
                      width: 160,
                      child: DropdownButtonFormField<int>(
                        isExpanded: true,
                        key: const ValueKey('offer-delivery'),
                        initialValue: _delivery,
                        decoration: const InputDecoration(
                          labelText: 'Delivery',
                        ),
                        items: [
                          for (final days in _deliveryChoices)
                            DropdownMenuItem(
                              value: days,
                              child: Text(
                                '$days ${days == 1 ? 'day' : 'days'}',
                              ),
                            ),
                        ],
                        onChanged: (value) =>
                            setState(() => _delivery = value ?? 3),
                      ),
                    ),
                    SizedBox(
                      width: 190,
                      child: TextField(
                        key: const ValueKey('offer-price'),
                        controller: _price,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(5),
                        ],
                        decoration: const InputDecoration(
                          labelText: 'Price',
                          prefixText: '\$ ',
                          hintText: '20000 max',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Checkbox(
                      key: const ValueKey('offer-expires'),
                      value: _expires,
                      onChanged: (value) =>
                          setState(() => _expires = value ?? false),
                    ),
                    const Expanded(child: Text('Offer expires in')),
                    SizedBox(
                      width: 160,
                      child: DropdownButtonFormField<int>(
                        isExpanded: true,
                        key: const ValueKey('offer-expires-days'),
                        initialValue: _expiresIn,
                        isDense: true,
                        items: [
                          for (final days in offerExpiryChoices)
                            DropdownMenuItem(
                              value: days,
                              child: Text(
                                '$days ${days == 1 ? 'day' : 'days'}',
                              ),
                            ),
                        ],
                        onChanged: _expires
                            ? (value) => setState(() => _expiresIn = value ?? 3)
                            : null,
                      ),
                    ),
                  ],
                ),
                CheckboxListTile(
                  key: const ValueKey('offer-requirements'),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: _askRequirements,
                  onChanged: (value) =>
                      setState(() => _askRequirements = value ?? false),
                  title: const Text('Ask the client for project details'),
                ),
                const Divider(height: 28),
                const Text(
                  'Offer includes',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                for (final choice in offerIncludeChoices)
                  CheckboxListTile(
                    key: ValueKey('offer-include-$choice'),
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: _includes.contains(choice),
                    onChanged: (value) => setState(
                      () => value == true
                          ? _includes.add(choice)
                          : _includes.remove(choice),
                    ),
                    title: Text(choice),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
            child: Row(
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _error == null
                      ? const SizedBox.shrink()
                      : Text(
                          _error!,
                          key: const ValueKey('offer-error'),
                          textAlign: TextAlign.right,
                          style: const TextStyle(color: Color(0xFFD64545)),
                        ),
                ),
                const SizedBox(width: 12),
                FilledButton.icon(
                  key: const ValueKey('offer-send'),
                  onPressed: _send,
                  icon: const Icon(Icons.send, size: 18),
                  label: const Text('Send offer'),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
