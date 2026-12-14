import 'package:app_core/app_core.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _onboardingSeenKey = 'user_onboarding_seen_v1';

class UserAuthEntry extends StatefulWidget {
  const UserAuthEntry({super.key});

  @override
  State<UserAuthEntry> createState() => _UserAuthEntryState();
}

class _UserAuthEntryState extends State<UserAuthEntry> {
  SharedPreferences? _preferences;
  bool? _seen;
  int _page = 0;
  AuthMode? _authMode;
  final _pageController = PageController();

  @override
  void initState() {
    super.initState();
    _loadSeenState();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _loadSeenState() async {
    try {
      _preferences = await SharedPreferences.getInstance();
      _seen = _preferences!.getBool(_onboardingSeenKey) ?? false;
    } catch (_) {
      // Storage is optional. A failure must not block authentication.
      _seen = true;
    }
    if (mounted) setState(() {});
  }

  Future<void> _finishOnboarding() async {
    setState(() => _seen = true);
    try {
      await _preferences?.setBool(_onboardingSeenKey, true);
    } catch (_) {
      // The local transition already succeeded; retry persistence next launch.
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_seen == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_authMode case final mode?) {
      return EmailPasswordAuthPage(
        key: ValueKey(mode),
        appName: 'بيكو',
        coverAsset: 'assets/biko/courier.webp',
        description: 'سجل دخولك لإدارة رحلاتك وطلبات التوصيل.',
        initialMode: mode,
      );
    }
    return _seen!
        ? _AuthChoice(onModeSelected: _selectMode)
        : _Onboarding(
            page: _page,
            controller: _pageController,
            onPageChanged: (page) => setState(() => _page = page),
            onComplete: _finishOnboarding,
          );
  }

  void _selectMode(AuthMode mode) => setState(() => _authMode = mode);
}

class _Onboarding extends StatelessWidget {
  const _Onboarding({
    required this.page,
    required this.controller,
    required this.onPageChanged,
    required this.onComplete,
  });

  final int page;
  final PageController controller;
  final ValueChanged<int> onPageChanged;
  final Future<void> Function() onComplete;

  static const _steps = [
    _OnboardingStep(
      title: 'مرحبًا بك في بيكو',
      description: 'تنقل وتوصيل سريع بالدراجة، بسعر تقترحه أنت.',
      icon: Icons.two_wheeler_rounded,
    ),
    _OnboardingStep(
      title: 'اطلب بطريقتك',
      description: 'اختر رحلة أو توصيلًا، وحدد نقطة البداية والوجهة بسهولة.',
      icon: Icons.route_rounded,
    ),
    _OnboardingStep(
      title: 'اطلب وأنت مطمئن',
      description: 'تابع حالة طلبك وتعرّف إلى السائق والدراجة عند الإسناد.',
      icon: Icons.verified_user_outlined,
    ),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        child: Column(
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: onComplete,
                child: const Text('تخطي'),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: controller,
                itemCount: _steps.length,
                onPageChanged: onPageChanged,
                itemBuilder: (_, index) => _OnboardingPage(step: _steps[index]),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                _steps.length,
                (index) => AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: index == page ? 24 : 8,
                  height: 8,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: index == page
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(context).colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            PrimaryButton(
              label: page == _steps.length - 1 ? 'ابدأ الآن' : 'التالي',
              onPressed: page == _steps.length - 1
                  ? onComplete
                  : () => controller.nextPage(
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeOut,
                    ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _OnboardingPage extends StatelessWidget {
  const _OnboardingPage({required this.step});

  final _OnboardingStep step;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: (constraints.maxHeight - 32)
              .clamp(0, double.infinity)
              .toDouble(),
          maxWidth: 420,
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (step.icon == Icons.two_wheeler_rounded)
                ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: Image.asset(
                    'assets/biko/cairo.webp',
                    fit: BoxFit.cover,
                    width: double.infinity,
                    height: constraints.maxHeight * .52,
                    alignment: const Alignment(0, .12),
                    excludeFromSemantics: true,
                  ),
                )
              else
                _BikoGraphic(icon: step.icon),
              const SizedBox(height: 32),
              Text(
                step.title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 12),
              Text(
                step.description,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _BikoGraphic extends StatelessWidget {
  const _BikoGraphic({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'بيكو',
    image: true,
    child: Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 228,
          height: 228,
          decoration: const BoxDecoration(
            color: BikoColors.primarySoft,
            shape: BoxShape.circle,
          ),
        ),
        Image.asset('assets/biko/scooter.webp', width: 218, height: 218),
        Positioned(
          bottom: 0,
          right: 10,
          child: CircleAvatar(
            radius: 24,
            backgroundColor: BikoColors.textPrimary,
            child: Icon(icon, color: Colors.white),
          ),
        ),
      ],
    ),
  );
}

class _AuthChoice extends StatelessWidget {
  const _AuthChoice({required this.onModeSelected});

  final ValueChanged<AuthMode> onModeSelected;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/biko/cairo.webp',
          fit: BoxFit.cover,
          excludeFromSemantics: true,
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xBFFFFFFF),
                Color(0x00FFFFFF),
                Color(0x00101C2A),
                Color(0xBB101C2A),
              ],
              stops: [0, .38, .61, 1],
            ),
          ),
        ),
        SafeArea(
          child: LayoutBuilder(
            builder: (context, size) => SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (size.maxHeight - 48)
                      .clamp(0, double.infinity)
                      .toDouble(),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Padding(
                      padding: EdgeInsets.only(top: size.maxHeight * .04),
                      child: Column(
                        children: [
                          Text(
                            'BIKO',
                            style: Theme.of(context).textTheme.displayLarge
                                ?.copyWith(
                                  color: Theme.of(context).colorScheme.primary,
                                  fontSize: 68,
                                  fontWeight: FontWeight.w900,
                                  fontStyle: FontStyle.italic,
                                  letterSpacing: -3,
                                ),
                          ),
                          Text(
                            'كيف تريد المتابعة؟',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w900),
                          ),
                        ],
                      ),
                    ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 32),
                          PrimaryButton(
                            label: 'إنشاء حساب',
                            onPressed: () => onModeSelected(AuthMode.signUp),
                          ),
                          const SizedBox(height: 12),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: BikoColors.textPrimary,
                            ),
                            onPressed: () => onModeSelected(AuthMode.signIn),
                            child: const Text('تسجيل الدخول'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _OnboardingStep {
  const _OnboardingStep({
    required this.title,
    required this.description,
    required this.icon,
  });

  final String title;
  final String description;
  final IconData icon;
}
