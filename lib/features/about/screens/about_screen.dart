import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_typography.dart';
import '../../../core/models/content.dart';
import '../../../core/providers.dart';
import '../../../core/widgets/blocks_view.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/pages.dart';

class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final about = ref.watch(contentProvider).requireValue.about;
    // The website's own "Disclaimer" section is replaced by the shared notice below so it is not shown twice.
    final idx = about.blocks
        .indexWhere((b) => b.type == BlockType.h2 && b.text == 'Disclaimer');
    final blocks = idx >= 0 ? about.blocks.sublist(0, idx) : about.blocks;
    return StackPage(
      title: 'About',
      gap: 20,
      children: [
        Semantics(header: true, child: Text(about.title, style: AppText.h1)),
        BlocksView(blocks),
        const IndependenceNotice(),
        AppCard(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Keep exploring', style: AppText.title),
            const SizedBox(height: 12),
            AppButton(
                label: 'Contact us', onPressed: () => context.push('/contact')),
            const SizedBox(height: 8),
            AppButton(
                label: 'Browse guides',
                kind: ButtonKind.secondary,
                onPressed: () => context.push('/guides')),
            const SizedBox(height: 8),
            AppButton(
                label: 'Read the FAQ',
                kind: ButtonKind.secondary,
                onPressed: () => context.push('/faq')),
          ]),
        ),
      ],
    );
  }
}
