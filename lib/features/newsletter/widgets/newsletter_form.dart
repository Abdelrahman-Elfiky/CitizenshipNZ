import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/services/lead_service.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/constants/site.dart';
import '../../../core/utils/links.dart';
import '../../../core/widgets/controls.dart';
import '../../calculator/models/presence.dart';
import '../../calculator/services/dates.dart';

/// The two choices, with the website's own wording (lead-capture.js and index.html `offer()`).
///
/// Not yet eligible (there is a future date): one required line without a checkbox,
/// "Citizenship application reminders and DIA rule updates", plus the optional Across The Ditch checkbox.
///
/// Otherwise (eligible now, or no date):
///
/// 1. Always included (pre-ticked and locked): "The application checklist (PDF) and DIA rule updates". On the website this is the offer
///    `lists: ['checklist', 'rule_alerts']` (checklist email CNZ-TX-02 and the DIA rule-update list).
/// 2. Optional, unticked by default and freely changeable: "Yes, send me Across The Ditch: ..." (`across_the_ditch`), the website's opt-in checkbox.
const requiredChoiceLabel = 'The application checklist (PDF) and DIA rule updates';
const atdChoiceLabel = 'Yes, send me Across The Ditch: the money moves new Kiwis wish they knew sooner';

/// The lists `save_lead.php` receives for the required choice, and for the optional one.
const requiredChoiceLists = ['checklist', 'rule_alerts'];
const atdChoiceList = 'across_the_ditch';

/// The required line for someone who is not yet eligible. Subscribing is agreeing to it, so it has no checkbox.
const reminderChoiceLabel = 'Citizenship application reminders and DIA rule updates';

/// Shown under that form: the reminders cannot be scheduled without these details.
const reminderDataNotice = 'Signing up sends your residency date and trips so we can time your reminders.';

/// What `save_lead.php` needs to schedule reminders (the same `extra` keys the website's calculator sends).
class ReminderDetails {
  const ReminderDetails({required this.earliestIso, required this.residencyIso, required this.trips, required this.daysToGo});
  final int daysToGo;

  /// The website's lists: a "before your date" reminder only when there is still time for one (more than 8 days).
  List<String> get lists => [if (daysToGo > 8) 'reminder', 'eligible_email', 'citizenship_updates'];
  final String earliestIso;
  final String residencyIso;
  final List<Trip> trips;

  /// Null unless the calculator found an earliest date that is still ahead.
  static ReminderDetails? from(EligibilityResult? result, List<Trip> trips) {
    final earliest = result?.earliestIso;
    if (result == null || earliest == null || result.status != EligibilityStatus.eligibleLater) return null;
    return ReminderDetails(earliestIso: earliest, residencyIso: result.visaIso, trips: trips, daysToGo: daysBetween(result.todayIso, earliest));
  }

  Map<String, Object?> toExtra() => {
        'earliest_date': earliestIso,
        'eligible_now': false,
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
  NewsletterFormController({String prefillEmail = '', required this.placement, this.extra = const {}, this.reminder, this.eligibleNow = false, this.transport})
      : email = TextEditingController(text: prefillEmail);

  final TextEditingController email;
  final String placement;
  final Map<String, Object?> extra;
  final LeadTransport? transport;

  /// Already eligible: the required item is shown as an acknowledgement (a tick), not as a checkbox.
  final bool eligibleNow;

  /// Set only when the person is not yet eligible; the form then becomes the website's reminder form.
  final ReminderDetails? reminder;

  /// The required part is always on and cannot be switched off; the optional Across The Ditch opt-in starts unticked.
  final bool requiredChoice = true;
  bool atd = false;

  /// What is sent to `save_lead.php`: the required lists for this person, plus `across_the_ditch` only when ticked.
  List<String> get lists => [...reminder?.lists ?? requiredChoiceLists, if (atd) atdChoiceList];

  /// The calculator details leave the phone only with a reminder sign-up.
  Map<String, Object?> get payload => {...extra, ...?reminder?.toExtra()};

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
String successMessage(NewsletterFormController c) => c.reminder != null
    ? 'Check your inbox. If you already had a reminder for a different date, use the link in our email to confirm the new one. You can unsubscribe from any email.'
    : 'Check your inbox for a confirmation email. You can unsubscribe from any email.';

/// The one form design for everyone: a heading, the required item (a tick, no checkbox), the optional Across The
/// Ditch checkbox, the email field and the small print. Only the words differ with eligibility.
class NewsletterFields extends StatelessWidget {
  const NewsletterFields({super.key, required this.controller});
  final NewsletterFormController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: controller,
        builder: (context, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: _form(context),
        ),
      );

  Widget _emailField() => AppTextField(
        controller: controller.email,
        hint: 'your@email.com',
        keyboard: TextInputType.emailAddress,
        autocorrect: false,
        action: TextInputAction.done,
        error: controller.emailError,
        onChanged: (_) => controller.touch(),
      );

  List<Widget> _error() => [
        if (controller.serverError != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Semantics(liveRegion: true, child: Text(controller.serverError!, style: AppText.small.copyWith(color: AppColors.danger))),
          ),
      ];

  String get _heading {
    final r = controller.reminder;
    if (r != null) return 'Remind me about ${formatLong(r.earliestIso)}:';
    return controller.eligibleNow ? 'Get the free application checklist:' : "Sign up and you'll get:";
  }

  List<Widget> _form(BuildContext context) => [
        Semantics(header: true, child: Text(_heading, style: AppText.title)),
        const SizedBox(height: 12),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const ExcludeSemantics(child: Icon(Icons.check_rounded, size: 22, color: AppColors.brand)),
          const SizedBox(width: 10),
          Expanded(child: Text(controller.reminder == null ? requiredChoiceLabel : reminderChoiceLabel, style: AppText.bodyStrong)),
        ]),
        const SizedBox(height: 8),
        Semantics(
          container: true,
          checked: controller.atd,
          label: '$atdChoiceLabel. Optional.',
          onTap: controller.toggleAtd,
          child: ExcludeSemantics(
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadii.md),
              onTap: controller.toggleAtd,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  AppCheckbox(checked: controller.atd),
                  const SizedBox(width: 10),
                  const Expanded(child: Text(atdChoiceLabel, style: AppText.body)),
                ]),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        _emailField(),
        ..._error(),
        const SizedBox(height: 10),
        Text('${controller.reminder == null ? '' : '$reminderDataNotice '}Free. Unsubscribe anytime.', style: AppText.small),
        InkWell(
          onTap: () => openExternal('${Site.baseUrl}/privacy'),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text('Privacy Policy', style: AppText.small.copyWith(color: AppColors.brand, decoration: TextDecoration.underline)),
          ),
        ),
      ];
}
