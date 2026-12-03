import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../app/theme/app_typography.dart';

const double maxContentWidth = 640;

/// Body for screens under a normal app bar: scrollable, centred, with an optional pinned footer.
class StackPage extends StatelessWidget {
  const StackPage(
      {super.key,
      required this.title,
      required this.children,
      this.footer,
      this.actions,
      this.gap = AppSpace.lg,
      this.scrollable = true,
      this.leading});
  final String title;
  final List<Widget> children;
  final Widget? footer;
  final List<Widget>? actions;
  final Widget? leading;
  final double gap;
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final body = scrollable
        ? ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            // the bottom inset (system bar, or the floating navigation bar) is scroll space, not a blank strip
            padding: EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.lg, AppSpace.lg,
                AppSpace.xxxl + (footer == null ? MediaQuery.paddingOf(context).bottom : 0)),
            children: [
              for (var i = 0; i < children.length; i++)
                Padding(
                    padding: EdgeInsets.only(top: i == 0 ? 0 : gap),
                    child: children[i])
            ],
          )
        : Padding(
            padding: const EdgeInsets.all(AppSpace.lg),
            child: Column(children: children));
    return Scaffold(
      appBar: AppBar(title: Text(title), actions: actions, leading: leading),
      body: SafeArea(
        bottom: footer == null && !scrollable,
        child: Center(
            child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: maxContentWidth),
                child: body)),
      ),
      bottomNavigationBar: footer == null
          ? null
          : Container(
              decoration: const BoxDecoration(
                  color: AppColors.surface,
                  border: Border(top: BorderSide(color: AppColors.line))),
              padding: const EdgeInsets.fromLTRB(
                  AppSpace.lg, AppSpace.md, AppSpace.lg, AppSpace.md),
              child: SafeArea(
                  top: false,
                  child: Center(
                      heightFactor: 1,
                      child: ConstrainedBox(
                          constraints:
                              const BoxConstraints(maxWidth: maxContentWidth),
                          child: footer))),
            ),
    );
  }
}

/// Body for bottom-tab screens: a light header (kicker, title, subtitle) followed by content on the page background.
class TabPage extends StatelessWidget {
  const TabPage(
      {super.key,
      this.kicker,
      required this.title,
      this.subtitle,
      required this.children,
      this.heroExtra,
      this.gap = AppSpace.lg,
      this.showBack = false});
  final String? kicker;
  final String title;
  final String? subtitle;
  final Widget? heroExtra;
  final List<Widget> children;
  final double gap;

  /// Show a back arrow in the hero (for tab-style pages opened on top of the tabs).
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent),
      child: ListView(
        padding: EdgeInsets.zero,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          Container(
            padding: EdgeInsets.fromLTRB(AppSpace.lg, MediaQuery.paddingOf(context).top + AppSpace.xl, AppSpace.lg, AppSpace.md),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: maxContentWidth),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (showBack)
                      Transform.translate(
                        offset: const Offset(-12, -8),
                        child: IconButton(tooltip: 'Back', icon: const Icon(Icons.arrow_back_rounded, color: AppColors.nav), onPressed: () => Navigator.of(context).maybePop()),
                      ),
                    if (kicker != null) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(kicker!.toUpperCase(), style: AppText.label.copyWith(color: AppColors.muted))),
                    Semantics(header: true, child: Text(title, style: AppText.h1)),
                    if (subtitle != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(subtitle!, style: AppText.small)),
                    if (heroExtra != null) Padding(padding: const EdgeInsets.only(top: AppSpace.lg), child: heroExtra),
                  ]),
                ),
              ),
            ),
          ),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: maxContentWidth),
              child: Padding(
                padding: EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.md, AppSpace.lg,
                    AppSpace.xxxl + MediaQuery.paddingOf(context).bottom),
                child: Column(children: [
                  for (var i = 0; i < children.length; i++)
                    Padding(
                        padding: EdgeInsets.only(top: i == 0 ? 0 : gap),
                        child: children[i])
                ]),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A grid of tiles laid out in rows that size themselves to the tallest tile in each row, so content
/// never overflows at any text size or screen width (fixed heights and aspect ratios clip text).
class TileGrid extends StatelessWidget {
  const TileGrid(
      {super.key, required this.children, this.columns = 2, this.spacing = 12});
  final List<Widget> children;
  final int columns;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += columns) {
      final slice = children.skip(i).take(columns).toList();
      rows.add(Padding(
        padding: EdgeInsets.only(top: i == 0 ? 0 : spacing),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var c = 0; c < columns; c++) ...[
              if (c > 0) SizedBox(width: spacing),
              Expanded(
                  child: c < slice.length ? slice[c] : const SizedBox.shrink()),
            ],
          ]),
        ),
      ));
    }
    return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
  }
}
