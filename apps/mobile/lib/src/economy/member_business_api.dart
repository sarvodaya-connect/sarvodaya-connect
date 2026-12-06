import '../auth/api_auth_service.dart';
import '../auth/auth_service.dart';
import '../l10n/l10n_format.dart' show ClientFailure;
import '../models/user.dart';
import '../society_record/society_record_api.dart' show SocietyRecordException;

/// Issue #274 (V6 M06pm, M06bm, M06dm, M06em): businesses run by society
/// members, kept apart from the society's own businesses. Mirrors
/// `MemberBusiness` in packages/api-contracts/src/economy.ts. The member's
/// NIC is never sent back: only its last four characters, and the full NIC
/// only from the recorded 30-second reveal.
class MemberBusiness {
  const MemberBusiness({
    required this.id,
    required this.societyId,
    required this.name,
    required this.memberName,
    required this.nicMasked,
    required this.industry,
    required this.products,
    required this.status,
    required this.version,
    required this.updatedAt,
    this.otherIndustry,
    this.otherProduct,
    this.description,
    this.updatedBy,
  });

  factory MemberBusiness.fromJson(Map<String, dynamic> json) {
    final member = json['member'] as Map<String, dynamic>? ?? const {};
    final updated = json['updatedBy'] ?? json['createdBy'];
    return MemberBusiness(
      id: json['id'] as String,
      societyId: json['societyId'] as String,
      name: json['name'] as String,
      memberName: member['name'] as String? ?? '',
      nicMasked: member['nicMasked'] as String? ?? '',
      industry: json['industry'] as String,
      otherIndustry: json['otherIndustry'] as String?,
      products: [
        for (final p in json['products'] as List? ?? const []) p as String,
      ],
      otherProduct: json['otherProduct'] as String?,
      description: json['description'] as String?,
      status: json['status'] as String? ?? 'OPERATING',
      version: (json['version'] as num?)?.toInt() ?? 1,
      updatedAt: DateTime.parse(
        (json['updatedAt'] ?? json['createdAt']) as String,
      ),
      updatedBy: (updated as Map<String, dynamic>?)?['name'] as String?,
    );
  }

  final String id;
  final String societyId;
  final String name;
  final String memberName;

  /// For example "••••234V": the last four characters only.
  final String nicMasked;
  final String industry;
  final String? otherIndustry;
  final List<String> products;
  final String? otherProduct;
  final String? description;
  final String status;
  final int version;
  final DateTime updatedAt;
  final String? updatedBy;
}

class MemberBusinessList {
  const MemberBusinessList({required this.businesses, required this.canManage});

  factory MemberBusinessList.fromJson(Map<String, dynamic> json) =>
      MemberBusinessList(
        businesses: [
          for (final row in json['businesses'] as List? ?? const [])
            MemberBusiness.fromJson(row as Map<String, dynamic>),
        ],
        canManage:
            (json['permissions'] as Map<String, dynamic>?)?['canManage'] ==
            true,
      );

  final List<MemberBusiness> businesses;

  /// Only the society's assigned Society Officer adds and changes them.
  final bool canManage;
}

/// What the add and edit forms send. On an edit only changed fields go, and
/// the NIC only when it is being replaced.
class MemberBusinessInput {
  const MemberBusinessInput({
    required this.name,
    required this.memberName,
    required this.industry,
    required this.products,
    required this.status,
    this.memberNic,
    this.otherIndustry,
    this.otherProduct,
    this.description,
  });

  final String name;
  final String memberName;
  final String? memberNic;
  final String industry;
  final String? otherIndustry;
  final List<String> products;
  final String? otherProduct;
  final String? description;
  final String status;

  Map<String, dynamic> toJson() => {
    'name': name.trim(),
    'memberName': memberName.trim(),
    if (memberNic != null && memberNic!.trim().isNotEmpty)
      'memberNic': memberNic!.trim().toUpperCase(),
    'industry': industry,
    'otherIndustry': industry == 'OTHER' ? otherIndustry?.trim() : null,
    'products': products,
    'otherProduct': products.contains('OTHER') ? otherProduct?.trim() : null,
    'description': description?.trim().isEmpty == true
        ? null
        : description?.trim(),
    'status': status,
  };

  /// Only what differs from [before], with the version the edit started from.
  Map<String, dynamic> changesFrom(MemberBusiness before) {
    final all = toJson();
    final previous = {
      'name': before.name,
      'memberName': before.memberName,
      'industry': before.industry,
      'otherIndustry': before.otherIndustry,
      'products': before.products,
      'otherProduct': before.otherProduct,
      'description': before.description,
      'status': before.status,
    };
    bool same(Object? a, Object? b) => a is List && b is List
        ? a.length == b.length &&
              a.toSet().containsAll(b) &&
              b.toSet().containsAll(a)
        : a == b;
    return {
      for (final entry in all.entries)
        if (entry.key == 'memberNic' || !same(entry.value, previous[entry.key]))
          entry.key: entry.value,
      'version': before.version,
    };
  }
}

/// The NIC check the API uses: 9 digits and V or X, or 12 digits.
final memberNicPattern = RegExp(r'^(?:[0-9]{9}[vVxX]|[0-9]{12})$');

abstract interface class MemberBusinessApi {
  Future<MemberBusinessList> list(String societyId);
  Future<MemberBusiness> detail(String businessId);
  Future<MemberBusiness> create(String societyId, MemberBusinessInput input);

  /// [changes] comes from [MemberBusinessInput.changesFrom]; a stale version
  /// answers 409.
  Future<MemberBusiness> update(
    String businessId,
    Map<String, dynamic> changes,
  );

  /// The member's full NIC, recorded by the API. Hide it after 30 seconds.
  Future<String> revealNic(String businessId);
}

class HttpMemberBusinessApi implements MemberBusinessApi {
  HttpMemberBusinessApi(this.api);
  final IdentityApi api;

  Future<Map<String, dynamic>> _call(
    String path, {
    String method = 'GET',
    Map<String, dynamic>? body,
  }) async {
    try {
      return await api.request(path, method: method, body: body)
          as Map<String, dynamic>;
    } on IdentityError catch (error) {
      throw SocietyRecordException(error.message, status: error.status);
    } on AuthNetworkException {
      throw const SocietyRecordException(
        'The server did not answer. Check your connection and try again.',
        offline: true,
        failure: ClientFailure.offline,
      );
    } on AuthServiceException {
      throw const SocietyRecordException(
        'Something went wrong on the server. Try again.',
        failure: ClientFailure.server,
      );
    }
  }

  @override
  Future<MemberBusinessList> list(String societyId) async =>
      MemberBusinessList.fromJson(
        await _call('/societies/$societyId/member-businesses'),
      );

  @override
  Future<MemberBusiness> detail(String businessId) async =>
      MemberBusiness.fromJson(await _call('/member-businesses/$businessId'));

  @override
  Future<MemberBusiness> create(
    String societyId,
    MemberBusinessInput input,
  ) async => MemberBusiness.fromJson(
    await _call(
      '/societies/$societyId/member-businesses',
      method: 'POST',
      body: input.toJson(),
    ),
  );

  @override
  Future<MemberBusiness> update(
    String businessId,
    Map<String, dynamic> changes,
  ) async => MemberBusiness.fromJson(
    await _call(
      '/member-businesses/$businessId',
      method: 'PATCH',
      body: changes,
    ),
  );

  @override
  Future<String> revealNic(String businessId) async =>
      (await _call(
            '/member-businesses/$businessId/nic/reveal',
            method: 'POST',
          ))['nic']
          as String;
}

/// Demonstration data: fictional member businesses kept in memory for the
/// session. Only the assigned Society Officer can add or change them, as on
/// the server.
class DemoMemberBusinessApi implements MemberBusinessApi {
  DemoMemberBusinessApi({required this.user, required this.clock});

  final AuthenticatedUser? Function() user;
  final DateTime Function() clock;
  final _bySociety = <String, List<MemberBusiness>>{};
  final _nics = <String, String>{};
  var _next = 1;

  bool _canManage(String societyId) {
    final current = user();
    return current != null &&
        current.roles.contains(UserRole.societyOfficer) &&
        current.societyIds.contains(societyId);
  }

  List<MemberBusiness> _rows(String societyId) =>
      _bySociety.putIfAbsent(societyId, () {
        final now = clock();
        // Each society's sample businesses have their own ids, so opening
        // one never finds another society's row.
        _nics['demo-mb-1-$societyId'] = '198012345678';
        _nics['demo-mb-2-$societyId'] = '851234567V';
        return [
          MemberBusiness(
            id: 'demo-mb-1-$societyId',
            societyId: societyId,
            name: 'Kamala’s coir mats',
            memberName: 'K. Sample',
            nicMasked: '••••5678',
            industry: 'HANDICRAFTS',
            products: const ['HANDICRAFT_ITEMS'],
            description: 'Makes coir mats at home and sells to two shops.',
            status: 'OPERATING',
            version: 1,
            updatedAt: now.subtract(const Duration(days: 12)),
            updatedBy: 'N. Sample',
          ),
          MemberBusiness(
            id: 'demo-mb-2-$societyId',
            societyId: societyId,
            name: 'Sunil’s paddy seedlings',
            memberName: 'S. Sample',
            nicMasked: '••••567V',
            industry: 'AGRICULTURE',
            products: const ['PADDY'],
            status: 'SEASONAL',
            version: 1,
            updatedAt: now.subtract(const Duration(days: 30)),
            updatedBy: 'N. Sample',
          ),
        ];
      });

  MemberBusiness _find(String id) {
    for (final rows in _bySociety.values) {
      for (final row in rows) {
        if (row.id == id) return row;
      }
    }
    throw const SocietyRecordException('Business not found', status: 404);
  }

  void _assertManage(String societyId) {
    if (!_canManage(societyId)) {
      throw const SocietyRecordException(
        'Only the assigned Society Officer can add or change member businesses',
        status: 403,
      );
    }
  }

  @override
  Future<MemberBusinessList> list(String societyId) async => MemberBusinessList(
    businesses: List.unmodifiable(_rows(societyId)),
    canManage: _canManage(societyId),
  );

  @override
  Future<MemberBusiness> detail(String businessId) async => _find(businessId);

  static String _mask(String nic) => '••••${nic.substring(nic.length - 4)}';

  @override
  Future<MemberBusiness> create(
    String societyId,
    MemberBusinessInput input,
  ) async {
    _assertManage(societyId);
    final nic = input.memberNic!.trim().toUpperCase();
    final id = 'demo-new-${_next++}';
    _nics[id] = nic;
    final json = input.toJson();
    final row = MemberBusiness(
      id: id,
      societyId: societyId,
      name: json['name'] as String,
      memberName: json['memberName'] as String,
      nicMasked: _mask(nic),
      industry: input.industry,
      otherIndustry: json['otherIndustry'] as String?,
      products: input.products,
      otherProduct: json['otherProduct'] as String?,
      description: json['description'] as String?,
      status: input.status,
      version: 1,
      updatedAt: clock(),
      updatedBy: 'You',
    );
    _rows(societyId).insert(0, row);
    return row;
  }

  @override
  Future<MemberBusiness> update(
    String businessId,
    Map<String, dynamic> changes,
  ) async {
    final before = _find(businessId);
    _assertManage(before.societyId);
    if (changes['version'] != before.version) {
      throw const SocietyRecordException(
        'Someone else changed this since you opened it. Reload to see the latest details, then try again',
        status: 409,
      );
    }
    final nic = changes['memberNic'] as String?;
    if (nic != null) _nics[businessId] = nic;
    String? pick(String key, String? old) =>
        changes.containsKey(key) ? changes[key] as String? : old;
    final row = MemberBusiness(
      id: before.id,
      societyId: before.societyId,
      name: pick('name', before.name)!,
      memberName: pick('memberName', before.memberName)!,
      nicMasked: nic == null ? before.nicMasked : _mask(nic),
      industry: pick('industry', before.industry)!,
      otherIndustry: pick('otherIndustry', before.otherIndustry),
      products: changes.containsKey('products')
          ? [for (final p in changes['products'] as List) p as String]
          : before.products,
      otherProduct: pick('otherProduct', before.otherProduct),
      description: pick('description', before.description),
      status: pick('status', before.status)!,
      version: before.version + 1,
      updatedAt: clock(),
      updatedBy: 'You',
    );
    final rows = _bySociety[before.societyId]!;
    rows[rows.indexWhere((r) => r.id == businessId)] = row;
    return row;
  }

  @override
  Future<String> revealNic(String businessId) async {
    _find(businessId);
    return _nics[businessId] ?? '';
  }
}
