part of 'incident_screens.dart';

/// Issue #276 (V6 M44n): the home link to incidents near the officer's society.
class NearbyIncidentsLink extends StatelessWidget {
  const NearbyIncidentsLink({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: _Card(
      padding: 4,
      child: ListTile(
        leading: const Icon(Icons.volunteer_activism_outlined),
        title: const Text(
          'Incidents Near You',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: const Text(
          'See active incidents in your district and offer help.',
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const NearbyIncidentsScreen(),
          ),
        ),
      ),
    ),
  );
}

/// V6 M44n: active incidents in the officer's district. Nearby means the
/// same district (the client's choice), so no distance is shown.
class NearbyIncidentsScreen extends StatefulWidget {
  const NearbyIncidentsScreen({super.key});

  @override
  State<NearbyIncidentsScreen> createState() => _NearbyIncidentsScreenState();
}

class _NearbyIncidentsScreenState extends State<NearbyIncidentsScreen> {
  NearbyList? _list;
  IncidentException? _error;
  int _loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (!mounted) return;
    final generation = ++_loadGeneration;
    setState(() => _error = null);
    try {
      final list = await DemoScope.read(context).nearbyHelp.nearby();
      if (mounted && generation == _loadGeneration) {
        setState(() => _list = list);
      }
    } on IncidentException catch (error) {
      if (mounted && generation == _loadGeneration) {
        setState(() {
          _list = null;
          _error = error;
        });
      }
    }
  }

  Future<void> _help(NearbyIncident row) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => HowCanIHelpScreen(incidentId: row.incident.id),
      ),
    );
    if (mounted) unawaited(_load());
  }

  @override
  Widget build(BuildContext context) {
    final list = _list;
    final error = _error;
    final Widget body;
    if (error != null) {
      body = error.status == 404
          ? StateMessage(
              icon: Icons.home_work_outlined,
              tone: StateTone.noAccess,
              title: 'No Society Yet',
              message: error.message,
            )
          : StateMessage(
              icon: error.offline
                  ? Icons.cloud_off_outlined
                  : Icons.error_outline,
              tone: error.offline ? StateTone.offline : StateTone.error,
              isAlert: true,
              title: error.offline
                  ? 'You’re Offline'
                  : 'Could Not Load Nearby Incidents',
              message: error.message,
              primaryLabel: context.l10n.commonTryAgain,
              onPrimary: _load,
            );
    } else if (list == null) {
      body = const Center(child: CircularProgressIndicator());
    } else if (list.incidents.isEmpty) {
      body = StateMessage(
        icon: Icons.verified_outlined,
        tone: StateTone.success,
        title: 'No Active Incidents Near You',
        message:
            'Active incidents in ${list.society.districtName} will show here.',
        primaryLabel: 'Refresh',
        onPrimary: _load,
      );
    } else {
      body = RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const _SampleLabel(),
            Text(
              'Active incidents in ${list.society.districtName}, the district of ${list.society.name}.',
              style: const TextStyle(color: AppColors.muted, fontSize: 13),
            ),
            for (final row in list.incidents) ...[
              const SizedBox(height: 12),
              _NearbyCard(
                row: row,
                onHelp: () => _help(row),
                onOpen: () => openIncident(context, row.incident.id),
              ),
            ],
          ],
        ),
      );
    }
    return Scaffold(
      appBar: _TitledBar(
        title: 'Incidents Near You',
        subtitle: list?.society.name,
      ),
      body: body,
    );
  }
}

class _NearbyCard extends StatelessWidget {
  const _NearbyCard({
    required this.row,
    required this.onHelp,
    required this.onOpen,
  });
  final NearbyIncident row;
  final VoidCallback onHelp;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final incident = row.incident;
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${incident.reference} · ${incidentTypeLabels[incident.type] ?? incident.type}',
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.danger,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            incident.title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          _LocationLine(
            location: row.location,
            hasCoordinates: row.hasCoordinates,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              StatusBadge(
                label: row.requestedItems == 0
                    ? 'No HQ requests yet'
                    : row.requestedItems == 1
                    ? 'HQ asked for 1 item'
                    : 'HQ asked for ${row.requestedItems} items',
                tone: row.requestedItems == 0
                    ? StatusBadge.amber
                    : StatusBadge.amber,
              ),
              if (row.yourOffers > 0)
                StatusBadge(
                  label: row.yourOffers == 1
                      ? 'You offered help'
                      : 'You offered help ${row.yourOffers} times',
                  tone: StatusBadge.green,
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (row.concernsYourSociety) ...[
            const Text(
              'This incident was reported for your society. Send assessments from the incident.',
              style: TextStyle(color: AppColors.muted, fontSize: 13),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: onOpen,
              child: const Text('Open Incident'),
            ),
          ] else
            FilledButton.icon(
              onPressed: onHelp,
              icon: const Icon(Icons.volunteer_activism_outlined, size: 18),
              label: const Text('How Can I Help?'),
            ),
        ],
      ),
    );
  }
}

class _LocationLine extends StatelessWidget {
  const _LocationLine({required this.location, required this.hasCoordinates});
  final String location;
  final bool hasCoordinates;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(
        hasCoordinates ? Icons.place_outlined : Icons.location_off_outlined,
        size: 16,
        color: AppColors.muted,
      ),
      const SizedBox(width: 6),
      Expanded(
        child: Text(
          hasCoordinates
              ? location
              : '${location.isEmpty ? 'No location given' : location} · Not pinned on the map',
          style: const TextStyle(color: AppColors.inkBody, fontSize: 13),
        ),
      ),
    ],
  );
}

/// V6 M44h: what HQ asked for, the affected society's contact, and offers.
class HowCanIHelpScreen extends StatefulWidget {
  const HowCanIHelpScreen({super.key, required this.incidentId});
  final String incidentId;

  @override
  State<HowCanIHelpScreen> createState() => _HowCanIHelpScreenState();
}

class _HowCanIHelpScreenState extends State<HowCanIHelpScreen> {
  HelpView? _view;
  IncidentException? _error;
  int _loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (!mounted) return;
    final generation = ++_loadGeneration;
    setState(() => _error = null);
    try {
      final view = await DemoScope.read(context).nearbyHelp
          .help(widget.incidentId);
      if (mounted && generation == _loadGeneration) {
        setState(() => _view = view);
      }
    } on IncidentException catch (error) {
      if (mounted && generation == _loadGeneration) {
        setState(() {
          _view = null;
          _error = error;
        });
      }
    }
  }

  Future<void> _offer({RequestedItem? request}) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) =>
            OfferHelpScreen(incidentId: widget.incidentId, request: request),
      ),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final view = _view;
    final error = _error;
    if (view == null) {
      return Scaffold(
        appBar: const _TitledBar(title: 'How Can I Help?'),
        body: error == null
            ? const Center(child: CircularProgressIndicator())
            : StateMessage(
                icon: error.offline
                    ? Icons.cloud_off_outlined
                    : Icons.error_outline,
                tone: error.offline ? StateTone.offline : StateTone.error,
                isAlert: true,
                title: error.status == 404
                    ? 'Incident Not Available'
                    : 'Could Not Load This Incident',
                message: error.status == 404
                    ? 'This incident is outside your district, or it no longer exists.'
                    : error.message,
                primaryLabel: error.status == 404
                    ? null
                    : context.l10n.commonTryAgain,
                onPrimary: error.status == 404 ? null : _load,
              ),
      );
    }
    return Scaffold(
      appBar: _TitledBar(
        title: 'How Can I Help?',
        subtitle: view.incident.reference,
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            _IncidentStrip(view.incident),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _SampleLabel(),
                  if (!view.canOffer)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: NoticeBanner(
                        icon: Icons.lock_outline,
                        tone: NoticeTone.info,
                        title: 'This Incident Is Closed',
                        message: 'It no longer takes offers of help. What you offered is kept below.',
                      ),
                    ),
                  _LocationLine(
                    location: view.location,
                    hasCoordinates: view.hasCoordinates,
                  ),
                  _SectionLabel('Contact'.toUpperCase()),
                  _ContactCard(contact: view.contact),
                  _SectionLabel('Requested by HQ'.toUpperCase()),
                  if (view.requested.isEmpty)
                    const _Card(
                      child: Text(
                        'HQ has not asked for anything yet. You can still offer help, and HQ will see it.',
                        style: TextStyle(color: AppColors.inkBody),
                      ),
                    )
                  else
                    _Card(
                      padding: 4,
                      child: Column(
                        children: [
                          for (final (i, item) in view.requested.indexed) ...[
                            if (i > 0) const Divider(height: 1),
                            _RequestRow(
                              item: item,
                              onOffer: view.canOffer
                                  ? () => _offer(request: item)
                                  : null,
                            ),
                          ],
                        ],
                      ),
                    ),
                  if (view.canOffer) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () => _offer(),
                      icon: const Icon(Icons.add, size: 18),
                      label: Text(
                        view.requested.isEmpty
                            ? 'Offer Help'
                            : 'Offer Something Else',
                      ),
                    ),
                  ],
                  if (view.yourOffers.isNotEmpty) ...[
                    _SectionLabel('Your offers'.toUpperCase()),
                    _Card(
                      padding: 4,
                      child: Column(
                        children: [
                          for (final (i, offer) in view.yourOffers.indexed) ...[
                            if (i > 0) const Divider(height: 1),
                            _OfferRow(offer: offer),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ContactCard extends StatelessWidget {
  const _ContactCard({required this.contact});
  final AffectedContact? contact;

  Future<void> _call(BuildContext context, String phone) async {
    final uri = Uri(scheme: 'tel', path: phone.replaceAll(' ', ''));
    var opened = false;
    try {
      opened = await launchUrl(uri);
    } on Exception {
      opened = false;
    }
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Call $phone from your phone.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final contact = this.contact;
    if (contact == null) {
      return const _Card(
        child: Text(
          'The affected society has not shared a contact number. Contact your District Manager.',
          style: TextStyle(color: AppColors.inkBody),
        ),
      );
    }
    final who = [
      contact.name,
      contact.position,
    ].whereType<String>().where((s) => s.trim().isNotEmpty).join(' · ');
    return _Card(
      padding: 4,
      child: ListTile(
        leading: const Icon(Icons.call_outlined),
        title: Text(
          contact.society.name,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text([if (who.isNotEmpty) who, contact.phone].join('\n')),
        isThreeLine: who.isNotEmpty,
        trailing: IconButton(
          tooltip: 'Call ${contact.phone}',
          icon: const Icon(Icons.phone_forwarded_outlined),
          onPressed: () => _call(context, contact.phone),
        ),
      ),
    );
  }
}

String _amount(int? quantity, String unit) => quantity == null
    ? ''
    : unit.trim().isEmpty
    ? '$quantity'
    : '$quantity ${unit.trim()}';

class _RequestRow extends StatelessWidget {
  const _RequestRow({required this.item, required this.onOffer});
  final RequestedItem item;
  final VoidCallback? onOffer;

  @override
  Widget build(BuildContext context) {
    final amount = _amount(item.quantity > 0 ? item.quantity : null, item.unit);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(_needIcon(item.need), size: 20, color: AppColors.forest),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      [
                        needLabels[item.need] ?? item.need,
                        if (amount.isNotEmpty) amount,
                        if (item.forSociety != null)
                          'for ${item.forSociety!.name}',
                      ].join(' · '),
                      style: const TextStyle(
                        color: AppColors.inkBody,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (item.assignedToYourSociety)
                const StatusBadge(
                  label: 'HQ asked your society',
                  tone: StatusBadge.blue,
                ),
              if (onOffer != null)
                TextButton(onPressed: onOffer, child: const Text('Offer This')),
            ],
          ),
        ],
      ),
    );
  }
}

class _OfferRow extends StatelessWidget {
  const _OfferRow({required this.offer});
  final HelpOffer offer;

  @override
  Widget build(BuildContext context) {
    final amount = _amount(offer.quantity, offer.unit);
    return ListTile(
      leading: Icon(_needIcon(offer.need), color: AppColors.forest),
      title: Text(
        offer.requestTitle ?? needLabels[offer.need] ?? offer.need,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            [
              if (amount.isNotEmpty) amount,
              offer.requestId == null
                  ? 'General offer'
                  : 'Answers HQ’s request',
            ].join(' · '),
          ),
          if (offer.note.isNotEmpty) Text(offer.note),
          const SizedBox(height: 6),
          // Kept apart from help HQ assigned: this is the society's own offer.
          const StatusBadge(
            label: 'Offered by your society',
            tone: StatusBadge.green,
          ),
        ],
      ),
    );
  }
}

/// The offer form. A request fixes the kind of help and its unit; a general
/// offer chooses them. The same id is sent on every retry, so an offer whose
/// answer was lost is not counted twice.
class OfferHelpScreen extends StatefulWidget {
  const OfferHelpScreen({super.key, required this.incidentId, this.request});
  final String incidentId;
  final RequestedItem? request;

  @override
  State<OfferHelpScreen> createState() => _OfferHelpScreenState();
}

class _OfferHelpScreenState extends State<OfferHelpScreen> {
  HelpOfferInput? _pending;
  final _quantity = TextEditingController();
  final _unit = TextEditingController();
  final _note = TextEditingController();
  String? _need;
  bool _sending = false;
  String? _error;
  String? _needError;
  String? _quantityError;

  @override
  void dispose() {
    _quantity.dispose();
    _unit.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final request = widget.request;
    if (request == null && _need == null) {
      setState(() => _needError = 'Choose what kind of help you offer.');
      return;
    }
    final quantityText = _quantity.text.trim();
    final quantity = int.tryParse(quantityText, radix: 10);
    if (quantityText.isNotEmpty &&
        (!RegExp(r'^[0-9]+$').hasMatch(quantityText) ||
            quantity == null ||
            quantity < 1 ||
            quantity > _maxIncidentCount)) {
      setState(
        () => _quantityError = 'Enter a whole number from 1 to 1,000,000.',
      );
      return;
    }
    final input =
        _pending ??
        HelpOfferInput(
          clientMutationId: newClientMutationId(),
          requestId: request?.id,
          need: request == null ? _need : null,
          quantity: quantity,
          unit: request == null ? _unit.text : null,
          note: _note.text,
        );
    setState(() {
      _pending = input;
      _sending = true;
      _error = null;
      _needError = null;
      _quantityError = null;
    });
    try {
      final offer = await DemoScope.read(context).nearbyHelp
          .offer(widget.incidentId, input);
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(builder: (_) => OfferSentScreen(offer: offer)),
      );
      if (mounted) Navigator.of(context).pop();
    } on IncidentException catch (error) {
      if (mounted) {
        setState(() {
          _sending = false;
          final status = error.status;
          if (!error.offline &&
              status != null &&
              status >= 400 &&
              status < 500 &&
              status != 408) {
            _pending = null;
          }
          _error = error.offline
              ? 'You’re offline or the server did not answer. Retry to confirm this offer.'
              : error.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final request = widget.request;
    final canEdit = _pending == null;
    return Scaffold(
      appBar: _TitledBar(
        title: 'Offer Help',
        subtitle: request?.title ?? 'General offer',
        close: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (request != null)
            _Card(
              child: Text(
                [
                  'HQ asked for ${needLabels[request.need]?.toLowerCase() ?? request.need}',
                  if (request.quantity > 0)
                    _amount(request.quantity, request.unit),
                ].join(': '),
              ),
            )
          else ...[
            const Text(
              'What kind of help?',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final need in needLabels.keys)
                  ChoiceChip(
                    label: Text(needLabels[need]!),
                    selected: _need == need,
                    onSelected: !canEdit
                        ? null
                        : (_) => setState(() {
                            _need = need;
                            _needError = null;
                          }),
                  ),
              ],
            ),
            if (_needError != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  _needError!,
                  style: const TextStyle(color: AppColors.danger),
                ),
              ),
          ],
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  controller: _quantity,
                  enabled: canEdit,
                  keyboardType: TextInputType.number,
                  onChanged: (_) {
                    if (_quantityError != null) {
                      setState(() => _quantityError = null);
                    }
                  },
                  decoration: InputDecoration(
                    labelText: 'How many? (optional)',
                    errorText: _quantityError,
                    errorMaxLines: 2,
                    suffixText: request?.unit,
                  ),
                ),
              ),
              if (request == null) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _unit,
                    enabled: canEdit,
                    maxLength: 30,
                    decoration: const InputDecoration(
                      labelText: 'Unit (optional)',
                      hintText: 'packs, people',
                      counterText: '',
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _note,
            enabled: canEdit,
            maxLength: 1000,
            minLines: 2,
            maxLines: 5,
            decoration: const InputDecoration(
              labelText: 'Note (optional)',
              hintText: 'When and how you can bring it',
            ),
          ),
          const Text(
            'Your offer counts straight away. HQ and your District Manager are told.',
            style: TextStyle(color: AppColors.muted, fontSize: 13),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: NoticeBanner(
                icon: Icons.error_outline,
                tone: NoticeTone.error,
                title: canEdit ? 'Offer Not Sent' : 'Offer Not Confirmed',
                message: _error,
              ),
            ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _sending ? null : _send,
            child: Text(
              _sending
                  ? 'Sending…'
                  : canEdit
                  ? 'Send Offer'
                  : 'Retry Offer',
            ),
          ),
        ],
      ),
    );
  }
}

/// The confirmation after an offer is sent.
class OfferSentScreen extends StatelessWidget {
  const OfferSentScreen({super.key, required this.offer});
  final HelpOffer offer;

  @override
  Widget build(BuildContext context) {
    final amount = _amount(offer.quantity, offer.unit);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(
                Icons.check_circle_outline,
                size: 64,
                color: AppColors.leaf,
              ),
              const SizedBox(height: 16),
              Semantics(
                header: true,
                child: const Text(
                  'Offer Sent',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                [
                  offer.requestTitle ?? needLabels[offer.need] ?? offer.need,
                  if (amount.isNotEmpty) amount,
                ].join(' · '),
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              const Text(
                'It counts straight away as help offered by your society, shown apart from help HQ assigns. HQ and your District Manager have been told.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.inkBody),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Done'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
