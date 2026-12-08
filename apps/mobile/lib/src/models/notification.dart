// Notifications (Screen Catalogue v3, M16; issue #277 Notifications V2).
// Mirrors `UserNotification` in packages/api-contracts/src/notifications.ts.
// The demonstration also uses it for its fictional, local notifications.

import '../notifications/notification_destination.dart';

enum NotificationKind {
  returned,
  request,
  reminder,
  review,
  approved,
  notice,
  incident,
}

/// The local item a notification opens when tapped.
enum NotificationTarget { none, documents, audit, submission, societyProfile }

class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.message,
    required this.receivedAt,
    this.read = false,
    this.target = NotificationTarget.none,
    this.targetId,
    this.destination,
    this.unsupportedLink = false,
  });

  final String id;
  final NotificationKind kind;
  final String title;
  final String message;
  final DateTime receivedAt;
  final bool read;
  final NotificationTarget target;

  /// Identifies the item to open, for example a submission id.
  final String? targetId;

  /// Issue #277: where an API notification opens, or null when it opens
  /// nothing on the phone.
  final NotificationDestination? destination;

  /// The notification has a link, but not to a V2 destination (for example
  /// one outside the V2 matrix). The phone says so instead of opening it.
  final bool unsupportedLink;

  bool get opensItem =>
      target != NotificationTarget.none || destination != null;

  /// A notification from the API (`GET /notifications`). Issue #277: its
  /// link is read with the shared rules; anything else opens nothing.
  factory AppNotification.fromApi(Map<String, dynamic> json) {
    final topic = json['topic'] as String?;
    final category = json['category'] as String?;
    final link = json['linkPath'] as String?;
    final destination = notificationDestination(link);
    return AppNotification(
      id: json['id'] as String,
      kind: category == 'RETURNED'
          ? NotificationKind.returned
          : switch (topic) {
              'INCIDENT' => NotificationKind.incident,
              'GRADE_REQUEST' => NotificationKind.review,
              'ACTIVITY' => NotificationKind.approved,
              'RECORDS' => NotificationKind.reminder,
              'INFORMATION_REQUEST' => NotificationKind.request,
              _ => NotificationKind.notice,
            },
      title: json['title'] as String,
      message: (json['body'] as String?) ?? '',
      receivedAt: DateTime.parse(json['createdAt'] as String),
      read: json['read'] == true,
      destination: destination,
      unsupportedLink: link != null && destination == null,
    );
  }

  AppNotification markedRead() => AppNotification(
    id: id,
    kind: kind,
    title: title,
    message: message,
    receivedAt: receivedAt,
    read: true,
    target: target,
    targetId: targetId,
    destination: destination,
    unsupportedLink: unsupportedLink,
  );
}
