import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../state/demo_store.dart';
import '../theme/app_theme.dart';

/// M01 - branded launch screen.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) DemoScope.read(context).finishSplash();
    });
  }

  @override
  Widget build(BuildContext context) {
    // Issue #270: the colour logo centred on white, at the same size and
    // place as the iOS and Android launch screens, so nothing jumps or
    // changes colour as the app takes over from them.
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          Center(
            child: Semantics(
              label: 'Sarvodaya Connect',
              image: true,
              child: Image.asset(
                'assets/branding/sarvodaya_connect_splash.png',
                width: splashLogoSize,
                height: splashLogoSize,
                fit: BoxFit.contain,
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.splash,
                        semanticsLabel: context.l10n.stateLoading,
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'Sarvodaya Shramadana Movement',
                      style: TextStyle(color: AppColors.inkSoft, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The logo's size on every launch screen: iOS LaunchScreen.storyboard and
/// Android's splash_logo are 180 points too.
const splashLogoSize = 180.0;
