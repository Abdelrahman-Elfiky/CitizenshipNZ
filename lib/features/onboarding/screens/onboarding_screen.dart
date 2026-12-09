import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_theme.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/controls.dart';
import '../../../core/widgets/immersive_date_stage.dart';
import '../../dashboard/widgets/eligibility_hero.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/pages.dart';
import '../../../core/widgets/primary_cta.dart';
import '../../calculator/widgets/connection_card.dart';
import '../../calculator/widgets/offline_dialog.dart';
import '../../calculator/models/presence.dart';
import '../../calculator/services/calculator_state.dart';
import '../../calculator/services/dates.dart';
import '../../calculator/widgets/trip_actions.dart';
import '../../calculator/widgets/trip_card.dart';
import '../../dashboard/services/eligibility.dart';
import '../../newsletter/services/newsletter_state.dart';
import '../../newsletter/widgets/newsletter_form.dart';
import '../../profile/services/profile_state.dart';
import '../widgets/chapter_headline.dart';
import '../widgets/trust_boxes.dart';

/// Setup steps shown in the progress bar: welcome to "Stay in the loop". The result screen after them is not a step.
const _stepCount = 5;

/// First-run setup: welcome, residency date, travel history, optional profile, optional email updates, then the
/// eligibility result.
/// Answers are saved as they are entered, so quitting part-way resumes with them filled in.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  int _step = 0;
  bool _showErrors = false;
  late final TextEditingController _name;
  late final TextEditingController _email;

  @override
  void initState() {
    super.initState();
    final p = ref.read(profileProvider);
    _name = TextEditingController(text: p.firstName);
    _email = TextEditingController(text: p.email);
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  void _go(int step) {
    FocusManager.instance.primaryFocus?.unfocus();
    // The residency page opens on 01 / 01 / 2022 as a real, saved value. A date that already exists is never replaced.
    if (step == 1 && ref.read(calculatorProvider).visaIso.isEmpty) {
      ref.read(calculatorProvider.notifier).setVisa(defaultResidencyIso);
    }
    setState(() {
      _step = step;
      _showErrors = false;
    });
  }

  bool get _visaOk =>
      validateVisaDate(ref.read(calculatorProvider).visaIso) == null;

  bool get _travelOk {
    final calc = ref.read(calculatorProvider);
    final hasError =
        validateTrips(calc.visaIso, calc.trips).any((i) => i.isError);
    return !hasError &&
        (ref.read(profileProvider).noTravel || calc.trips.isNotEmpty);
  }

  void _next() {
    switch (_step) {
      case 1:
        if (!_visaOk) return setState(() => _showErrors = true);
      case 2:
        if (!_travelOk) return setState(() => _showErrors = true);
      case 3:
        if (validateEmail(_email.text) != null) {
          return setState(() => _showErrors = true);
        }
        ref
            .read(profileProvider.notifier)
            .setDetails(firstName: _name.text, email: _email.text);
    }
    _go(_step + 1);
  }

  void _skipProfile() {
    ref.read(profileProvider.notifier).setDetails(firstName: '', email: '');
    _name.clear();
    _email.clear();
    _go(4);
  }

  void _finish() {
    HapticFeedback.mediumImpact();
    ref.read(profileProvider.notifier).completeOnboarding();
    context.go('/dashboard');
  }

  @override
  Widget build(BuildContext context) {
    // The date step continues its navy panel up behind the progress bar.
    final dark = _step == 0 || _step == 1 || _step == 5;
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _go(_step - 1);
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        child: Scaffold(
          backgroundColor: dark ? AppColors.nav : AppColors.pageBg,
          body: SafeArea(
            bottom: _step > 1 && _step != 5, // the date step pads its own footer
            child: Column(children: [
              _Header(
                  step: _step,
                  dark: dark,
                  onBack: _step == 0 ? null : () => _go(_step - 1)),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints:
                        const BoxConstraints(maxWidth: maxContentWidth),
                    child: AnimatedSwitcher(
                      duration: reduceMotion(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 280),
                      transitionBuilder: (child, a) => FadeTransition(
                          opacity: a,
                          child: SlideTransition(
                              position: Tween(
                                      begin: const Offset(0.06, 0),
                                      end: Offset.zero)
                                  .animate(a),
                              child: child)),
                      layoutBuilder: (cur, prev) => Stack(
                          alignment: Alignment.topCenter,
                          children: [...prev, if (cur != null) cur]),
                      child: KeyedSubtree(key: ValueKey(_step), child: _body()),
                    ),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _body() => switch (_step) {
        0 => _Welcome(onStart: () => _go(1)),
        1 => _Residency(showErrors: _showErrors, onNext: _next),
        2 => _Travel(showErrors: _showErrors, onNext: _next),
        3 => _ProfileStep(
            name: _name,
            email: _email,
            showErrors: _showErrors,
            onNext: _next,
            onSkip: _skipProfile),
        4 => _NewsletterStep(onDone: () => _go(5)),
        _ => _Results(onFinish: _finish),
      };
}

class _Header extends StatelessWidget {
  const _Header({required this.step, required this.dark, required this.onBack});
  final int step;
  final bool dark;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final fg = dark ? Colors.white : AppColors.text;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 20, 4),
      child: Row(children: [
        SizedBox(
          width: 48,
          height: 48,
          child: onBack == null
              ? null
              : IconButton(
                  tooltip: 'Back',
                  icon: Icon(Icons.arrow_back_rounded, color: fg),
                  onPressed: onBack),
        ),
        if (step < _stepCount) Expanded(
          child: Semantics(
            label: 'Step ${step + 1} of $_stepCount',
            child: ExcludeSemantics(
              child: Row(children: [
                for (var i = 0; i < _stepCount; i++)
                  Expanded(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      height: 3,
                      margin:
                          EdgeInsets.only(right: i == _stepCount - 1 ? 0 : 4),
                      decoration: BoxDecoration(
                        color: i <= step
                            ? (dark ? AppColors.brand : AppColors.nav)
                            : (dark ? AppColors.darkTrack : AppColors.line),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Scrollable step body with a pinned bottom action area.
class _StepFrame extends StatelessWidget {
  const _StepFrame({required this.children, required this.actions});
  final List<Widget> children;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    // With the on-screen keyboard open the pinned footer would squeeze the scrolling area to nothing and push the
    // focused field out of the tree. Keep only the primary action (compact) so the field always has room.
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Column(children: [
      Expanded(
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.manual,
          padding: const EdgeInsets.fromLTRB(AppSpace.xl, AppSpace.lg, AppSpace.xl, AppSpace.lg),
          children: children,
        ),
      ),
      Padding(
        padding: EdgeInsets.fromLTRB(AppSpace.xl, AppSpace.sm, AppSpace.xl, keyboard ? AppSpace.sm : AppSpace.lg),
        child: Column(mainAxisSize: MainAxisSize.min, children: keyboard ? actions.take(1).toList() : actions),
      ),
    ]);
  }
}

/// Split welcome: a navy header with the logo on a white tile, then a light body with the three benefits.
class _Welcome extends StatelessWidget {
  const _Welcome({required this.onStart});
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    // Short phones put a smaller logo beside the name, so everything fits without scrolling.
    final short = MediaQuery.sizeOf(context).height < 700;
    final logo = ExcludeSemantics(
      child: Container(
        width: short ? 52 : 72,
        height: short ? 52 : 72,
        padding: EdgeInsets.all(short ? 7 : 10),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(short ? 14 : 20)),
        child: Image.asset('assets/brand/kiwi-logo-512.png', cacheWidth: 256, filterQuality: FilterQuality.medium),
      ),
    );
    final name = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Semantics(
        label: 'CitizenshipNZ',
        child: ExcludeSemantics(
          child: Text.rich(
            const TextSpan(children: [
              TextSpan(text: 'Citizenship', style: TextStyle(color: Colors.white)),
              TextSpan(text: 'NZ', style: TextStyle(color: Color(0xFF8FA2FF))),
            ]),
            style: AppText.hero.copyWith(fontSize: 28, letterSpacing: -0.6),
          ),
        ),
      ),
      const SizedBox(height: 2),
      Text('NZ citizenship calculator', style: AppText.small.copyWith(color: AppColors.onDarkMuted)),
    ]);
    return Column(children: [
      Container(
        width: double.infinity,
        decoration: const BoxDecoration(color: AppColors.nav, borderRadius: BorderRadius.vertical(bottom: Radius.circular(28))),
        padding: EdgeInsets.fromLTRB(AppSpace.xl, AppSpace.sm, AppSpace.xl, short ? AppSpace.lg : AppSpace.xl),
        child: short
            ? Row(children: [logo, const SizedBox(width: 14), Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: name))])
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [logo, const SizedBox(height: 14), name]),
      ),
      // No scrolling: the content is sized to fit. Only where it cannot (very large text on a very small phone) is it
      // scaled down as a whole, so nothing is ever clipped or hidden behind the button.
      Expanded(
        child: Container(
          width: double.infinity,
          color: AppColors.pageBg,
          child: LayoutBuilder(
            builder: (context, box) => FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.topCenter,
              child: SizedBox(
                width: box.maxWidth,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(AppSpace.xl, short ? AppSpace.md : AppSpace.xl, AppSpace.xl, AppSpace.xs),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Semantics(header: true, child: const Text('Know exactly when you can apply', style: AppText.h1)),
                    const SizedBox(height: 8),
                    const Text('Add your residency date and trips to find your earliest eligibility date.', style: AppText.body),
                    SizedBox(height: short ? AppSpace.md : AppSpace.xl),
                    const Reveal(index: 1, child: _Benefit(icon: Icons.donut_large_outlined, text: 'A live countdown to your date')),
                    const Reveal(index: 2, child: _Benefit(icon: Icons.flight_takeoff_outlined, text: 'Updates as you add trips')),
                    const Reveal(index: 3, child: _Benefit(icon: Icons.lock_outline_rounded, text: 'No account needed')),
                    SizedBox(height: short ? AppSpace.xs : AppSpace.md),
                    const TrustBoxes(),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
      Container(
        color: AppColors.pageBg,
        padding: EdgeInsets.fromLTRB(AppSpace.xl, AppSpace.sm, AppSpace.xl, AppSpace.lg + bottom),
        child: PrimaryCtaButton(label: 'Get started', onPressed: onStart),
      ),
    ]);
  }
}

class _Benefit extends StatelessWidget {
  const _Benefit({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          Icon(icon, size: 22, color: AppColors.nav),
          const SizedBox(width: 14),
          Expanded(child: Text(text, style: AppText.title)),
        ]),
      );
}

class _Residency extends ConsumerWidget {
  const _Residency({required this.showErrors, required this.onNext});
  final bool showErrors;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final visa = ref.watch(calculatorProvider).visaIso;
    final err = (showErrors || visa.isNotEmpty) ? validateVisaDate(visa) : null;
    final now = DateTime.now();
    return ImmersiveDateStage(
      title: 'When did you become a resident?',
      description: 'The date your resident visa was granted, entered as DD / MM / YYYY. Your qualifying period starts here.',
      value: visa,
      initial: DateTime(now.year - 4),
      min: DateTime(minVisaYear),
      max: now,
      error: err,
      hint: 'Have a Permanent Resident Visa? Use the earlier Resident Visa date.',
      onChanged: (v) => ref.read(calculatorProvider.notifier).setVisa(v),
      framed: true,
      // iPhone keeps its usual wheel row height; only Android enlarges the rows on tall screens.
      roomyRows: defaultTargetPlatform == TargetPlatform.android,
      above: const ChapterHeadline(),
      actions: [
        PrimaryCtaButton(label: 'Continue', onPressed: onNext),
      ],
    );
  }
}

class _Travel extends ConsumerWidget {
  const _Travel({required this.showErrors, required this.onNext});
  final bool showErrors;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final calc = ref.watch(calculatorProvider);
    final noTravel = ref.watch(profileProvider).noTravel;
    final issues = validateTrips(calc.visaIso, calc.trips);
    final trips = [...calc.trips]
      ..sort((a, b) => a.departure.compareTo(b.departure));
    final hasTrips = trips.isNotEmpty;
    final missing = showErrors && !hasTrips && !noTravel;

    return _StepFrame(
      actions: [
        PrimaryCtaButton(label: 'Continue', onPressed: onNext),
        if (!hasTrips) ...[
          const SizedBox(height: 4),
          AppButton(
              label: 'Skip, I have not travelled',
              kind: ButtonKind.ghost,
              onPressed: () {
                ref.read(profileProvider.notifier).setNoTravel(true);
                onNext();
              }),
        ],
      ],
      children: [
        Semantics(
            header: true,
            child: const Text('Your travel history', style: AppText.h1)),
        const SizedBox(height: 8),
        const Text(
            'Add each trip outside New Zealand since your residency began. Include trips you have already planned.',
            style: AppText.body),
        const SizedBox(height: AppSpace.xl),
        AppButton(label: hasTrips ? 'Add another trip' : 'Add your first trip', icon: Icons.add_rounded, onPressed: () => context.push('/trip')),
        const SizedBox(height: AppSpace.md),
        if (!hasTrips)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.md),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.flight_takeoff_outlined, size: 22, color: AppColors.nav),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('No trips added yet', style: AppText.title),
                  const SizedBox(height: 2),
                  Text('Add one trip for each time you left New Zealand: the date you left and the date you came back. Add as many as you need. If you have not travelled since your residency began, tick the box below or skip.', style: AppText.small.copyWith(height: 1.5)),
                ]),
              ),
            ]),
          ),
        TripGroups(
          trips: trips,
          issuesFor: (t) => [
            for (final x in issues)
              if (x.tripId == t.id) x
          ],
          onEdit: (t) => context.push('/trip?id=${t.id}'),
          onDelete: (t) => deleteTripWithUndo(context, ref, t),
        ),
        const SizedBox(height: AppSpace.lg),
        Semantics(
          container: true,
          checked: noTravel,
          label:
              "I haven't travelled outside New Zealand since my residency began",
          child: PressScale(
            onTap: hasTrips
                ? null
                : () =>
                    ref.read(profileProvider.notifier).setNoTravel(!noTravel),
            enabled: !hasTrips,
            scale: 0.99,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: noTravel ? AppColors.successSoft : AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadii.lg),
                border: Border.all(
                    color: missing
                        ? AppColors.warning
                        : (noTravel ? AppColors.success : AppColors.line),
                    width: missing ? 2 : 1),
              ),
              child: Row(children: [
                Opacity(
                    opacity: hasTrips ? 0.4 : 1,
                    child: AppCheckbox(checked: noTravel)),
                const SizedBox(width: 12),
                Expanded(
                    child: Text(
                        "I haven't travelled outside New Zealand since my residency began",
                        style: AppText.bodyStrong.copyWith(
                            fontSize: 14.5,
                            color:
                                hasTrips ? AppColors.faint : AppColors.text))),
              ]),
            ),
          ),
        ),
        if (hasTrips)
          const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('Remove your trips first to choose this option.',
                  style: AppText.small)),
        if (missing)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Semantics(
                liveRegion: true,
                child: Text(
                    'Add a trip, or tick the box if you have not travelled.',
                    style: AppText.small.copyWith(
                        color: AppColors.warning,
                        fontWeight: FontWeight.w600))),
          ),
        if (showErrors && issues.any((i) => i.isError))
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text('Fix the highlighted trip before continuing.',
                style: AppText.small.copyWith(
                    color: AppColors.danger, fontWeight: FontWeight.w600)),
          ),
      ],
    );
  }
}

class _ProfileStep extends StatelessWidget {
  const _ProfileStep(
      {required this.name,
      required this.email,
      required this.showErrors,
      required this.onNext,
      required this.onSkip});
  final TextEditingController name;
  final TextEditingController email;
  final bool showErrors;
  final VoidCallback onNext;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) => _StepFrame(
        actions: [
          PrimaryCtaButton(label: 'Continue', onPressed: onNext),
          const SizedBox(height: 4),
          AppButton(
              label: 'Skip for now', kind: ButtonKind.ghost, onPressed: onSkip),
        ],
        children: [
          Semantics(
              header: true,
              child: const Text('Make it yours', style: AppText.h1)),
          const SizedBox(height: 8),
          const Text(
              'Both fields are optional. There is no account to create, and they are saved on this device.',
              style: AppText.body),
          const SizedBox(height: AppSpace.xl),
          AppCard(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('FIRST NAME (OPTIONAL)', style: AppText.label),
              const SizedBox(height: 6),
              AppTextField(
                  controller: name,
                  hint: 'For example, Sam',
                  keyboard: TextInputType.name,
                  capitalization: TextCapitalization.words,
                  action: TextInputAction.next),
              const SizedBox(height: AppSpace.lg),
              const Text('EMAIL (OPTIONAL)', style: AppText.label),
              const SizedBox(height: 6),
              AppTextField(
                controller: email,
                hint: 'name@example.com',
                keyboard: TextInputType.emailAddress,
                autocorrect: false,
                action: TextInputAction.done,
                error: showErrors ? validateEmail(email.text) : null,
              ),
            ]),
          ),
        ],
      );
}

/// Optional last setup step: sign up for email updates. Nothing is ticked, nothing is sent unless the person taps
/// Subscribe, and Skip for now always moves on. The send goes through the same form and service as the dashboard
/// invitation (`save_lead.php`).
class _NewsletterStep extends ConsumerStatefulWidget {
  const _NewsletterStep({required this.onDone});
  final VoidCallback onDone;

  @override
  ConsumerState<_NewsletterStep> createState() => _NewsletterStepState();
}

class _NewsletterStepState extends ConsumerState<_NewsletterStep> {
  late final NewsletterFormController _c = NewsletterFormController(
      prefillEmail: ref.read(profileProvider).email, placement: placementOnboarding,
      reminder: ReminderDetails.from(ref.read(eligibilityProvider), ref.read(calculatorProvider).trips),
      eligibleNow: ref.read(eligibilityProvider)?.status == EligibilityStatus.eligibleNow,
      transport: ref.read(leadTransportProvider));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _subscribe() async {
    if (await _c.submit() && mounted) {
      ref.read(newsletterProvider.notifier).markSubscribed();
    }
  }

  void _skip() {
    // Counts as declining the invitation, so the dashboard does not ask again straight away.
    ref.read(newsletterProvider.notifier).markDeclined();
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _c,
        builder: (context, _) {
          if (_c.done) {
            return _StepFrame(
              actions: [PrimaryCtaButton(label: 'Continue', onPressed: widget.onDone)],
              children: [
                const IconBadge(Icons.mark_email_read_outlined, tone: Tone.success, size: 48),
                const SizedBox(height: 14),
                Semantics(liveRegion: true, header: true, child: const Text("You're in.", style: AppText.h1)),
                const SizedBox(height: 8),
                Text(successMessage(_c), style: AppText.body),
              ],
            );
          }
          return _StepFrame(
            actions: [
              AppButton(label: _c.reminder == null ? 'Subscribe' : 'Remind me', loading: _c.sending, onPressed: _c.sending ? null : _subscribe),
              const SizedBox(height: 4),
              AppButton(label: 'Skip for now', kind: ButtonKind.ghost, onPressed: _c.sending ? null : _skip),
            ],
            children: [
              Semantics(header: true, child: const Text('Stay in the loop', style: AppText.h1)),
              const SizedBox(height: 8),
              const Text('Entirely optional: skip it any time.', style: AppText.body),
              const SizedBox(height: AppSpace.xl),
              AppCard(child: NewsletterFields(controller: _c)),
            ],
          );
        },
      );
}

/// Results reveal: the countdown on navy first, then a light sheet slides up with the presence summary and the
/// result note. All figures come from the existing engine result.
class _Results extends ConsumerStatefulWidget {
  const _Results({required this.onFinish});
  final VoidCallback onFinish;

  @override
  ConsumerState<_Results> createState() => _ResultsState();
}

class _ResultsState extends ConsumerState<_Results> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 920));
  late final Animation<double> _sheet = CurvedAnimation(parent: _c, curve: const Interval(0.54, 1, curve: AppMotion.emphasized));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (reduceMotion(context)) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  bool _offlineAsked = false;

  @override
  void initState() {
    super.initState();
    // The request may already have failed before this step opened (it starts when the date is entered): ask now too.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final v = ref.read(calcViewProvider);
      if (!v.loading && v.status == CalcStatus.needsConnection) _offlinePopup();
    });
  }

  Future<void> _offlinePopup() async {
    if (_offlineAsked || !mounted) return;
    _offlineAsked = true;
    final choice = await showOfflineDialog(context, firstTime: true);
    if (choice == OfflineChoice.retry && mounted) {
      _offlineAsked = false;
      retryCalculation(ref);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(calcViewProvider, (_, v) {
      if (!v.loading && v.status == CalcStatus.needsConnection) _offlinePopup();
    });
    final view = ref.watch(calcViewProvider);
    final r = ref.watch(eligibilityProvider);
    final name = ref.watch(profileProvider).firstName;
    final bottom = MediaQuery.paddingOf(context).bottom;
    if (r == null && (view.status == CalcStatus.needsConnection || view.status == CalcStatus.checking)) {
      return Container(
        color: AppColors.pageBg,
        child: _StepFrame(
          actions: [PrimaryCtaButton(label: 'Go to my dashboard', onPressed: widget.onFinish)],
          children: [ConnectionRequiredCard(checking: view.status == CalcStatus.checking)],
        ),
      );
    }
    if (r == null) {
      return Container(
        color: AppColors.pageBg,
        child: _StepFrame(
          actions: [PrimaryCtaButton(label: 'Go to my dashboard', onPressed: widget.onFinish)],
          children: const [
            EmptyState(icon: Icons.event_busy_rounded, title: 'We need your residency date', message: 'Go back one step and enter the date your resident visa was granted.'),
          ],
        ),
      );
    }
    final p = r.atToday;
    final met = p.passes;
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.xl, AppSpace.sm, AppSpace.xl, AppSpace.md),
          child: Semantics(header: true, child: Text(name.isEmpty ? 'Your eligibility result' : '$name, here is your result', style: AppText.small.copyWith(color: AppColors.onDarkMuted, fontSize: 15))),
        ),
        Padding(padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg), child: EligibilityHero(result: r)),
        const SizedBox(height: AppSpace.lg),
        AnimatedBuilder(
          animation: _sheet,
          builder: (context, child) => Opacity(opacity: _sheet.value.clamp(0.0, 1.0), child: Transform.translate(offset: Offset(0, 40 * (1 - _sheet.value)), child: child)),
          child: Container(
            constraints: BoxConstraints(minHeight: MediaQuery.sizeOf(context).height * 0.35),
            decoration: const BoxDecoration(color: AppColors.pageBg, borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
            padding: EdgeInsets.fromLTRB(AppSpace.xl, AppSpace.xl, AppSpace.xl, AppSpace.lg + bottom),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(met ? Icons.check_circle_rounded : Icons.hourglass_top_rounded, color: met ? AppColors.success : AppColors.brand),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Physical presence requirement', style: AppText.title),
                    const SizedBox(height: 2),
                    Text(
                      met
                          ? 'Met today: ${formatCount(p.totalDays)} days in NZ, all five annual periods.'
                          : 'In progress: ${formatCount(p.totalDays)} of 1,350 days, ${p.blocks.where((b) => b.passes).length} of 5 annual periods met if you applied today.',
                      style: AppText.small,
                    ),
                  ]),
                ),
              ]),
              const SizedBox(height: AppSpace.lg),
              Text(
                'Calculated from your residency date and trips. It is not an official decision, so check it with the DIA presence calculator before you apply.',
                style: AppText.small.copyWith(height: 1.5),
              ),
              const SizedBox(height: AppSpace.xl),
              PrimaryCtaButton(label: 'Go to my dashboard', onPressed: widget.onFinish),
            ]),
          ),
        ),
      ],
    );
  }
}
