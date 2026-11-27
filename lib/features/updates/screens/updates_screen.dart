import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/providers.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/controls.dart';
import '../../../core/widgets/pages.dart';
import '../widgets/update_card.dart';

class UpdatesScreen extends ConsumerStatefulWidget {
  const UpdatesScreen({super.key});

  @override
  ConsumerState<UpdatesScreen> createState() => _UpdatesScreenState();
}

class _UpdatesScreenState extends ConsumerState<UpdatesScreen> {
  String _cat = 'all';

  @override
  Widget build(BuildContext context) {
    final updates = ref.watch(contentProvider).requireValue.updates;
    final cats = {for (final u in updates) u.category}.toList();
    final list = [
      for (final u in updates)
        if (_cat == 'all' || u.category == _cat) u
    ];
    return StackPage(
      title: 'Updates',
      children: [
        const Text(
            'Summaries of Beehive and Department of Internal Affairs announcements that affect your citizenship or residence pathway.',
            style: AppText.body),
        Callout(
          kind: CalloutKind.cream,
          child: Text(
            'Each update summarises a public government announcement and links to the original release. This is general information, not immigration advice. Dates are the announcement dates, not live news.',
            style: AppText.small.copyWith(color: AppColors.amber, height: 1.5),
          ),
        ),
        ChipRow(children: [
          AppChip(
              label: 'All',
              active: _cat == 'all',
              onTap: () => setState(() => _cat = 'all')),
          for (final c in cats)
            AppChip(
                label: c,
                active: _cat == c,
                onTap: () => setState(() => _cat = c)),
        ]),
        if (list.isEmpty)
          EmptyState(
              icon: Icons.search_off_rounded,
              title: 'No updates',
              message: 'There are no updates in this category.',
              actionLabel: 'Show all',
              onAction: () => setState(() => _cat = 'all'))
        else
          for (final u in list)
            UpdateCard(
                update: u, onTap: () => context.push('/updates/${u.slug}')),
        AppButton(
            label: 'See my dashboard',
            onPressed: () => context.go('/dashboard')),
      ],
    );
  }
}
