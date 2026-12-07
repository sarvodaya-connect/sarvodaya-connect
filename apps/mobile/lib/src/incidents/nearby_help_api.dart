import '../auth/api_auth_service.dart';
import '../auth/auth_service.dart';
import 'incident_api.dart';

/// Issue #276 (V6 M44n, M44h): active incidents near a Society Officer's
/// society, and help offered without waiting for HQ. Mirrors
/// `EmergencyNearbyList`, `EmergencyHelpView` and `EmergencyHelpOffer` in
/// packages/api-contracts/src/emergency.ts. Nearby means the society's own
/// district (the client's choice); the API checks every rule again.
class NearbyIncident {
  const NearbyIncident({
    required this.incident,
    required this.location,
    required this.hasCoordinates,
    required this.concernsYourSociety,
    required this.requestedItems,
    required this.yourOffers,
  });

  factory NearbyIncident.fromJson(Map<String, dynamic> json) => NearbyIncident(
    incident: IncidentSummary.fromJson(
      json['incident'] as Map<String, dynamic>,
    ),
    location: json['location'] as String? ?? '',
    hasCoordinates: json['hasCoordinates'] == true,
    concernsYourSociety: json['concernsYourSociety'] == true,
    requestedItems: (json['requestedItems'] as num?)?.toInt() ?? 0,
    yourOffers: (json['yourOffers'] as num?)?.toInt() ?? 0,
  );

  final IncidentSummary incident;
  final String location;
  final bool hasCoordinates;

  /// Reported for the officer's own society: there they assess, not offer.
  final bool concernsYourSociety;
  final int requestedItems;
  final int yourOffers;
}

class NearbyList {
  const NearbyList({required this.society, required this.incidents});

  factory NearbyList.fromJson(Map<String, dynamic> json) => NearbyList(
    society: SocietyRef.fromJson(json['society'] as Map<String, dynamic>),
    incidents: [
      for (final row in json['data'] as List? ?? const [])
        NearbyIncident.fromJson(row as Map<String, dynamic>),
    ],
  );

  final SocietyRef society;
  final List<NearbyIncident> incidents;
}

/// Something HQ asked for, which any nearby society may answer.
class RequestedItem {
  const RequestedItem({
    required this.id,
    required this.need,
    required this.title,
    required this.quantity,
    required this.unit,
    this.description = '',
    this.dueAt,
    this.forSociety,
    this.assignedToYourSociety = false,
  });

  factory RequestedItem.fromJson(Map<String, dynamic> json) {
    final society = json['forSociety'] as Map<String, dynamic>?;
    final due = json['dueAt'] as String?;
    return RequestedItem(
      id: json['id'] as String,
      need: json['need'] as String,
      title: json['title'] as String,
      description: json['description'] as String? ?? '',
      quantity: (json['quantity'] as num?)?.toInt() ?? 0,
      unit: json['unit'] as String? ?? '',
      dueAt: due == null ? null : DateTime.parse(due),
      forSociety: society == null ? null : SocietyRef.fromJson(society),
      assignedToYourSociety: json['assignedToYourSociety'] == true,
    );
  }

  final String id;
  final String need;
  final String title;
  final String description;
  final int quantity;
  final String unit;
  final DateTime? dueAt;
  final SocietyRef? forSociety;

  /// HQ already asked this society to help with it.
  final bool assignedToYourSociety;
}

/// The affected society's contact, shared with helping societies.
class AffectedContact {
  const AffectedContact({
    required this.society,
    required this.phone,
    this.name,
    this.position,
  });

  factory AffectedContact.fromJson(Map<String, dynamic> json) =>
      AffectedContact(
        society: SocietyRef.fromJson(json['society'] as Map<String, dynamic>),
        name: json['name'] as String?,
        position: json['position'] as String?,
        phone: json['phone'] as String,
      );

  final SocietyRef society;
  final String? name;
  final String? position;
  final String phone;
}

/// Help a society offered on its own. It counts as soon as it is made.
class HelpOffer {
  const HelpOffer({
    required this.id,
    required this.need,
    required this.offeredAt,
    this.quantity,
    this.unit = '',
    this.note = '',
    this.requestId,
    this.requestTitle,
    this.offeredBy,
  });

  factory HelpOffer.fromJson(Map<String, dynamic> json) => HelpOffer(
    id: json['id'] as String,
    need: json['need'] as String,
    quantity: (json['quantity'] as num?)?.toInt(),
    unit: json['unit'] as String? ?? '',
    note: json['note'] as String? ?? '',
    requestId: json['requestId'] as String?,
    requestTitle: json['requestTitle'] as String?,
    offeredBy: (json['offeredBy'] as Map<String, dynamic>?)?['name'] as String?,
    offeredAt: DateTime.parse(json['offeredAt'] as String),
  );

  final String id;
  final String need;
  final int? quantity;
  final String unit;
  final String note;
  final String? requestId;
  final String? requestTitle;
  final String? offeredBy;
  final DateTime offeredAt;
}

/// "How can I help?" for one incident.
class HelpView {
  const HelpView({
    required this.incident,
    required this.location,
    required this.hasCoordinates,
    required this.canOffer,
    required this.requested,
    required this.yourOffers,
    this.contact,
  });

  factory HelpView.fromJson(Map<String, dynamic> json) {
    final contact = json['contact'] as Map<String, dynamic>?;
    return HelpView(
      incident: IncidentSummary.fromJson(
        json['incident'] as Map<String, dynamic>,
      ),
      location: json['location'] as String? ?? '',
      hasCoordinates: json['hasCoordinates'] == true,
      canOffer: json['canOffer'] == true,
      requested: [
        for (final row in json['requested'] as List? ?? const [])
          RequestedItem.fromJson(row as Map<String, dynamic>),
      ],
      contact: contact == null ? null : AffectedContact.fromJson(contact),
      yourOffers: [
        for (final row in json['yourOffers'] as List? ?? const [])
          HelpOffer.fromJson(row as Map<String, dynamic>),
      ],
    );
  }

  final IncidentSummary incident;
  final String location;
  final bool hasCoordinates;

  /// False once the incident is closed.
  final bool canOffer;
  final List<RequestedItem> requested;
  final AffectedContact? contact;
  final List<HelpOffer> yourOffers;
}

/// What the officer offers. [requestId] answers an HQ request; without it
/// the offer is general and [need] says what kind of help it is.
class HelpOfferInput {
  const HelpOfferInput({
    required this.clientMutationId,
    this.requestId,
    this.need,
    this.quantity,
    this.unit,
    this.note,
  });

  /// Made once per offer, so a retry after a lost answer is not counted twice.
  final String clientMutationId;
  final String? requestId;
  final String? need;
  final int? quantity;
  final String? unit;
  final String? note;

  Map<String, dynamic> toJson() => {
    'clientMutationId': clientMutationId,
    'requestId': ?requestId,
    'need': ?need,
    'quantity': ?quantity,
    if (unit?.trim().isNotEmpty == true) 'unit': unit!.trim(),
    if (note?.trim().isNotEmpty == true) 'note': note!.trim(),
  };
}

abstract interface class NearbyHelpApi {
  Future<NearbyList> nearby();
  Future<HelpView> help(String incidentId);
  Future<HelpOffer> offer(String incidentId, HelpOfferInput input);
}

class HttpNearbyHelpApi implements NearbyHelpApi {
  HttpNearbyHelpApi(this._api, this._accountId);
  final IdentityApi _api;
  final String? Function() _accountId;

  Future<dynamic> _call(
    String path, {
    String method = 'GET',
    Map<String, dynamic>? body,
  }) async {
    final account = _accountId();
    bool stillSignedIn() => account != null && _accountId() == account;
    try {
      final result = await _api.request(
        path,
        method: method,
        body: body,
        stillSignedIn: stillSignedIn,
      );
      if (!stillSignedIn()) {
        throw const IdentityError(401, 'Sign in to continue.');
      }
      return result;
    } on IdentityError catch (error) {
      throw IncidentException(error.message, status: error.status);
    } on AuthNetworkException {
      throw const IncidentException(
        "You're offline or the server did not answer.",
        offline: true,
      );
    } on AuthServiceException {
      throw const IncidentException(
        'Something went wrong on the server. Try again.',
        status: 500,
      );
    }
  }

  @override
  Future<NearbyList> nearby() async => NearbyList.fromJson(
    await _call('/emergencies/nearby') as Map<String, dynamic>,
  );

  @override
  Future<HelpView> help(String incidentId) async => HelpView.fromJson(
    await _call('/emergencies/incidents/$incidentId/help')
        as Map<String, dynamic>,
  );

  @override
  Future<HelpOffer> offer(String incidentId, HelpOfferInput input) async =>
      HelpOffer.fromJson(
        await _call(
          '/emergencies/incidents/$incidentId/offers',
          method: 'POST',
          body: input.toJson(),
        ) as Map<String, dynamic>,
      );
}

/// Demonstration data: fictional incidents in the sample district. Offers
/// are kept in memory for the session, so the confirmation can be shown.
class DemoNearbyHelpApi implements NearbyHelpApi {
  DemoNearbyHelpApi({required this.clock, required this.isOnline});

  final DateTime Function() clock;
  final bool Function() isOnline;
  final _offers = <String, List<HelpOffer>>{};
  final _seen = <String, HelpOffer>{};

  static const _society = SocietyRef(
    id: 'society-demo-helper',
    name: 'Sample Helper Society',
    code: 'S-DEMO-02',
    districtName: 'Sample North',
  );
  static const _affected = SocietyRef(
    id: 'society-demo',
    name: 'Sample Village Society',
    code: 'S-DEMO-01',
    districtName: 'Sample North',
  );

  IncidentSummary _incident(String id, String title, {required int hours}) =>
      IncidentSummary(
        id: id,
        reference: id == 'incident-demo' ? 'INC-2026-09' : 'INC-2026-10',
        title: title,
        type: id == 'incident-demo' ? 'FLOOD' : 'LANDSLIDE',
        isClosed: false,
        areaNames: const ['Sample North'],
        reportingSociety: _affected,
        openedByName: 'N. Sample',
        openedByRole: 'SOCIETY_OFFICER',
        openedAt: clock().subtract(Duration(hours: hours)),
        societiesInArea: 151,
        assessed: 96,
      );

  late final Map<String, ({IncidentSummary incident, bool pinned})> _rows = {
    'incident-demo': (
      incident: _incident(
        'incident-demo',
        'Floods — Sample District',
        hours: 26,
      ),
      pinned: true,
    ),
    'incident-demo-slip': (
      incident: _incident(
        'incident-demo-slip',
        'Landslide — Sample Hills',
        hours: 5,
      ),
      pinned: false,
    ),
  };

  List<RequestedItem> _requested(String id) => id == 'incident-demo'
      ? [
          RequestedItem(
            id: 'action-water',
            need: 'DRINKING_WATER',
            title: 'Drinking water',
            quantity: 200,
            unit: 'L',
            forSociety: _affected,
            dueAt: clock().add(const Duration(days: 1)),
          ),
          const RequestedItem(
            id: 'action-rations',
            need: 'DRY_RATIONS',
            title: 'Dry-ration packs',
            quantity: 60,
            unit: 'packs',
            forSociety: _affected,
          ),
        ]
      : const [];

  void _requireOnline() {
    if (!isOnline()) {
      throw const IncidentException(
        'You’re offline. Try again when connected.',
        offline: true,
      );
    }
  }

  @override
  Future<NearbyList> nearby() async {
    _requireOnline();
    return NearbyList(
      society: _society,
      incidents: [
        for (final row in _rows.values)
          NearbyIncident(
            incident: row.incident,
            location: row.pinned ? 'Canal Road, Sample North' : 'Sample Hills',
            hasCoordinates: row.pinned,
            concernsYourSociety: false,
            requestedItems: _requested(row.incident.id).length,
            yourOffers: _offers[row.incident.id]?.length ?? 0,
          ),
      ],
    );
  }

  @override
  Future<HelpView> help(String incidentId) async {
    _requireOnline();
    final row = _rows[incidentId];
    if (row == null) throw const IncidentException('Incident not found');
    return HelpView(
      incident: row.incident,
      location: row.pinned ? 'Canal Road, Sample North' : 'Sample Hills',
      hasCoordinates: row.pinned,
      canOffer: true,
      requested: _requested(incidentId),
      contact: const AffectedContact(
        society: _affected,
        name: 'S. Sample',
        position: 'President',
        phone: '+94 77 000 0000',
      ),
      yourOffers: List.unmodifiable(_offers[incidentId] ?? const []),
    );
  }

  @override
  Future<HelpOffer> offer(String incidentId, HelpOfferInput input) async {
    _requireOnline();
    final seen = _seen[input.clientMutationId];
    if (seen != null) return seen;
    final request = _requested(incidentId)
        .where((r) => r.id == input.requestId)
        .firstOrNull;
    final need = request?.need ?? input.need;
    if (need == null) {
      throw const IncidentException('Choose what kind of help you offer');
    }
    final offer = HelpOffer(
      id: 'offer-${_seen.length + 1}',
      need: need,
      quantity: input.quantity,
      unit: input.unit ?? (input.quantity != null ? request?.unit ?? '' : ''),
      note: input.note?.trim() ?? '',
      requestId: request?.id,
      requestTitle: request?.title,
      offeredBy: 'You',
      offeredAt: clock(),
    );
    _seen[input.clientMutationId] = offer;
    (_offers[incidentId] ??= []).insert(0, offer);
    return offer;
  }
}
