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
        title: Text(
          context.l10n.nbTitle,
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(context.l10n.nbLinkSubtitle),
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
              title: context.l10n.nbNoSociety,
              message: context.l10n.apiError(
                error.message,
                status: error.status,
                offline: error.offline,
              ),
            )
          : StateMessage(
              icon: error.offline
                  ? Icons.cloud_off_outlined
                  : Icons.error_outline,
              tone: error.offline ? StateTone.offline : StateTone.error,
              isAlert: true,
              title: error.offline
                  ? context.l10n.nbOffline
                  : context.l10n.nbLoadFailed,
              message: context.l10n.apiError(
                error.message,
                status: error.status,
                offline: error.offline,
              ),
              primaryLabel: context.l10n.commonTryAgain,
              onPrimary: _load,
            );
    } else if (list == null) {
      body = const Center(child: CircularProgressIndicator());
    } else if (list.incidents.isEmpty) {
      body = StateMessage(
        icon: Icons.verified_outlined,
        tone: StateTone.success,
        title: context.l10n.nbNoneTitle,
        message: context.l10n.nbNoneBody(list.society.districtName),
        primaryLabel: context.l10n.nbRefresh,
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
              context.l10n.nbScope(
                list.society.districtName,
                list.society.name,
              ),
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
        title: context.l10n.nbTitle,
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
            '${incident.reference} · ${context.l10n.incidentTypeLabel(incident.type)}',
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
                    ? context.l10n.nbNoRequests
                    : row.requestedItems == 1
                    ? context.l10n.nbAskedItems(1)
                    : context.l10n.nbAskedItems(row.requestedItems),
                tone: row.requestedItems == 0
                    ? StatusBadge.amber
                    : StatusBadge.amber,
              ),
              if (row.yourOffers > 0)
                StatusBadge(
                  label: row.yourOffers == 1
                      ? context.l10n.nbOfferedTimes(1)
                      : context.l10n.nbOfferedTimes(row.yourOffers),
                  tone: StatusBadge.green,
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (row.concernsYourSociety) ...[
            Text(
              context.l10n.nbYourIncident,
              style: TextStyle(color: AppColors.muted, fontSize: 13),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: onOpen,
              child: Text(context.l10n.nbOpenIncident),
            ),
          ] else
            FilledButton.icon(
              onPressed: onHelp,
              icon: const Icon(Icons.volunteer_activism_outlined, size: 18),
              label: Text(context.l10n.nbHowCanIHelp),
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
              : context.l10n.nbNotPinned(
                  location.isEmpty ? context.l10n.nbNoLocation : location,
                ),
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
        appBar: _TitledBar(title: context.l10n.nbHowCanIHelp),
        body: error == null
            ? const Center(child: CircularProgressIndicator())
            : StateMessage(
                icon: error.offline
                    ? Icons.cloud_off_outlined
                    : Icons.error_outline,
                tone: error.offline ? StateTone.offline : StateTone.error,
                isAlert: true,
                title: error.status == 404
                    ? context.l10n.nbNotAvailable
                    : context.l10n.nbIncidentLoadFailed,
                message: error.status == 404
                    ? context.l10n.nbOutsideDistrict
                    : context.l10n.apiError(
                        error.message,
                        status: error.status,
                        offline: error.offline,
                      ),
                primaryLabel: error.status == 404
                    ? null
                    : context.l10n.commonTryAgain,
                onPrimary: error.status == 404 ? null : _load,
              ),
      );
    }
    return Scaffold(
      appBar: _TitledBar(
        title: context.l10n.nbHowCanIHelp,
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
                    Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: NoticeBanner(
                        icon: Icons.lock_outline,
                        tone: NoticeTone.info,
                        title: context.l10n.nbClosedTitle,
                        message: context.l10n.nbClosedBody,
                      ),
                    ),
                  _LocationLine(
                    location: view.location,
                    hasCoordinates: view.hasCoordinates,
                  ),
                  _SectionLabel(context.l10n.nbContact),
                  _ContactCard(contact: view.contact),
                  _SectionLabel(context.l10n.nbRequestedByHq),
                  if (view.requested.isEmpty)
                    _Card(
                      child: Text(
                        context.l10n.nbNothingRequested,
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
                            ? context.l10n.nbOfferHelp
                            : context.l10n.nbOfferElse,
                      ),
                    ),
                  ],
                  if (view.yourOffers.isNotEmpty) ...[
                    _SectionLabel(context.l10n.nbYourOffers),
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.officerCallFailed(phone))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final contact = this.contact;
    if (contact == null) {
      return _Card(
        child: Text(
          context.l10n.nbNoContact,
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
          tooltip: context.l10n.officerCallSpc(contact.phone),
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
                        context.l10n.needLabel(item.need),
                        if (amount.isNotEmpty) amount,
                        if (item.forSociety != null)
                          context.l10n.nbForSociety(item.forSociety!.name),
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
                StatusBadge(
                  label: context.l10n.nbHqAskedYou,
                  tone: StatusBadge.blue,
                ),
              if (onOffer != null)
                TextButton(
                  onPressed: onOffer,
                  child: Text(context.l10n.nbOfferThis),
                ),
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
        offer.requestTitle ?? context.l10n.needLabel(offer.need),
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            [
              if (amount.isNotEmpty) amount,
              offer.requestId == null
                  ? context.l10n.nbGeneralOffer
                  : context.l10n.nbAnswersRequest,
            ].join(' · '),
          ),
          if (offer.note.isNotEmpty) Text(offer.note),
          const SizedBox(height: 6),
          // Kept apart from help HQ assigned: this is the society's own offer.
          StatusBadge(
            label: context.l10n.nbOfferedByYou,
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
      setState(() => _needError = context.l10n.nbChooseKind);
      return;
    }
    final quantityText = _quantity.text.trim();
    final quantity = int.tryParse(quantityText, radix: 10);
    if (quantityText.isNotEmpty &&
        (!RegExp(r'^[0-9]+$').hasMatch(quantityText) ||
            quantity == null ||
            quantity < 1 ||
            quantity > _maxIncidentCount)) {
      setState(() => _quantityError = context.l10n.nbQuantityError);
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
              ? context.l10n.nbOfflineRetry
              : context.l10n.apiError(
                  error.message,
                  status: error.status,
                  offline: error.offline,
                );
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
        title: context.l10n.nbOfferHelp,
        subtitle: request?.title ?? context.l10n.nbGeneralOfferTitle,
        close: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (request != null)
            _Card(
              child: Text(
                [
                  context.l10n.nbHqAskedFor(
                    context.l10n.localeName == 'en'
                        ? context.l10n.needLabel(request.need).toLowerCase()
                        : context.l10n.needLabel(request.need),
                  ),
                  if (request.quantity > 0)
                    _amount(request.quantity, request.unit),
                ].join(': '),
              ),
            )
          else ...[
            Text(
              context.l10n.nbWhatKind,
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final need in needCodes)
                  ChoiceChip(
                    label: Text(context.l10n.needLabel(need)),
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
                    labelText: context.l10n.nbHowMany,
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
                    decoration: InputDecoration(
                      labelText: context.l10n.nbUnit,
                      hintText: context.l10n.nbUnitHint,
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
            decoration: InputDecoration(
              labelText: context.l10n.incNoteOptional,
              hintText: context.l10n.nbNoteHint,
            ),
          ),
          Text(
            context.l10n.nbCountsNow,
            style: TextStyle(color: AppColors.muted, fontSize: 13),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: NoticeBanner(
                icon: Icons.error_outline,
                tone: NoticeTone.error,
                title: canEdit
                    ? context.l10n.nbNotSent
                    : context.l10n.nbNotConfirmed,
                message: _error,
              ),
            ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _sending ? null : _send,
            child: Text(
              _sending
                  ? context.l10n.incSending
                  : canEdit
                  ? context.l10n.nbSendOffer
                  : context.l10n.nbRetryOffer,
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
                child: Text(
                  context.l10n.nbOfferSent,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                [
                  offer.requestTitle ?? context.l10n.needLabel(offer.need),
                  if (amount.isNotEmpty) amount,
                ].join(' · '),
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              Text(
                context.l10n.nbOfferSentBody,
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.inkBody),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(context.l10n.incidentDone),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
