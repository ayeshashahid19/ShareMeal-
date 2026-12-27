import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/app_config.dart';
import '../../providers/session_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

class Brand extends StatelessWidget {
  const Brand({super.key, this.size = 72, this.onDark = false});
  final double size;
  final bool onDark;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.26),
        child: Image.asset('assets/logo.png', width: size, height: size),
      ),
      const SizedBox(height: 14),
      Text(
        AppConfig.appName,
        style: Theme.of(context).textTheme.headlineMedium
            ?.copyWith(color: onDark ? Colors.white : AppColors.primaryDark),
      ),
    ],
  );
}

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionProvider>();
    if (session.status == SessionStatus.failed) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ErrorView(
                message: 'Your account could not be loaded.',
                onRetry: session.retry,
              ),
              TextButton(
                onPressed: session.signOut,
                child: const Text('Sign out'),
              ),
            ],
          ),
        ),
      );
    }
    return const Scaffold(
      backgroundColor: AppColors.primary,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Brand(size: 96, onDark: true),
            SizedBox(height: Gap.sm),
            Text(
              'Good food belongs with people',
              style: TextStyle(color: Colors.white),
            ),
            SizedBox(height: Gap.xl),
            CircularProgressIndicator(color: Colors.white),
          ],
        ),
      ),
    );
  }
}

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _pages = [
    (
      icon: Icons.storefront_outlined,
      small: Icons.rice_bowl_outlined,
      title: 'Surplus food, shared',
      text: 'Restaurants list good food they cannot sell, before it is wasted.',
    ),
    (
      icon: Icons.volunteer_activism_outlined,
      small: Icons.map_outlined,
      title: 'Found by NGOs nearby',
      text: 'NGOs see what is close to them and request the amount they need.',
    ),
    (
      icon: Icons.pedal_bike_outlined,
      small: Icons.workspace_premium_outlined,
      title: 'Carried by volunteers',
      text: 'Volunteers deliver it and earn certificates for their first and 50th verified delivery.',
    ),
  ];
  final _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final last = _page == _pages.length - 1;
    final finish = context.read<SessionProvider>().finishOnboarding;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: TextButton(onPressed: finish, child: const Text('Skip')),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _pages.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (context, i) {
                  final p = _pages[i];
                  return Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(Gap.xl),
                      child: Column(
                        children: [
                          _Illustration(p.icon, p.small),
                          const SizedBox(height: 40),
                          Text(
                            p.title,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            p.text,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyLarge
                                ?.copyWith(color: AppColors.textMuted),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < _pages.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.all(4),
                    width: i == _page ? 24 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: i == _page ? AppColors.primary : AppColors.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(Gap.lg),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: last
                      ? finish
                      : () => _controller.nextPage(
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeOut,
                        ),
                  child: Text(last ? 'Get started' : 'Next'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Illustration extends StatelessWidget {
  const _Illustration(this.icon, this.small);
  final IconData icon;
  final IconData small;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 220,
    child: Stack(
      children: [
        const Positioned.fill(
          child: CircleAvatar(backgroundColor: AppColors.primarySoft),
        ),
        Center(child: Icon(icon, size: 104, color: AppColors.primary)),
        Positioned(
          right: 6,
          bottom: 14,
          child: CircleAvatar(
            radius: 34,
            backgroundColor: AppColors.accent,
            child: Icon(small, size: 34, color: Colors.white),
          ),
        ),
      ],
    ),
  );
}

/// Shown when no Firebase project has been connected.
class SetupRequiredApp extends StatelessWidget {
  const SetupRequiredApp({super.key, this.error});
  final String? error;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light,
    home: Scaffold(
      body: PageBody(
        padding: const EdgeInsets.fromLTRB(24, 90, 24, 24),
        children: [
          const Brand(),
          const SizedBox(height: Gap.xl),
          NoticeCard(
            icon: Icons.build_outlined,
            title: error == null
                ? 'Firebase setup required'
                : 'Firebase could not start',
            message:
                error ??
                'This copy of ShareMeal is not connected to a Firebase project '
                    'yet, so accounts and donations are unavailable.',
          ),
          const Text(
            'Developer: follow FIREBASE_SETUP.md, or start the local emulators '
            'and run the app with --dart-define=USE_EMULATORS=true.',
          ),
        ],
      ),
    ),
  );
}
