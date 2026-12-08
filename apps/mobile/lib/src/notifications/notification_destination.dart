/// Issue #277 (Notifications V2): where a notification opens on the phone.
/// The same rules as `notificationDestination` in
/// packages/api-contracts/src/notifications.ts, checked against the same
/// cases (packages/api-contracts/test/notification-links.json).
///
/// A link never grants access: the screen it opens loads the record from the
/// API under the reader's current access.
library;

enum DestinationKind {
  /// Event 1: the SPC's review of one activity.
  activityReview,

  /// Events 2 and 3: the society's work plan.
  societyWorkPlan,

  /// Event 4: the society's documents.
  societyDocuments,

  /// Events 5 to 8: one incident.
  incident,

  /// Events 9 to 11: the society record.
  society,
}

class NotificationDestination {
  const NotificationDestination(this.kind, this.id, {this.actions = false});

  final DestinationKind kind;

  /// The activity, society or incident id, in lower case.
  final String id;

  /// Event 8: the incident's response actions. The phone's incident screen
  /// shows them on the same screen.
  final bool actions;

  /// The contract's name for [kind], for example `SOCIETY_WORK_PLAN`.
  String get kindName => switch (kind) {
    DestinationKind.activityReview => 'ACTIVITY_REVIEW',
    DestinationKind.societyWorkPlan => 'SOCIETY_WORK_PLAN',
    DestinationKind.societyDocuments => 'SOCIETY_DOCUMENTS',
    DestinationKind.incident => 'INCIDENT',
    DestinationKind.society => 'SOCIETY',
  };
}

const _id = '([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})';

RegExp _route(String pattern) => RegExp('^$pattern\$', caseSensitive: false);

final _routes = <(RegExp, NotificationDestination Function(String))>[
  (
    _route('/activities-to-approve/$_id'),
    (id) => NotificationDestination(DestinationKind.activityReview, id),
  ),
  (
    _route('/societies/$_id/work-plan'),
    (id) => NotificationDestination(DestinationKind.societyWorkPlan, id),
  ),
  (
    _route('/documents\\?society=$_id'),
    (id) => NotificationDestination(DestinationKind.societyDocuments, id),
  ),
  (
    _route('/emergencies/$_id\\?tab=actions'),
    (id) =>
        NotificationDestination(DestinationKind.incident, id, actions: true),
  ),
  (
    _route('/emergencies/$_id'),
    (id) => NotificationDestination(DestinationKind.incident, id),
  ),
  (
    _route('/societies/$_id'),
    (id) => NotificationDestination(DestinationKind.society, id),
  ),
];

/// A path inside the app: it starts with one "/", and is not another site in
/// disguise.
bool isInternalPath(String? path) =>
    path != null &&
    path.startsWith('/') &&
    !path.startsWith('//') &&
    !path.contains(r'\') &&
    !path.contains(RegExp(r'[\x00-\x1f]'));

/// The V2 destination of a notification's link, or null when it is not one
/// of the V2 routes: an unknown path, another site, or a notification
/// outside the V2 matrix. With null, the phone stays on the list.
NotificationDestination? notificationDestination(String? linkPath) {
  if (!isInternalPath(linkPath)) return null;
  for (final (pattern, build) in _routes) {
    final match = pattern.firstMatch(linkPath!);
    if (match != null) return build(match[1]!.toLowerCase());
  }
  return null;
}
