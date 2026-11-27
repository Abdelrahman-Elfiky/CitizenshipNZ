import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_typography.dart';
import '../../../core/providers.dart';
import '../../../core/utils/links.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/pages.dart';

class LinksScreen extends ConsumerWidget {
  const LinksScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = ref.watch(contentProvider).requireValue.links;
    return StackPage(
      title: 'Helpful links',
      gap: 20,
      children: [
        const Text(
            'Official New Zealand government sources and community resources. Links open in your browser.',
            style: AppText.body),
        for (final g in groups)
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Semantics(header: true, child: Text(g.title, style: AppText.h2)),
            const SizedBox(height: 12),
            for (final l in g.links)
              Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: ListRow(
                      icon: Icons.open_in_new_rounded,
                      title: l.title,
                      subtitle: l.desc.isEmpty ? null : l.desc,
                      onTap: () => openExternal(l.url))),
          ]),
        const IndependenceNotice(compact: true),
      ],
    );
  }
}
