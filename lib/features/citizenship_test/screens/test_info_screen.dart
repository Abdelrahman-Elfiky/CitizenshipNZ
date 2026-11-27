import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/constants/site.dart';
import '../../../core/providers.dart';
import '../../../core/utils/blocks_util.dart';
import '../../../core/utils/links.dart';
import '../../../core/widgets/accordion.dart';
import '../../../core/widgets/blocks_view.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/pages.dart';
import '../../calculator/services/dates.dart';

const _facts = <(String, String, bool)>[
  ('Starts', 'Late 2027. DIA will confirm the exact date in 2027.', true),
  ('Who sits it', 'Most citizenship-by-grant applicants aged 16 to 64.', true),
  ('Format', '20 multiple-choice questions, in English, sat in person.', true),
  ('Pass mark', 'At least 15 out of 20 (75%).', true),
  (
    'Retakes',
    '3 attempts, a wait of at least 30 working days, then up to 3 more.',
    true
  ),
  (
    'Fee',
    'Charged for each attempt (agreed by Cabinet in July 2026). The amount has not been set.',
    false
  ),
];

/// Citizenship test information: at-a-glance facts (confirmed vs not yet announced) plus the full guide as sections.
class TestInfoScreen extends ConsumerWidget {
  const TestInfoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(contentProvider).requireValue;
    final sections = splitSections(c.test.blocks);
    final intro = sections.where((s) => s.title == null).firstOrNull;
    final rest = sections
        .where((s) => s.title != null && s.title != 'In this guide')
        .toList();

    return StackPage(
      title: 'Citizenship test',
      gap: 20,
      children: [
        Reveal(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const AppBadge('Announced · not yet in force', tone: Tone.warning),
            const SizedBox(height: 12),
            Semantics(
                header: true,
                child: const Text(
                    "NZ citizenship test 2027: what's confirmed and how to prepare",
                    style: AppText.h1)),
            const SizedBox(height: 8),
            Text(
                'Last reviewed ${c.test.reviewed == null ? '' : formatLong(c.test.reviewed!)} · Details may change before the test starts.',
                style: AppText.small),
            const SizedBox(height: 12),
            Callout(
              kind: CalloutKind.cream,
              title: 'Not an active requirement yet',
              child: Text(
                'The test is planned for late 2027. It will not apply to anyone who applies before it becomes a requirement, and it is not retrospective. Nothing on this screen is a current requirement today.',
                style:
                    AppText.small.copyWith(color: AppColors.amber, height: 1.5),
              ),
            ),
            const SizedBox(height: 12),
            AppButton(
                label: 'Start the practice test',
                icon: Icons.school_rounded,
                onPressed: () => context.push('/practice')),
          ]),
        ),
        Reveal(
          index: 1,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SectionHeader('The test at a glance'),
            const SizedBox(height: 12),
            AppCard(
              child: Column(children: [
                for (var i = 0; i < _facts.length; i++)
                  Container(
                    padding: EdgeInsets.only(top: i == 0 ? 0 : 12, bottom: 12),
                    decoration: BoxDecoration(
                        border: i == _facts.length - 1
                            ? null
                            : const Border(
                                bottom: BorderSide(color: AppColors.line))),
                    child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(_facts[i].$1.toUpperCase(),
                                      style: AppText.label),
                                  const SizedBox(height: 2),
                                  Text(_facts[i].$2, style: AppText.bodyStrong),
                                ]),
                          ),
                          const SizedBox(width: 8),
                          AppBadge(
                              _facts[i].$3 ? 'Confirmed' : 'Not yet announced',
                              tone: _facts[i].$3 ? Tone.success : Tone.warning),
                        ]),
                  ),
              ]),
            ),
          ]),
        ),
        if (intro != null) BlocksView(intro.blocks.take(3).toList()),
        const SectionHeader('Read the full guide',
            subtitle: 'Tap a section to expand it.'),
        for (var i = 0; i < rest.length; i++)
          Accordion(
              key: ValueKey(rest[i].title),
              title: rest[i].title!,
              initiallyOpen: i == 0,
              child: BlocksView(rest[i].blocks)),
        AppCard(
          kind: CardKind.brand,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
                'Practice with ${c.bank.questions.length} unofficial sample questions across the 7 topic areas. Each answer links to its official source.',
                style:
                    AppText.small.copyWith(color: AppColors.body, height: 1.5)),
            const SizedBox(height: 12),
            AppButton(
                label: 'Start the practice test',
                onPressed: () => context.push('/practice')),
            const SizedBox(height: 8),
            AppButton(
                label: 'Official test page on govt.nz',
                kind: ButtonKind.secondary,
                icon: Icons.open_in_new_rounded,
                onPressed: () => openExternal(Site.govtTest)),
          ]),
        ),
        const IndependenceNotice(compact: true),
      ],
    );
  }
}
