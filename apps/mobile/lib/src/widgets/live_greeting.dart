import 'dart:async';

import 'package:flutter/widgets.dart';

import '../l10n/l10n.dart';
import '../l10n/l10n_format.dart';
import '../state/demo_store.dart';

/// The home greeting for the phone's local time. It is worked out again when
/// the app comes back to the front and when the screen stays open across
/// 12:00, 17:00 or midnight, so it never shows a stale part of the day.
class LiveGreeting extends StatefulWidget {
  const LiveGreeting({super.key, this.name, required this.builder});

  /// Who is greeted; null greets without a name.
  final String? name;
  final Widget Function(BuildContext context, String greeting) builder;

  @override
  State<LiveGreeting> createState() => _LiveGreetingState();
}

class _LiveGreetingState extends State<LiveGreeting>
    with WidgetsBindingObserver {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _schedule();
  }

  /// Wakes just after the next change. A timer can run late while the app is
  /// in the background; coming back to the front refreshes as well.
  void _schedule() {
    _timer?.cancel();
    final now = DemoScope.read(context).now;
    _timer = Timer(
      nextGreetingChange(now).difference(now) + const Duration(seconds: 1),
      _refresh,
    );
  }

  void _refresh() {
    if (!mounted) return;
    setState(() {});
    _schedule();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(
    context,
    context.l10n.greeting(DemoScope.of(context).now, widget.name),
  );
}
