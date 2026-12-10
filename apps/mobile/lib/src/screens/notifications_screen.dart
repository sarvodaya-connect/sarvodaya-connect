import 'package:flutter/material.dart';

import '../app.dart';
import '../society_record/society_record_screen.dart' show RecordTab;
import '../l10n/l10n.dart';
import '../l10n/l10n_format.dart';
import '../models/notification.dart';
import '../models/submission.dart';
import '../notifications/notification_open_screen.dart';
import '../state/demo_store.dart';
import '../theme/app_theme.dart';
import '../widgets/demo_loader.dart';
import '../widgets/state_views.dart';
import 'audit_screen.dart';
import 'changes_requested_screen.dart';
import 'submission_detail_screen.dart';

/// M16 · Notifications: approvals, returns, requests and reminders in one list.
/// Unread notifications are tinted, bold and marked with a dot and the word
/// "Unread" for screen readers. Tapping one marks it read and opens its item.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final store = DemoScope.of(context);
    final unread = store.unreadNotificationCount;
    return Scaffold(
      appBar: AppBar(title: Text(l.moreNotifications)),
      body: Column(
        children: [
          if (store.offline) const OfflineBanner(),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: TextButton(
                onPressed: unread == 0 ? null : store.markAllNotificationsRead,
                child: Text(l.ntfMarkAllRead, textAlign: TextAlign.end),
              ),
            ),
          ),
          // Issue #277: the same topic filters as the dashboard's Alerts.
          if (!store.isDemo) const _TopicFilters(),
          Expanded(
            child: store.isDemo
                ? DemoLoader(
                    loadingLabel: l.ntfLoading,
                    skeletonCards: 2,
                    builder: (context) => const _NotificationsContent(),
                  )
                : const _ApiNotifications(),
          ),
        ],
      ),
    );
  }
}

/// V5 M16 outside demonstration mode: the user's own notifications from the API.
class _ApiNotifications extends StatefulWidget {
  const _ApiNotifications();

  @override
  State<_ApiNotifications> createState() => _ApiNotificationsState();
}

class _ApiNotificationsState extends State<_ApiNotifications> {
  late Future<void> _load;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load = DemoScope.read(context).loadNotifications();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: _load,
    builder: (context, snapshot) {
      final l = context.l10n;
      if (snapshot.connectionState != ConnectionState.done) {
        return LoadingSkeleton(cards: 2, label: l.ntfLoading);
      }
      if (DemoScope.of(context).notificationsError != null) {
        return StateMessage(
          icon: Icons.error_outline,
          title: l.ntfLoadErrorTitle,
          message: l.ntfLoadErrorBody,
          tone: StateTone.error,
          isAlert: true,
          primaryLabel: l.commonTryAgain,
          onPrimary: () => setState(
            () => _load = DemoScope.read(context).loadNotifications(),
          ),
        );
      }
      return const _NotificationsContent();
    },
  );
}

class _NotificationsContent extends StatelessWidget {
  const _NotificationsContent();

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final store = DemoScope.of(context);
    final notifications = store.notifications;
    if (notifications.isEmpty && store.notificationFilter != null) {
      return StateMessage(
        icon: Icons.filter_alt_off_outlined,
        title: l.ntfEmptyTitle,
        message: l.ntfEmptyFilter,
        secondaryLabel: l.ntfFilterAll,
        onSecondary: () => store.setNotificationFilter(null),
      );
    }
    if (notifications.isEmpty) {
      return StateMessage(
        icon: Icons.notifications_none,
        title: l.ntfEmptyTitle,
        message: l.ntfEmptyBody,
        secondaryLabel: l.ntfBackHome,
        onSecondary: () => HomeShell.openTab(context, HomeShell.homeTab),
      );
    }
    final now = store.now;
    bool isToday(DateTime date) =>
        date.year == now.year && date.month == now.month && date.day == now.day;
    final today = notifications.where((n) => isToday(n.receivedAt)).toList();
    final earlier = notifications.where((n) => !isToday(n.receivedAt)).toList();
    final unread = store.unreadNotificationCount;

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        // Spoken count only; the catalogue shows no visible counter.
        Semantics(
          container: true,
          liveRegion: true,
          label: unread == 0 ? l.ntfAllCaughtUp : l.moreUnread(unread),
          child: const SizedBox(width: double.infinity, height: 1),
        ),
        if (today.isNotEmpty) ...[
          _GroupHeader(l.ntfToday),
          for (final notification in today)
            _NotificationTile(notification: notification, showTime: true),
        ],
        if (earlier.isNotEmpty) ...[
          _GroupHeader(l.ntfEarlier),
          for (final notification in earlier)
            _NotificationTile(notification: notification, showTime: false),
        ],
      ],
    );
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      child: Semantics(
        header: true,
        child: Text(
          label,
          semanticsLabel: label,
          style: const TextStyle(
            color: AppColors.muted,
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
          ),
        ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.notification, required this.showTime});

  final AppNotification notification;
  final bool showTime;

  @override
  Widget build(BuildContext context) {
    final (icon, foreground, background) = _kindStyle(notification.kind);
    final unread = !notification.read;
    final l = context.l10n;
    final when = showTime
        ? l.clock24(notification.receivedAt)
        : l.date(notification.receivedAt);
    return Semantics(
      button: true,
      label: [
        if (unread) l.ntfUnread,
        notification.title,
        notification.message,
        when,
      ].join('. '),
      hint: notification.opensItem ? l.ntfOpensItem : null,
      excludeSemantics: true,
      onTap: () => openNotification(context, notification),
      child: Material(
        color: unread ? AppColors.mintSoft : AppColors.surface,
        child: InkWell(
          onTap: () => openNotification(context, notification),
          child: Container(
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.line)),
            ),
            padding: const EdgeInsets.fromLTRB(16, 11, 16, 11),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: background,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 16, color: foreground),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        notification.title,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.3,
                          fontWeight: unread
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                      // Issue #277: the context line is shown, not only read out.
                      if (notification.message.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          notification.message,
                          style: const TextStyle(
                            color: AppColors.inkBody,
                            fontSize: 12,
                            height: 1.3,
                          ),
                        ),
                      ],
                      const SizedBox(height: 3),
                      Text(
                        when,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (unread)
                  Container(
                    key: ValueKey('unread-${notification.id}'),
                    margin: const EdgeInsets.only(top: 4),
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE0B03A),
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFF8C6D12)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static (IconData, Color, Color) _kindStyle(NotificationKind kind) =>
      switch (kind) {
        NotificationKind.returned => (
          Icons.undo,
          const Color(0xFFA2470F),
          const Color(0xFFFFE9DA),
        ),
        NotificationKind.request => (
          Icons.move_to_inbox_outlined,
          const Color(0xFF2D5C88),
          const Color(0xFFE4EEF8),
        ),
        NotificationKind.reminder => (
          Icons.alarm,
          AppColors.danger,
          AppColors.dangerSoft,
        ),
        NotificationKind.review => (
          Icons.hourglass_top,
          AppColors.warning,
          AppColors.warningSoft,
        ),
        NotificationKind.approved => (
          Icons.check_circle_outline,
          AppColors.leaf,
          AppColors.mint,
        ),
        NotificationKind.incident => (
          Icons.warning_amber_rounded,
          AppColors.danger,
          AppColors.dangerSoft,
        ),
        NotificationKind.notice => (
          Icons.campaign_outlined,
          AppColors.inkSoft,
          const Color(0xFFEEF0EC),
        ),
      };
}

/// Marks the notification read and opens what it refers to.
///
/// Issue #277: it is marked read first, so a notification whose record can
/// no longer be opened never stays unread. An API notification opens through
/// [NotificationOpenScreen], which checks the reader's access.
void openNotification(BuildContext context, AppNotification notification) {
  final store = DemoScope.read(context);
  store.markNotificationRead(notification.id);
  final navigator = Navigator.of(context);
  final destination = notification.destination;
  if (destination != null) {
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => NotificationOpenScreen(destination: destination),
      ),
    );
    return;
  }
  switch (notification.target) {
    case NotificationTarget.none:
      if (notification.unsupportedLink) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text(context.l10n.ntfNothingToOpen)),
          );
      }
      return;
    // V5 M13: documents live in the society record, under the Society tab.
    case NotificationTarget.documents:
      HomeShell.openSocietyRecord(context, RecordTab.documents);
    case NotificationTarget.societyProfile:
      HomeShell.openSocietyRecord(context, RecordTab.overview);
    case NotificationTarget.audit:
      navigator.push(
        MaterialPageRoute<void>(builder: (_) => const AuditScreen()),
      );
    case NotificationTarget.submission:
      final id = notification.targetId;
      final submission = id == null ? null : store.submissionById(id);
      if (submission == null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(context.l10n.ntfGoneMessage)));
        return;
      }
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => submission.status == SubmissionStatus.changesRequested
              ? ChangesRequestedScreen(submissionId: submission.id)
              : SubmissionDetailScreen(submissionId: submission.id),
        ),
      );
  }
}

/// Issue #277: All, Grade requests, Incidents, Access, Records, Activities.
/// The list reloads from the API for the chosen topic; the unread count
/// stays the count of everything.
class _TopicFilters extends StatelessWidget {
  const _TopicFilters();

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final store = DemoScope.of(context);
    final options = <(String?, String)>[
      (null, l.ntfFilterAll),
      ('grades', l.ntfFilterGrades),
      ('incidents', l.ntfFilterIncidents),
      ('access', l.ntfFilterAccess),
      ('records', l.ntfFilterRecords),
      ('activities', l.ntfFilterActivities),
    ];
    return Semantics(
      container: true,
      label: l.ntfFilterLabel,
      // Six chips: all built, so each is there to find and to scroll to.
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            for (final (index, (key, label)) in options.indexed) ...[
              if (index > 0) const SizedBox(width: 8),
              ChoiceChip(
                label: Text(label),
                selected: store.notificationFilter == key,
                onSelected: (_) => store.setNotificationFilter(key),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
