import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/services/lead_service.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/motion.dart';
import '../../calculator/models/presence.dart';
import '../../calculator/services/calculator_state.dart';
import '../../dashboard/services/eligibility.dart';
import '../../profile/services/profile_state.dart';
import '../services/newsletter_state.dart';
import 'newsletter_form.dart';

export 'newsletter_form.dart' show leadTransportProvider, placementContact, placementOnboarding, placementResult;

enum NewsletterOutcome { subscribed, dismissed }

/// Email sign-up in a bottom sheet, sent to the website's sign-up backend through [submitLead].
/// Returns whether the person signed up or dismissed it. [prefillEmail] only fills the field (the person can edit
/// it); nothing is sent until they tick a box and tap Sign up.
Future<NewsletterOutcome> showNewsletterSheet(
  BuildContext context, {
  String prefillEmail = '',
  String placement = placementContact,
  Map<String, Object?> extra = const {},
  String title = 'Get email updates',
  LeadTransport? transport,
  ReminderDetails? reminder,
}) async {
  var subscribed = false;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (ctx) => _NewsletterSheetBody(
      controller: NewsletterFormController(prefillEmail: prefillEmail, placement: placement, extra: extra, reminder: reminder, transport: transport),
      title: title,
      onSubscribed: () => subscribed = true,
    ),
  );
  return subscribed ? NewsletterOutcome.subscribed : NewsletterOutcome.dismissed;
}

/// Opens the sheet with the app's own data and records the result. [auto] is the dashboard invitation: it is skipped
/// for subscribers, during the decline cooldown, and after the first showing in a session. An explicit request (the
/// Contact row) always opens.
Future<void> openNewsletterSheet(BuildContext context, WidgetRef ref, {bool auto = false, LeadTransport? transport}) async {
  final notifier = ref.read(newsletterProvider.notifier);
  if (auto && !notifier.refreshed().canAutoPrompt) return;
  if (auto) notifier.markPrompted();
  final result = ref.read(eligibilityProvider);
  final outcome = await showNewsletterSheet(
    context,
    prefillEmail: ref.read(profileProvider).email,
    placement: auto ? placementResult : placementContact,
    reminder: ReminderDetails.from(result, ref.read(calculatorProvider).trips),
    extra: {if (result != null) 'eligible_now': result.status == EligibilityStatus.eligibleNow},
    title: auto
        ? (result?.status == EligibilityStatus.eligibleNow ? 'Take the checklist with you' : 'Stay up to date on your journey')
        : 'Get email updates',
    transport: transport ?? ref.read(leadTransportProvider),
  );
  if (outcome == NewsletterOutcome.subscribed) {
    notifier.markSubscribed();
  } else if (auto) {
    notifier.markDeclined();
  }
}

class _NewsletterSheetBody extends StatefulWidget {
  const _NewsletterSheetBody({required this.controller, required this.title, required this.onSubscribed});
  final NewsletterFormController controller;
  final String title;
  final VoidCallback onSubscribed;

  @override
  State<_NewsletterSheetBody> createState() => _NewsletterSheetBodyState();
}

class _NewsletterSheetBodyState extends State<_NewsletterSheetBody> {
  NewsletterFormController get c => widget.controller;

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (await c.submit()) widget.onSubscribed();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottom),
      child: ListenableBuilder(
        listenable: c,
        builder: (context, _) => AnimatedSize(
          duration: reduceMotion(context) ? Duration.zero : const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          alignment: Alignment.topCenter,
          child: AnimatedSwitcher(
            duration: reduceMotion(context) ? Duration.zero : const Duration(milliseconds: 220),
            child: c.done ? _success(context) : _form(context),
          ),
        ),
      ),
    );
  }

  Widget _grabber() => Center(
        child: Container(width: 40, height: 4, margin: const EdgeInsets.only(bottom: 14), decoration: BoxDecoration(color: AppColors.line, borderRadius: BorderRadius.circular(99))),
      );

  Widget _success(BuildContext context) => Column(
        key: const ValueKey('done'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _grabber(),
          const IconBadge(Icons.mark_email_read_outlined, tone: Tone.success, size: 48),
          const SizedBox(height: 14),
          Semantics(liveRegion: true, header: true, child: const Text("You're in.", style: AppText.h2)),
          const SizedBox(height: 6),
          Text(successMessage(c), style: AppText.body),
          const SizedBox(height: 18),
          AppButton(label: 'Done', onPressed: () => Navigator.of(context).pop()),
        ],
      );

  Widget _form(BuildContext context) => Column(
        key: const ValueKey('form'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _grabber(),
          const IconBadge(Icons.mail_outline_rounded, size: 48),
          const SizedBox(height: 14),
          Semantics(header: true, child: Text(widget.title, style: AppText.h2)),
          const SizedBox(height: 6),
          const Text("The checklist and DIA rule updates come with every subscription; Across The Ditch is optional. Free, and you can unsubscribe from any email.", style: AppText.body),
          const SizedBox(height: 14),
          NewsletterFields(controller: c),
          const SizedBox(height: 14),
          AppButton(label: 'Sign up', loading: c.sending, onPressed: c.sending ? null : _send),
          const SizedBox(height: 4),
          AppButton(label: 'Skip for now', kind: ButtonKind.ghost, onPressed: c.sending ? null : () => Navigator.of(context).pop()),
        ],
      );
}
