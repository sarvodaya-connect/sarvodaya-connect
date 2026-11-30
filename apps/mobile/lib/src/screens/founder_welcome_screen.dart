import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../l10n/l10n.dart';
import '../motion/app_motion.dart';

/// Issue #270: the founder welcome, shown once after each interactive
/// sign-in, as on the staff dashboard's /welcome. Dr. A. T. Ariyaratne's
/// portrait, his Sinhala quotation and his signature on white, then the app
/// continues by itself. Skip leaves at once.
///
/// Restoring a session, refreshing a token or a failed sign-in never shows
/// it: only [DemoStore.signIn] asks for it.
class FounderWelcomeScreen extends StatefulWidget {
  const FounderWelcomeScreen({
    super.key,
    required this.onDone,
    this.hold = defaultHold,
  });

  /// Called once, after the hold or on Skip.
  final VoidCallback onDone;

  /// How long the welcome stays before continuing.
  final Duration hold;

  static const defaultHold = Duration(seconds: 4);

  /// His quotation, as confirmed by the project owner and shown on the
  /// dashboard. The lettered image is rendered from this text; keep them in
  /// step. Screen readers read this text.
  static const quotation = [
    'පොදු මහජනතාවට අවසාන ජයග්‍රහණය',
    'ලැබෙන්නේ රට පුරාම සෘජු වශයෙන්',
    'තමන්ට පාලනය කරගත හැකි කුඩා පරිමාණ',
    'ආයතන බිහිවූ තරමටයි',
  ];

  /// His name as he signed it, read for the signature.
  static const signedName = 'ඒ. ටී. ආරියරත්න';

  @override
  State<FounderWelcomeScreen> createState() => _FounderWelcomeScreenState();
}

class _FounderWelcomeScreenState extends State<FounderWelcomeScreen>
    with SingleTickerProviderStateMixin {
  // The countdown is time, not decoration: it runs with reduced motion too,
  // so the welcome is never skipped for people who turn animation off.
  // `preserve` keeps the full hold when the phone's "remove animations"
  // setting would otherwise shorten it to nothing.
  late final AnimationController _countdown = AnimationController(
    vsync: this,
    duration: widget.hold,
    animationBehavior: AnimationBehavior.preserve,
  );
  var _done = false;

  @override
  void initState() {
    super.initState();
    _countdown
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) _finish();
      })
      ..forward();
  }

  @override
  void dispose() {
    _countdown.dispose();
    super.dispose();
  }

  void _finish() {
    if (_done) return;
    _done = true;
    _countdown.stop();
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final reduced = AppMotion.reduced(context);
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Stack(
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                // Sized from the screen, like the dashboard: the portrait to
                // about a quarter of the height, the quotation to the width.
                final height = constraints.maxHeight;
                final width = constraints.maxWidth;
                final portrait = math.min(width * 0.62, height * 0.30);
                final quote = math.min(width * 0.88, 420.0);
                final signature = math.min(width * 0.40, height * 0.13);
                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: height),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 56, 20, 24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _Reveal(
                            reduced: reduced,
                            child: _Portrait(width: portrait),
                          ),
                          SizedBox(height: height * 0.03),
                          _Quotation(width: quote),
                          SizedBox(height: height * 0.025),
                          _Signature(width: signature, reduced: reduced),
                          SizedBox(height: height * 0.035),
                          _Status(countdown: _countdown, reduced: reduced),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
            Positioned(
              top: 4,
              right: 8,
              child: Semantics(
                button: true,
                label: l.founderSkipLabel,
                // The button's own semantics are replaced for the clearer
                // label, so its tap action is given here: screen-reader
                // users can skip too.
                onTap: _finish,
                excludeSemantics: true,
                child: TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(64, 48),
                    foregroundColor: const Color(0xFF4A3F2A),
                  ),
                  onPressed: _finish,
                  child: Text(l.founderSkip),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The watercolour portrait; its paper edge fades into the white page.
class _Portrait extends StatelessWidget {
  const _Portrait({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Semantics(
      image: true,
      label: l.founderPortrait,
      excludeSemantics: true,
      child: SizedBox(
        width: width,
        // The artwork's own shape, so the layout never moves when it loads.
        child: AspectRatio(
          aspectRatio: 1102 / 1427,
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (bounds) => const RadialGradient(
              colors: [Colors.black, Colors.black, Colors.transparent],
              stops: [0, 0.72, 1],
            ).createShader(bounds),
            child: Image.asset(
              'assets/founder/portrait-watercolour.webp',
              fit: BoxFit.contain,
              // If the artwork cannot load, his name stands in for it.
              errorBuilder: (context, error, stack) => Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  l.founderName,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF18120A),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// His Sinhala quotation, lettered as on the dashboard. Screen readers read
/// the text; if the lettering cannot load, the text is shown instead.
class _Quotation extends StatelessWidget {
  const _Quotation({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    final quotation = FounderWelcomeScreen.quotation.join('\n');
    return Semantics(
      attributedLabel: AttributedString(
        quotation,
        attributes: [
          LocaleStringAttribute(
            range: TextRange(start: 0, end: quotation.length),
            locale: const Locale('si'),
          ),
        ],
      ),
      excludeSemantics: true,
      child: SizedBox(
        width: width,
        child: AspectRatio(
          aspectRatio: 1665 / 810,
          child: Image.asset(
            'assets/founder/quotation-sithumina.webp',
            fit: BoxFit.contain,
            // The text in the same space, scaled down rather than cut off.
            errorBuilder: (context, error, stack) => FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                quotation,
                textAlign: TextAlign.center,
                locale: const Locale('si'),
                style: const TextStyle(
                  fontSize: 18,
                  height: 1.7,
                  color: Color(0xFF18120A),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// His signature: the name, then the flourish beneath it, written in from
/// left to right. Shown at once with reduced motion.
class _Signature extends StatelessWidget {
  const _Signature({required this.width, required this.reduced});

  final double width;
  final bool reduced;

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    attributedLabel: AttributedString(
      FounderWelcomeScreen.signedName,
      attributes: [
        LocaleStringAttribute(
          range: const TextRange(
            start: 0,
            end: FounderWelcomeScreen.signedName.length,
          ),
          locale: const Locale('si'),
        ),
      ],
    ),
    excludeSemantics: true,
    child: SizedBox(
      width: width,
      child: Column(
        children: [
          _Write(
            reduced: reduced,
            delay: const Duration(milliseconds: 500),
            duration: const Duration(milliseconds: 1400),
            child: AspectRatio(
              aspectRatio: 681 / 208,
              child: Image.asset(
                'assets/founder/signature-name.webp',
                fit: BoxFit.contain,
                errorBuilder: (context, error, stack) =>
                    const SizedBox.shrink(),
              ),
            ),
          ),
          _Write(
            reduced: reduced,
            delay: const Duration(milliseconds: 1900),
            duration: const Duration(milliseconds: 500),
            child: AspectRatio(
              aspectRatio: 681 / 122,
              child: Image.asset(
                'assets/founder/signature-flourish.webp',
                fit: BoxFit.contain,
                errorBuilder: (context, error, stack) =>
                    const SizedBox.shrink(),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Reveals [child] from the left, like ink being written.
class _Write extends StatelessWidget {
  const _Write({
    required this.reduced,
    required this.delay,
    required this.duration,
    required this.child,
  });

  final bool reduced;
  final Duration delay;
  final Duration duration;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (reduced) return child;
    final total = delay + duration;
    final start = delay.inMilliseconds / total.inMilliseconds;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: total,
      builder: (context, value, child) {
        final progress = ((value - start) / (1 - start)).clamp(0.0, 1.0);
        return ClipRect(
          child: Align(
            alignment: Alignment.centerLeft,
            widthFactor: progress,
            child: child,
          ),
        );
      },
      // The full width is kept, so nothing moves while the ink appears.
      child: child,
    );
  }
}

/// Fades the portrait in. Shown at once with reduced motion.
class _Reveal extends StatelessWidget {
  const _Reveal({required this.reduced, required this.child});

  final bool reduced;
  final Widget child;

  @override
  Widget build(BuildContext context) => reduced
      ? child
      : TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 900),
          curve: Curves.easeOut,
          builder: (context, value, child) => Opacity(
            opacity: value,
            // Screen readers hear the portrait while it fades in.
            alwaysIncludeSemantics: true,
            child: Transform.scale(scale: 0.985 + 0.015 * value, child: child),
          ),
          child: child,
        );
}

/// "Opening Sarvodaya Connect" with a ring that marks the time passing. It
/// does not measure loading, and it is never a progress bar.
class _Status extends StatelessWidget {
  const _Status({required this.countdown, required this.reduced});

  final Animation<double> countdown;
  final bool reduced;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Semantics(
      liveRegion: true,
      label: l.founderOpening,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox.square(
            dimension: 32,
            child: AnimatedBuilder(
              animation: countdown,
              builder: (context, _) => CustomPaint(
                painter: _RingPainter(reduced ? 1 : countdown.value),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              l.founderOpening,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.2,
                color: Color(0xFF4A3F2A),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final radius = size.width / 2 - 2;
    final track = Paint()
      ..color = const Color(0x1F18120A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final ink = Paint()
      ..color = const Color(0xFF5C4D2E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(centre, radius, track);
    canvas.drawArc(
      Rect.fromCircle(center: centre, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      ink,
    );
    canvas.drawCircle(centre, 2.5, Paint()..color = const Color(0xFF5C4D2E));
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.progress != progress;
}
