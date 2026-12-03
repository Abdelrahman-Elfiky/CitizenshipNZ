import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../features/about/screens/about_screen.dart';
import '../features/account/screens/account_screens.dart';
import '../features/account/screens/welcome_screen.dart';
import '../features/about/screens/contact_screen.dart';
import '../features/about/screens/legal_screens.dart';
import '../features/about/screens/links_screen.dart';
import '../features/about/screens/settings_screen.dart';
import '../features/calculator/screens/trip_screen.dart';
import '../features/checklist/screens/checklist_screen.dart';
import '../features/citizenship_test/screens/test_info_screen.dart';
import '../features/dashboard/screens/dashboard_screen.dart';
import '../features/faq/screens/faq_screen.dart';
import '../features/guides/screens/guide_detail_screen.dart';
import '../features/guides/screens/guides_screen.dart';
import '../features/home/screens/learn_screen.dart';
import '../features/home/screens/splash_screen.dart';
import '../features/onboarding/screens/onboarding_screen.dart';
import '../features/practice_test/screens/practice_setup_screen.dart';
import '../features/practice_test/screens/quiz_results_screen.dart';
import '../features/practice_test/screens/quiz_review_screen.dart';
import '../features/practice_test/screens/quiz_screen.dart';
import '../features/profile/screens/profile_screen.dart';
import '../features/profile/screens/residency_screen.dart';
import '../features/travel/screens/travel_history_screen.dart';
import '../features/travel/screens/travel_planner_screen.dart';
import '../features/updates/screens/update_detail_screen.dart';
import '../features/updates/screens/updates_screen.dart';
import 'shell.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

/// Screens that work before onboarding is finished (the setup flow itself needs the trip form).
const _openBeforeOnboarding = [
  '/',
  '/onboarding',
  '/trip',
  '/privacy',
  '/terms',
  '/about',
  '/contact',
  '/links',
  '/welcome',
  '/account/register',
  '/account/sign-in',
  '/account/forgot'
];

Page<void> _fade(GoRouterState s, Widget child) => CustomTransitionPage<void>(
      key: s.pageKey,
      child: child,
      transitionDuration: const Duration(milliseconds: 300),
      transitionsBuilder: (_, a, __, c) => FadeTransition(
          opacity: CurvedAnimation(parent: a, curve: Curves.easeOut), child: c),
    );

/// [isOnboarded] is read on every navigation; [refresh] fires when it changes (for example after a profile reset),
/// so the app returns to setup by itself and a finished profile never sees setup again.
GoRouter buildRouter(
        {required bool Function() isOnboarded, required Listenable refresh, bool Function()? needsWelcome}) =>
    GoRouter(
      navigatorKey: rootNavigatorKey,
      initialLocation: '/',
      refreshListenable: refresh,
      redirect: (context, state) {
        final path = state.uri.path;
        if (path == '/') return null; // the splash decides
        final onboarded = isOnboarded();
        // A first launch with no mode chosen starts at the welcome screen; existing users never see it.
        final welcome = !onboarded && (needsWelcome?.call() ?? false);
        if (!onboarded && !_openBeforeOnboarding.contains(path)) {
          return welcome ? '/welcome' : '/onboarding';
        }
        if (welcome && path == '/onboarding') return '/welcome';
        if (!welcome && path == '/welcome') return onboarded ? '/dashboard' : '/onboarding';
        if (onboarded && path == '/onboarding') return '/dashboard';
        return null;
      },
      routes: [
        GoRoute(
            path: '/', pageBuilder: (c, s) => _fade(s, const SplashScreen())),
        GoRoute(
            path: '/welcome',
            pageBuilder: (c, s) => _fade(s, const AccountWelcomeScreen())),
        GoRoute(
            path: '/onboarding',
            pageBuilder: (c, s) => _fade(s, const OnboardingScreen())),
        StatefulShellRoute.indexedStack(
          builder: (context, state, shell) => AppShell(shell: shell),
          branches: [
            StatefulShellBranch(routes: [
              GoRoute(
                  path: '/dashboard',
                  builder: (c, s) => const DashboardScreen())
            ]),
            StatefulShellBranch(routes: [
              GoRoute(
                  path: '/history',
                  builder: (c, s) => const TravelHistoryScreen())
            ]),
            StatefulShellBranch(routes: [
              GoRoute(
                  path: '/planner',
                  builder: (c, s) => const TravelPlannerScreen())
            ]),
            StatefulShellBranch(routes: [
              GoRoute(path: '/learn', builder: (c, s) => const LearnScreen())
            ]),
            StatefulShellBranch(routes: [
              GoRoute(
                  path: '/profile', builder: (c, s) => const ProfileScreen())
            ]),
          ],
        ),
        GoRoute(
          path: '/trip',
          parentNavigatorKey: rootNavigatorKey,
          pageBuilder: (c, s) => MaterialPage<void>(
            key: s.pageKey,
            fullscreenDialog: true,
            child: TripScreen(
                tripId: s.uri.queryParameters['id'],
                planned: s.uri.queryParameters['planned'] == '1'),
          ),
        ),
        for (final (path, form) in const [
          ('/account/register', AccountForm.register),
          ('/account/sign-in', AccountForm.signIn),
          ('/account/forgot', AccountForm.forgotPassword),
        ])
          GoRoute(path: path, parentNavigatorKey: rootNavigatorKey, builder: (c, s) => AccountFormScreen(form: form)),
        GoRoute(
            path: '/residency',
            parentNavigatorKey: rootNavigatorKey,
            builder: (c, s) => ResidencyScreen(isNew: s.uri.queryParameters['new'] == '1')),
        GoRoute(
            path: '/checklist',
            parentNavigatorKey: rootNavigatorKey,
            builder: (c, s) => const ChecklistScreen()),
        GoRoute(
            path: '/test-info',
            parentNavigatorKey: rootNavigatorKey,
            builder: (c, s) => const TestInfoScreen()),
        GoRoute(
            path: '/practice',
            parentNavigatorKey: rootNavigatorKey,
            builder: (c, s) => const PracticeSetupScreen()),
        GoRoute(
            path: '/practice/quiz',
            parentNavigatorKey: rootNavigatorKey,
            builder: (c, s) => const QuizScreen()),
        GoRoute(
            path: '/practice/results',
            parentNavigatorKey: rootNavigatorKey,
            builder: (c, s) => const QuizResultsScreen()),
        GoRoute(
          path: '/practice/review',
          parentNavigatorKey: rootNavigatorKey,
          builder: (c, s) => QuizReviewScreen(
              initialFilter: s.uri.queryParameters['filter'] == 'all'
                  ? ReviewFilter.all
                  : ReviewFilter.wrong),
        ),
        GoRoute(
            path: '/guides',
            parentNavigatorKey: rootNavigatorKey,
            builder: (c, s) => const GuidesScreen()),
        GoRoute(
            path: '/guides/:slug',
            parentNavigatorKey: rootNavigatorKey,
            builder: (c, s) =>
                GuideDetailScreen(slug: s.pathParameters['slug']!)),
        GoRoute(
            path: '/faq',
            parentNavigatorKey: rootNavigatorKey,
            builder: (c, s) => const FaqScreen()),
        GoRoute(
            path: '/updates',
            parentNavigatorKey: rootNavigatorKey,
            builder: (c, s) => const UpdatesScreen()),
        GoRoute(
            path: '/updates/:slug',
            parentNavigatorKey: rootNavigatorKey,
            builder: (c, s) =>
                UpdateDetailScreen(slug: s.pathParameters['slug']!)),
        GoRoute(
            path: '/about',
            parentNavigatorKey: rootNavigatorKey,
            builder: (c, s) => const AboutScreen()),
        GoRoute(
            path: '/contact',
            parentNavigatorKey: rootNavigatorKey,
            builder: (c, s) => const ContactScreen()),
        GoRoute(
            path: '/settings',
            parentNavigatorKey: rootNavigatorKey,
            builder: (c, s) => const SettingsScreen()),
        GoRoute(
            path: '/privacy',
            parentNavigatorKey: rootNavigatorKey,
            builder: (c, s) => const PrivacyScreen()),
        GoRoute(
            path: '/terms',
            parentNavigatorKey: rootNavigatorKey,
            builder: (c, s) => const TermsScreen()),
        GoRoute(
            path: '/links',
            parentNavigatorKey: rootNavigatorKey,
            builder: (c, s) => const LinksScreen()),
      ],
    );
