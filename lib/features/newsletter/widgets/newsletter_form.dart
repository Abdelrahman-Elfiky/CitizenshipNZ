import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/services/lead_service.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/controls.dart';
import '../../calculator/models/presence.dart';

/// The two choices, with the website's own wording (lead-capture.js and index.html `offer()`).
///
/// 1. Always included (pre-ticked and locked): "The application checklist (PDF) and DIA rule updates". On the website this is the offer
///    `lists: ['checklist', 'rule_alerts']` (checklist email CNZ-TX-02 and the DIA rule-update list).
/// 2. Optional, unticked by default and freely changeable: "Yes, send me Across The Ditch: ..." (`across_the_ditch`), the website's opt-in checkbox.
const requiredChoiceLabel = 'The application checklist (PDF) and DIA rule updates';
const atdChoiceLabel = 'Yes, send me Across The Ditch: the money moves new Kiwis wish they knew sooner';

/// The lists `save_lead.php` receives for the required choice, and for the optional one.
const requiredChoiceLists = ['checklist', 'rule_alerts'];
const atdChoiceList = 'across_the_ditch';

/// Optional, unticked: reminder emails about the earliest eligibility date. Only offered when that date is in the future.
const reminderChoiceLabel = 'Email me reminders about my eligibility date (sends my residency date and trips)';
const reminderChoiceLists = ['reminder', 'eligible_email'];

/// What `save_lead.php` needs to schedule reminders (the same `extra` keys the website's calculator sends).
class ReminderDetails {
  const ReminderDetails({required this.earliestIso, required this.residencyIso, required this.trips});
  final String earliestIso;
  final String residencyIso;
  final List<Trip> trips;

  /// Null unless the calculator found an earliest date that is still ahead.
  static ReminderDetails? from(EligibilityResult? result, List<Trip> trips) {
    final earliest = result?.earliestIso;
    if (result == null || earliest == null || result.status != EligibilityStatus.eligibleLater) return null;
    return ReminderDetails(earliestIso: earliest, residencyIso: result.visaIso, trips: trips);
  }

  Map<String, Object?> toExtra() => {
        'earliest_date': earliestIso,
        'residency_date': residencyIso,
        'travel_dates': [for (final t in trips) {'departure': t.departure, 'return': t.returned}],
      };
}

/// Where the sign-up came from, sent to the website as `placement` (letters and underscores only).
const placementResult = 'mobile_calculator_result';
const placementContact = 'mobile_contact';
const placementOnboarding = 'mobile_onboarding';

/// How sign-ups are sent. Null means the real network; tests override it with a fake so nothing is ever subscribed.
final leadTransportProvider = Provider<LeadTransport?>((ref) => null);

/// The state and the single submit path shared by every place that offers the sign-up (setup step, dashboard
/// invitation, Contact sheet). All of them send through [submitLead] to the website's `save_lead.php`.
class NewsletterFormController extends ChangeNotifier {
  NewsletterFormController({String prefillEmail = '', required this.placement, this.extra = const {}, this.reminder, this.transport})
      : email = TextEditingController(text: prefillEmail);

  final TextEditingController email;
  final String placement;
  final Map<String, Object?> extra;
  final LeadTransport? transport;

  /// Null when there is no future eligibility date, and the reminder choice is then not shown.
  final ReminderDetails? reminder;
  bool remind = false;

  /// The first choice (checklist and DIA rule updates) is always on and cannot be switched off; the optional Across The
  /// Ditch opt-in starts unticked.
  final bool requiredChoice = true;
  bool atd = false;

  /// What is sent to `save_lead.php`: the website's `['checklist', 'rule_alerts']`, plus `across_the_ditch` only when ticked.
  List<String> get lists => [...requiredChoiceLists, if (remind) ...reminderChoiceLists, if (atd) atdChoiceList];

  /// The calculator details leave the phone only when the reminder choice is ticked.
  Map<String, Object?> get payload => {...extra, if (remind) ...?reminder?.toExtra()};

  void toggleRemind() {
    if (reminder == null) return;
    remind = !remind;
    serverError = null;
    notifyListeners();
  }
  bool showErrors = false;
  bool sending = false;
  bool done = false;

  /// The server's (or the connection's) message after a failed attempt.
  String? serverError;

  String? get emailError => showErrors && !isValidLeadEmail(email.text.trim().toLowerCase()) ? 'Please enter a valid email address.' : null;
  /// Kept for the form's API: the first choice is always selected, so there is never a missing-choice error.
  String? get listError => null;

  void toggleAtd() {
    atd = !atd;
    serverError = null;
    notifyListeners();
  }

  void touch() {
    serverError = null;
    notifyListeners();
  }

  /// Validates and sends. Returns true only when the server confirmed the sign-up.
  Future<bool> submit() async {
    showErrors = true;
    notifyListeners();
    if (emailError != null || listError != null || sending) return false;
    sending = true;
    serverError = null;
    notifyListeners();
    final r = await submitLead(email: email.text, lists: lists, placement: placement, extra: payload, transport: transport);
    sending = false;
    if (r.ok) {
      done = true;
    } else {
      serverError = r.message;
    }
    notifyListeners();
    return r.ok;
  }

  @override
  void dispose() {
    email.dispose();
    super.dispose();
  }
}

/// Shown after a sign-up. A different date for an address that already has a reminder only applies once confirmed by email.
String successMessage(NewsletterFormController c) => c.remind
    ? 'Check your inbox. If you already had a reminder for a different date, use the link in our email to confirm the new one. You can unsubscribe from any email.'
    : 'Check your inbox for a confirmation email. You can unsubscribe from any email.';

/// The email field and the choices: the required one (highlighted, marked Required) and the optional Across The
/// Ditch opt-in. Both start unticked.
class NewsletterFields extends StatelessWidget {
  const NewsletterFields({super.key, required this.controller});
  final NewsletterFormController controller;

  Widget _choice({required bool checked, required String label, required String tag, required bool required, required VoidCallback? onTap, bool error = false}) {
    return Semantics(
      container: true,
      checked: checked,
      label: required ? '$label. Always included.' : '$label. Optional.',
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.md),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: required ? AppColors.brandSoft : AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadii.md),
            border: Border.all(color: error ? AppColors.danger : (checked ? AppColors.brand : (required ? AppColors.brandLine : AppColors.line)), width: checked || error ? 1.5 : 1),
          ),
          child: ExcludeSemantics(
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              AppCheckbox(checked: checked),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: AppText.bodyStrong.copyWith(height: 1.35)),
                  const SizedBox(height: 6),
                  AppBadge(tag, tone: required ? Tone.brand : Tone.neutral),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: controller,
        builder: (context, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AppTextField(
            controller: controller.email,
            hint: 'your@email.com',
            keyboard: TextInputType.emailAddress,
            autocorrect: false,
            action: TextInputAction.done,
            error: controller.emailError,
            onChanged: (_) => controller.touch(),
          ),
          const SizedBox(height: 12),
          _choice(
            checked: controller.requiredChoice,
            label: requiredChoiceLabel,
            tag: 'Always included',
            required: true,
            onTap: null, // locked on: it is the subscription itself
          ),
          if (controller.reminder != null) ...[
            const SizedBox(height: 10),
            _choice(checked: controller.remind, label: reminderChoiceLabel, tag: 'Optional', required: false, onTap: controller.toggleRemind),
          ],
          const SizedBox(height: 10),
          _choice(checked: controller.atd, label: atdChoiceLabel, tag: 'Optional', required: false, onTap: controller.toggleAtd),
          if (controller.serverError != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Semantics(liveRegion: true, child: Text(controller.serverError!, style: AppText.small.copyWith(color: AppColors.danger))),
            ),
        ]),
      );
}
