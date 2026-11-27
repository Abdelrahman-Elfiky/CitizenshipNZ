import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/providers.dart';
import '../../../core/utils/links.dart';
import '../../../core/widgets/blocks_view.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/pages.dart';

class UpdateDetailScreen extends ConsumerWidget {
  const UpdateDetailScreen({super.key, required this.slug});
  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(contentProvider).requireValue.update(slug);
    if (u == null) {
      return StackPage(title: 'Update not found', children: [
        EmptyState(
            icon: Icons.help_outline_rounded,
            title: 'Update not found',
            message: 'This update is not available in the app.',
            actionLabel: 'All updates',
            onAction: () => context.go('/learn')),
      ]);
    }
    final official = u.sources.firstOrNull;
    return StackPage(
      title: u.category,
      gap: 20,
      children: [
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            AppBadge(u.category),
            const SizedBox(width: 10),
            Text(u.dateLabel, style: AppText.small)
          ]),
          const SizedBox(height: 12),
          Semantics(header: true, child: Text(u.title, style: AppText.h1)),
          const SizedBox(height: 8),
          Text('Source: ${u.source}', style: AppText.small),
        ]),
        Callout(
            kind: CalloutKind.cream,
            child: Text(
                'A summary of an official announcement as at ${u.dateLabel}. Check the original release before acting.',
                style: AppText.small.copyWith(color: AppColors.amber))),
        BlocksView(u.blocks),
        if (u.sources.isNotEmpty)
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SectionHeader('Official sources'),
            const SizedBox(height: 12),
            AppCard(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final s in u.sources)
                      AppButton(
                          label: s.label.length > 80
                              ? '${s.label.substring(0, 78)}...'
                              : s.label,
                          kind: ButtonKind.ghost,
                          compact: true,
                          icon: Icons.open_in_new_rounded,
                          onPressed: () => openExternal(s.url)),
                  ]),
            ),
          ]),
        if (official != null)
          AppButton(
              label: 'Read the original release',
              icon: Icons.open_in_new_rounded,
              onPressed: () => openExternal(official.url)),
        AppButton(
            label: 'See my dashboard',
            kind: ButtonKind.secondary,
            onPressed: () => context.go('/dashboard')),
      ],
    );
  }
}
