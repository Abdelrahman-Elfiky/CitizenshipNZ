import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_theme.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/constants/site.dart';
import '../../../core/models/content.dart';
import '../../../core/providers.dart';
import '../../../core/utils/links.dart';
import '../../../core/widgets/accordion.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/controls.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/pages.dart';
import '../../../core/widgets/progress.dart';
import '../services/checklist_state.dart';

class ChecklistScreen extends ConsumerStatefulWidget {
  const ChecklistScreen({super.key});

  @override
  ConsumerState<ChecklistScreen> createState() => _ChecklistScreenState();
}

class _ChecklistScreenState extends ConsumerState<ChecklistScreen> {
  bool _celebrate = false;

  Future<void> _share(
      AppContent c, ChecklistState s, Progress p, Rect? origin) async {
    final lines = <String>[];
    for (final g in c.checklist) {
      lines.add(g.title);
      for (final i in g.itemsFor(s.method)) {
        lines.add('${s.checked.contains(i.id) ? '[x]' : '[ ]'} ${i.title}');
      }
      lines.add('');
    }
    // iOS anchors the share sheet to the tapped button and refuses to open it without that rectangle.
    await Share.share(
        'NZ citizenship document checklist (${p.done}/${p.total})\n\n${lines.join('\n')}',
        sharePositionOrigin: origin);
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(contentProvider).requireValue;
    final s = ref.watch(checklistProvider);
    final n = ref.read(checklistProvider.notifier);
    final p = overallProgress(c.checklist, s.method, s.checked);
    final complete = p.total > 0 && p.done == p.total;

    ref.listen<ChecklistState>(checklistProvider, (prev, next) {
      final was = prev == null
          ? false
          : (() {
              final pp =
                  overallProgress(c.checklist, prev.method, prev.checked);
              return pp.total > 0 && pp.done == pp.total;
            })();
      final now = (() {
        final pp = overallProgress(c.checklist, next.method, next.checked);
        return pp.total > 0 && pp.done == pp.total;
      })();
      if (now && !was) {
        HapticFeedback.mediumImpact();
        setState(() => _celebrate = true);
        Future<void>.delayed(const Duration(milliseconds: 1400), () {
          if (mounted) setState(() => _celebrate = false);
        });
      }
    });

    return Scaffold(
      body: TabPage(
        showBack: true,
        kicker: 'Free checklist',
        title: 'Your NZ citizenship document checklist',
        subtitle:
            'Everything an adult needs to get ready before applying for citizenship by grant. Your progress stays on this device.',
        children: [
          Reveal(
            child: AppCard(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('HOW ARE YOU APPLYING?', style: AppText.label),
                    const SizedBox(height: 10),
                    SegmentedTabs<ApplyMethod>(
                      value: s.method,
                      options: const [
                        (ApplyMethod.online, 'Online'),
                        (ApplyMethod.paper, 'By post or in person')
                      ],
                      onChanged: n.setMethod,
                    ),
                    const SizedBox(height: AppSpace.lg),
                    Row(children: [
                      Stack(alignment: Alignment.center, children: [
                        ProgressRing(
                            value: p.fraction,
                            size: 92,
                            stroke: 9,
                            color:
                                complete ? AppColors.success : AppColors.brand,
                            label: '${p.percent}%'),
                        if (_celebrate)
                          const SizedBox(
                              width: 160,
                              height: 160,
                              child: Celebration(count: 14, radius: 80)),
                      ]),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${p.done} of ${p.total} ready',
                                  style: AppText.h3),
                              const SizedBox(height: 8),
                              AppProgressBar(
                                  value: p.fraction,
                                  color: complete
                                      ? AppColors.success
                                      : AppColors.brand,
                                  semanticLabel: 'Overall checklist progress'),
                              const SizedBox(height: 6),
                              const Text('Saved on this device.',
                                  style: AppText.small),
                            ]),
                      ),
                    ]),
                    AnimatedSize(
                      duration: reduceMotion(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 220),
                      alignment: Alignment.topCenter,
                      child: complete
                          ? Padding(
                              padding: const EdgeInsets.only(top: AppSpace.lg),
                              child: Callout(
                                kind: CalloutKind.success,
                                title: "Everything's ready",
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                          'Check your date on the official DIA presence calculator, then apply.',
                                          style: AppText.small.copyWith(
                                              color: AppColors.success)),
                                      const SizedBox(height: 10),
                                      AppButton(
                                          label: 'Open DIA presence calculator',
                                          kind: ButtonKind.secondary,
                                          compact: true,
                                          fullWidth: false,
                                          onPressed: () => openExternal(
                                              Site.diaPresenceCalculator)),
                                    ]),
                              ),
                            )
                          : const SizedBox(width: double.infinity),
                    ),
                    const SizedBox(height: AppSpace.lg),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      Builder(
                        builder: (button) => AppButton(
                            label: 'Share list',
                            kind: ButtonKind.soft,
                            compact: true,
                            fullWidth: false,
                            icon: Icons.ios_share_rounded,
                            onPressed: () {
                              final box =
                                  button.findRenderObject() as RenderBox?;
                              _share(
                                  c,
                                  s,
                                  p,
                                  box == null
                                      ? null
                                      : box.localToGlobal(Offset.zero) &
                                          box.size);
                            }),
                      ),
                      AppButton(
                        label: 'Clear ticks',
                        kind: ButtonKind.danger,
                        compact: true,
                        fullWidth: false,
                        icon: Icons.delete_outline_rounded,
                        onPressed: p.done == 0 && s.notes.isEmpty
                            ? null
                            : () async {
                                final ok = await confirmAction(context,
                                    title: 'Clear all ticks?',
                                    message:
                                        'This unticks every item and removes your notes. It cannot be undone.',
                                    confirmLabel: 'Clear',
                                    destructive: true);
                                if (ok) n.clear();
                              },
                      ),
                    ]),
                  ]),
            ),
          ),
          for (var gi = 0; gi < c.checklist.length; gi++)
            _group(c.checklist[gi], gi, s, n),
          AppCard(
            kind: CardKind.brand,
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                'Based on govt.nz guidance "What to get ready before you apply for NZ citizenship" and the application form. Confirm the current fee and requirements on govt.nz before you pay.',
                style:
                    AppText.small.copyWith(color: AppColors.body, height: 1.5),
              ),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                AppButton(
                    label: 'Document guide',
                    kind: ButtonKind.secondary,
                    compact: true,
                    fullWidth: false,
                    onPressed: () => context.push('/guides/documents')),
                AppButton(
                    label: 'Requirements',
                    kind: ButtonKind.secondary,
                    compact: true,
                    fullWidth: false,
                    onPressed: () => context.push('/guides/requirements')),
              ]),
            ]),
          ),
          const IndependenceNotice(compact: true),
        ],
      ),
    );
  }

  Widget _group(
      ChecklistGroup g, int gi, ChecklistState s, ChecklistNotifier n) {
    final items = g.itemsFor(s.method);
    final p = groupProgress(g, s.method, s.checked);
    final done = p.total > 0 && p.done == p.total;
    return Accordion(
      key: ValueKey('${g.id}-${s.method.name}'),
      title: g.title,
      initiallyOpen: gi == 0,
      caption:
          '${p.done} of ${p.total}${g.optional ? ' · ${g.badge ?? 'If it applies'}' : ''}',
      leading: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
            color: done ? AppColors.success : AppColors.brandSoft,
            shape: BoxShape.circle),
        child: done
            ? const Icon(Icons.check_rounded, size: 20, color: Colors.white)
            : Text('${gi + 1}',
                style: AppText.label
                    .copyWith(color: AppColors.brand, letterSpacing: 0)),
      ),
      child: Column(children: [
        AppProgressBar(
            value: p.fraction, height: 5, semanticLabel: '${g.title} progress'),
        const SizedBox(height: 12),
        for (final it in items)
          Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _ItemRow(
                  item: it,
                  checked: s.checked.contains(it.id),
                  note: s.notes[it.id],
                  onToggle: () {
                    HapticFeedback.selectionClick();
                    n.toggle(it.id);
                  },
                  onNote: (t) => n.setNote(it.id, t))),
      ]),
    );
  }
}

class _ItemRow extends StatefulWidget {
  const _ItemRow(
      {required this.item,
      required this.checked,
      required this.note,
      required this.onToggle,
      required this.onNote});
  final ChecklistItem item;
  final bool checked;
  final String? note;
  final VoidCallback onToggle;
  final ValueChanged<String> onNote;

  @override
  State<_ItemRow> createState() => _ItemRowState();
}

class _ItemRowState extends State<_ItemRow> {
  late bool _noteOpen = widget.note != null;
  late final TextEditingController _c =
      TextEditingController(text: widget.note ?? '');

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final it = widget.item;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: widget.checked ? const Color(0xFFF5FBF7) : AppColors.field,
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(
            color: widget.checked ? const Color(0xFFBBE7C9) : AppColors.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Semantics(
          container: true,
          checked: widget.checked,
          label: it.title,
          hint: it.note,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadii.md),
            onTap: widget.onToggle,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child:
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                AppCheckbox(checked: widget.checked),
                const SizedBox(width: 12),
                Expanded(
                  child: ExcludeSemantics(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(it.title,
                              style: AppText.bodyStrong.copyWith(
                                  fontSize: 14.5,
                                  height: 1.4,
                                  color: widget.checked
                                      ? AppColors.muted
                                      : AppColors.text,
                                  decoration: widget.checked
                                      ? TextDecoration.lineThrough
                                      : null)),
                          if (it.note != null)
                            Padding(
                                padding: const EdgeInsets.only(top: 3),
                                child: Text(it.note!,
                                    style:
                                        AppText.small.copyWith(height: 1.4))),
                          if (it.variant != null)
                            Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: AppBadge(
                                    it.variant == ApplyMethod.online
                                        ? 'Online only'
                                        : 'Post / in person',
                                    tone: Tone.neutral)),
                        ]),
                  ),
                ),
              ]),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 50, bottom: 6),
          child: TextButton.icon(
            onPressed: () => setState(() => _noteOpen = !_noteOpen),
            icon: Icon(Icons.edit_note_rounded,
                size: 18,
                color: widget.note != null ? AppColors.brand : AppColors.muted),
            label: Text(widget.note != null ? 'Note' : 'Add note',
                style: AppText.small.copyWith(
                    color: widget.note != null
                        ? AppColors.brand
                        : AppColors.muted)),
          ),
        ),
        if (_noteOpen)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: TextField(
              controller: _c,
              onChanged: widget.onNote,
              minLines: 2,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              style: AppText.body.copyWith(color: AppColors.text),
              decoration: InputDecoration(
                hintText: 'Notes (for example where the document is)',
                hintStyle: AppText.small,
                filled: true,
                fillColor: AppColors.surface,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadii.sm),
                    borderSide: const BorderSide(color: AppColors.line)),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadii.sm),
                    borderSide: const BorderSide(color: AppColors.line)),
              ),
            ),
          ),
      ]),
    );
  }
}
