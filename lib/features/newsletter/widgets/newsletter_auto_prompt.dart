import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/lead_service.dart';
import '../services/newsletter_state.dart';
import 'newsletter_sheet.dart';

/// Offers the email sign-up once, after the person has been looking at their eligibility result for a while.
///
/// This is the app's version of the website's "second chance" popup (index.html `armSecondChance`): the website
/// shows its sign-up popup once per session, a few seconds after a calculator result is on screen (at least 1.5 s,
/// aiming for 8 s after the result appeared), and never to someone who already signed up. Here the result is the
/// dashboard's eligibility figures. The sheet only opens when this screen is the one in front, and never
/// subscribes anyone: it asks, and the person chooses.
class NewsletterAutoPrompt extends ConsumerStatefulWidget {
  const NewsletterAutoPrompt({super.key, this.delay = const Duration(seconds: 8), this.transport});
  final Duration delay;
  final LeadTransport? transport;

  @override
  ConsumerState<NewsletterAutoPrompt> createState() => _NewsletterAutoPromptState();
}

class _NewsletterAutoPromptState extends ConsumerState<NewsletterAutoPrompt> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _arm();
  }

  void _arm() {
    _timer?.cancel();
    if (!ref.read(newsletterProvider.notifier).refreshed().canAutoPrompt) return;
    _timer = Timer(widget.delay, _fire);
  }

  void _fire() {
    if (!mounted) return;
    final route = ModalRoute.of(context);
    // Another tab or screen is in front: look again later rather than interrupting it.
    if (!TickerMode.of(context) || (route != null && !route.isCurrent)) {
      _arm();
      return;
    }
    openNewsletterSheet(context, ref, auto: true, transport: widget.transport);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
