import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../l10n/l10n_format.dart';
import '../screens/notifications_screen.dart';
import '../state/demo_store.dart';
import '../theme/app_theme.dart';
import 'live_greeting.dart';

/// The pavilion drawing behind every role's home header, exported from the
/// Figma layer "Header artwork · pavilion illustration" without its text.
const homeArtworkAsset = 'assets/home/home_pavilion.webp';

/// The drawing's own width over height, and its paper colour.
const _artworkAspect = 1560 / 557;
const _artworkPaper = Color(0xFFFDFBF9);

/// Shared M05 masthead for every role: the pavilion drawing with the logo,
/// the bell, the greeting and the role line over it. The greeting is real
/// text, so it follows the phone's time, language and text size, and screen
/// readers announce it. Text determines the height so long names, translated
/// copy and accessibility text sizes are never truncated.
class HomeMasthead extends StatelessWidget {
  const HomeMasthead({
    super.key,
    required this.name,
    required this.subtitle,
    this.actions = const [],
  });

  /// Who the greeting names; null greets without a name.
  final String? name;
  final String subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: _artworkPaper,
    child: Stack(
      children: [
        // The drawing runs behind the status bar, as in Figma. Decoration
        // cannot intercept taps or be read.
        const Positioned.fill(
          child: IgnorePointer(child: ExcludeSemantics(child: _HomeArtwork())),
        ),
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 12, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const MastheadLogo(),
                    const Spacer(),
                    ...actions,
                    if (actions.isNotEmpty) const SizedBox(width: 8),
                    NotificationsButton(
                      key: ValueKey(DemoScope.of(context).user?.id),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                LiveGreeting(
                  name: name,
                  builder: (context, greeting) => Semantics(
                    // Its own node, so a list does not fold the heading into
                    // the logo and the role line.
                    container: true,
                    header: true,
                    child: Text(
                      greeting,
                      // Figma "Heading/20 Bold", ink/primary.
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                        height: 27 / 20,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  // Figma "Caption/11 Regular", ink/soft.
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF4F5D54),
                    height: 15 / 11,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

/// Fills a phone header edge to edge, pinned to the ground line so a taller
/// header (a long name, large text) only adds paper above the roof. On a
/// header wider than the drawing it keeps its full height at the right
/// rather than cropping the roof, and fades into the paper at its left edge.
class _HomeArtwork extends StatelessWidget {
  const _HomeArtwork();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final wide = box.maxWidth > box.maxHeight * _artworkAspect;
      final image = Image.asset(
        homeArtworkAsset,
        fit: wide ? BoxFit.fitHeight : BoxFit.cover,
        alignment: wide ? Alignment.bottomRight : Alignment.bottomCenter,
        width: box.maxWidth,
        height: box.maxHeight,
      );
      if (!wide) return image;
      final start = 1 - box.maxHeight * _artworkAspect / box.maxWidth;
      return ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (bounds) => LinearGradient(
          colors: const [Color(0x00000000), Color(0xFF000000)],
          stops: [start, start + (1 - start) * 0.12],
        ).createShader(bounds),
        child: image,
      );
    },
  );
}

/// The small logo at the top of a home screen's masthead (M05, M05h): the
/// transparent wordmark, so the drawing shows around it.
class MastheadLogo extends StatelessWidget {
  const MastheadLogo({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: 'Sarvodaya Connect',
    image: true,
    child: Image.asset(
      'assets/branding/sarvodaya_connect_wordmark.png',
      width: 104,
    ),
  );
}

/// A round masthead button, with a comfortable target for a thumb.
class MastheadButton extends StatelessWidget {
  const MastheadButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final Widget icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.surface,
    shape: const CircleBorder(side: BorderSide(color: AppColors.line)),
    child: IconButton(
      constraints: const BoxConstraints.tightFor(width: 44, height: 44),
      padding: EdgeInsets.zero,
      tooltip: tooltip,
      icon: icon,
      onPressed: onPressed,
    ),
  );
}

/// Opens M16 Notifications. The badge shows how many are unread, from the
/// signed-in user's own notifications, and is hidden when there are none or
/// the count could not be loaded.
class NotificationsButton extends StatefulWidget {
  const NotificationsButton({super.key});

  @override
  State<NotificationsButton> createState() => _NotificationsButtonState();
}

class _NotificationsButtonState extends State<NotificationsButton> {
  @override
  void initState() {
    super.initState();
    DemoScope.read(context).loadNotifications();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final unread = DemoScope.of(context).unreadNotificationCount;
    return Semantics(
      value: unread == 0 ? null : l.moreUnread(unread),
      child: MastheadButton(
        tooltip: l.moreNotifications,
        icon: Badge(
          isLabelVisible: unread > 0,
          label: Text(l.number(unread)),
          backgroundColor: const Color(0xFFC0392B),
          child: const Icon(
            Icons.notifications_none,
            size: 19,
            color: AppColors.ink,
          ),
        ),
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const NotificationsScreen()),
        ),
      ),
    );
  }
}
