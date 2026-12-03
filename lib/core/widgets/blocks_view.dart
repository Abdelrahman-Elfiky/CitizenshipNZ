import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../app/theme/app_typography.dart';
import '../models/content.dart';
import '../providers.dart';
import '../utils/links.dart';
import 'cards.dart';

/// Inline rich text with tappable links (in-app routes navigate, others open the browser).
class RichSegs extends ConsumerStatefulWidget {
  const RichSegs(this.segs, {super.key, this.style, this.visibleChars});
  final List<Seg> segs;
  final TextStyle? style;

  /// Only this many characters are painted (the rest are transparent but still take their space). Null shows all.
  final int? visibleChars;

  @override
  ConsumerState<RichSegs> createState() => _RichSegsState();
}

class _RichSegsState extends ConsumerState<RichSegs> {
  final List<TapGestureRecognizer> _recognizers = [];

  void _disposeRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  TapGestureRecognizer _recognizerFor(String href, AppContent content) {
    final r = TapGestureRecognizer()
      ..onTap = () => followLink(context, href, content);
    _recognizers.add(r);
    return r;
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _disposeRecognizers();
    final content = ref.read(contentProvider).valueOrNull;
    final base = widget.style ?? AppText.body;
    var left = widget.visibleChars;
    const hidden = TextStyle(color: Colors.transparent, decorationColor: Colors.transparent);
    List<InlineSpan>? split(String text) {
      final n = left;
      if (n == null) return null;
      final cut = n.clamp(0, text.length);
      left = n - cut;
      if (cut == text.length) return null;
      return [TextSpan(text: text.substring(0, cut)), TextSpan(text: text.substring(cut), style: hidden)];
    }

    InlineSpan span(Seg s) {
      final parts = split(s.text);
      return TextSpan(
            text: parts == null ? s.text : null,
            children: parts,
            style: s.href != null
                ? const TextStyle(
                    color: AppColors.brand,
                    fontWeight: FontWeight.w600,
                    decoration: TextDecoration.underline)
                : (s.bold
                    ? const TextStyle(
                        fontWeight: FontWeight.w700, color: AppColors.text)
                    : null),
            recognizer: parts == null && s.href != null && content != null
                ? _recognizerFor(s.href!, content)
                : null,
          );
    }

    return Text.rich(TextSpan(style: base, children: [for (final s in widget.segs) span(s)]));
  }
}

/// Renders structured article content. One template serves every guide, FAQ answer and update.
class BlocksView extends StatelessWidget {
  const BlocksView(this.blocks, {super.key});
  final List<Block> blocks;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < blocks.length; i++)
            Padding(
                padding:
                    EdgeInsets.only(top: i == 0 ? 0 : _gapBefore(blocks[i])),
                child: _one(blocks[i]))
        ],
      );

  double _gapBefore(Block b) => switch (b.type) {
        BlockType.h2 => 24,
        BlockType.h3 => 14,
        _ => 12,
      };

  Widget _one(Block b) {
    switch (b.type) {
      case BlockType.h2:
        return Semantics(header: true, child: Text(b.text, style: AppText.h2));
      case BlockType.h3:
        return Semantics(header: true, child: Text(b.text, style: AppText.h3));
      case BlockType.p:
        return RichSegs(b.segs);
      case BlockType.quote:
        return Container(
          padding: const EdgeInsets.only(left: 12),
          decoration: const BoxDecoration(
              border:
                  Border(left: BorderSide(color: AppColors.brand, width: 3))),
          child: RichSegs(b.segs,
              style: AppText.body.copyWith(fontWeight: FontWeight.w500)),
        );
      case BlockType.ul:
      case BlockType.ol:
        return Column(children: [
          for (var i = 0; i < b.items.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child:
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(
                  width: 22,
                  child: Text(b.type == BlockType.ol ? '${i + 1}.' : '•',
                      style: AppText.body.copyWith(
                          color: AppColors.brand, fontWeight: FontWeight.w700)),
                ),
                Expanded(child: RichSegs(b.items[i])),
              ]),
            ),
        ]);
      case BlockType.table:
        return ClipRRect(
          borderRadius: BorderRadius.circular(AppRadii.md),
          child: Container(
            decoration: BoxDecoration(
                border: Border.all(color: AppColors.line),
                color: AppColors.surface),
            child: Column(children: [
              for (var r = 0; r < b.rows.length; r++)
                Container(
                  color: r == 0
                      ? AppColors.brandSoft
                      : (r.isOdd ? AppColors.field : AppColors.surface),
                  child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var c = 0; c < b.rows[r].length; c++)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: Text(b.rows[r][c],
                                  style: AppText.small.copyWith(
                                    color: r == 0
                                        ? AppColors.brand
                                        : (c == 0
                                            ? AppColors.text
                                            : AppColors.body),
                                    fontWeight: r == 0 || c == 0
                                        ? FontWeight.w700
                                        : FontWeight.w400,
                                  )),
                            ),
                          ),
                      ]),
                ),
            ]),
          ),
        );
      case BlockType.callout:
        return Callout(title: b.title, child: BlocksView(b.blocks));
    }
  }
}
