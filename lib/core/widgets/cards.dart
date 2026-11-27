import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../app/theme/app_typography.dart';
import '../constants/site.dart';
import 'buttons.dart';
import 'motion.dart';

enum CardKind { normal, flat, brand, cream, dark }

class AppCard extends StatelessWidget {
  const AppCard(
      {super.key,
      required this.child,
      this.kind = CardKind.normal,
      this.onTap,
      this.padding = const EdgeInsets.all(AppSpace.lg),
      this.semanticLabel});
  final Widget child;
  final CardKind kind;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final (bg, border, shadow) = switch (kind) {
      CardKind.normal => (AppColors.surface, AppColors.line, const <BoxShadow>[]),
      CardKind.flat => (AppColors.surface, AppColors.line, const <BoxShadow>[]),
      CardKind.brand => (
          AppColors.brandSoft,
          AppColors.brandLine,
          const <BoxShadow>[]
        ),
      CardKind.cream => (
          AppColors.cream,
          AppColors.creamLine,
          const <BoxShadow>[]
        ),
      CardKind.dark => (AppColors.nav, AppColors.nav, const <BoxShadow>[]),
    };
    final box = Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: border),
        boxShadow: shadow,
      ),
      child: child,
    );
    if (onTap == null) return box;
    return PressScale(
        onTap: onTap, scale: 0.985, semanticLabel: semanticLabel, child: box);
  }
}

enum Tone { brand, success, warning, danger, neutral }

({Color bg, Color fg}) toneColors(Tone t) => switch (t) {
      Tone.brand => (bg: AppColors.brandSoft, fg: AppColors.brand),
      Tone.success => (bg: AppColors.successSoft, fg: AppColors.success),
      Tone.warning => (bg: AppColors.warningSoft, fg: AppColors.warning),
      Tone.danger => (bg: AppColors.dangerSoft, fg: AppColors.danger),
      Tone.neutral => (bg: const Color(0xFFE9EDF3), fg: AppColors.muted),
    };

/// Rounded icon tile used for list rows, empty states and tiles, so icons look the same everywhere.
class IconBadge extends StatelessWidget {
  const IconBadge(this.icon,
      {super.key, this.tone = Tone.brand, this.size = 40, this.round = false});
  final IconData icon;
  final Tone tone;
  final double size;
  final bool round;

  @override
  Widget build(BuildContext context) {
    final c = toneColors(tone);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: round ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: round ? null : BorderRadius.circular(size * 0.32),
        color: c.bg,
      ),
      child: Icon(icon, size: size * 0.5, color: c.fg),
    );
  }
}

class AppBadge extends StatelessWidget {
  const AppBadge(this.label, {super.key, this.tone = Tone.brand});
  final String label;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final c = toneColors(tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration:
          BoxDecoration(color: c.bg, borderRadius: BorderRadius.circular(99)),
      child: Text(label.toUpperCase(),
          style: AppText.label
              .copyWith(color: c.fg, fontSize: 10.5, letterSpacing: 0.5)),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title,
      {super.key, this.subtitle, this.actionLabel, this.onAction});
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Semantics(header: true, child: Text(title, style: AppText.h2)),
              if (subtitle != null)
                Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(subtitle!, style: AppText.small)),
            ]),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(
                onPressed: onAction,
                child: Text(actionLabel!,
                    style:
                        AppText.bodyStrong.copyWith(color: AppColors.brand))),
        ],
      );
}

class EmptyState extends StatelessWidget {
  const EmptyState(
      {super.key,
      required this.icon,
      required this.title,
      required this.message,
      this.actionLabel,
      this.onAction});
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          IconBadge(icon, size: 68, round: true),
          const SizedBox(height: 14),
          Text(title, style: AppText.h3, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(message,
              style: AppText.body.copyWith(color: AppColors.muted),
              textAlign: TextAlign.center),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 14),
            AppButton(
                label: actionLabel!,
                onPressed: onAction,
                kind: ButtonKind.soft,
                compact: true,
                fullWidth: false),
          ],
        ]),
      );
}

class ListRow extends StatelessWidget {
  const ListRow(
      {super.key,
      this.icon,
      required this.title,
      this.subtitle,
      required this.onTap,
      this.tone = Tone.brand});
  final IconData? icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      scale: 0.985,
      semanticLabel: subtitle == null ? title : '$title. $subtitle',
      child: Container(
        constraints: const BoxConstraints(minHeight: 64),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(color: AppColors.line),
        ),
        child: Row(children: [
          if (icon != null)
            Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Icon(icon!, size: 22, color: AppColors.nav)),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: AppText.title),
              if (subtitle != null)
                Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Text(subtitle!, style: AppText.small)),
            ]),
          ),
          const Icon(Icons.chevron_right_rounded, color: Color(0xFF9AA6B5)),
        ]),
      ),
    );
  }
}

class Callout extends StatelessWidget {
  const Callout(
      {super.key,
      this.title,
      required this.child,
      this.kind = CalloutKind.brand});
  final String? title;
  final Widget child;
  final CalloutKind kind;

  @override
  Widget build(BuildContext context) {
    final (bg, border, fg) = switch (kind) {
      CalloutKind.brand => (
          AppColors.brandSoft,
          AppColors.brandLine,
          AppColors.brand
        ),
      CalloutKind.cream => (
          AppColors.cream,
          AppColors.creamLine,
          AppColors.amber
        ),
      CalloutKind.danger => (
          AppColors.dangerSoft,
          const Color(0xFFFCA5A5),
          AppColors.danger
        ),
      CalloutKind.success => (
          AppColors.successSoft,
          const Color(0xFF86EFAC),
          AppColors.success
        ),
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpace.lg),
      decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(color: border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (title != null && title!.isNotEmpty)
          Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child:
                  Text(title!, style: AppText.bodyStrong.copyWith(color: fg))),
        child,
      ]),
    );
  }
}

enum CalloutKind { brand, cream, danger, success }

/// The independence disclaimer shown across the app, as on the website.
class IndependenceNotice extends StatelessWidget {
  const IndependenceNotice({super.key, this.compact = false});
  final bool compact;

  @override
  Widget build(BuildContext context) => AppCard(
        kind: CardKind.cream,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Padding(
              padding: EdgeInsets.only(top: 2),
              child: Icon(Icons.info_outline_rounded,
                  size: 20, color: AppColors.amber)),
          const SizedBox(width: 12),
          Expanded(
              child: Text(compact ? Site.disclaimerShort : Site.disclaimer,
                  style: AppText.small
                      .copyWith(color: AppColors.amber, height: 1.5))),
        ]),
      );
}

/// One row of a [GroupedList]: plain navy line icon, title, optional subtitle/value, chevron (or [trailing]).
class GroupedRow extends StatelessWidget {
  const GroupedRow({super.key, this.icon, required this.title, this.subtitle, this.value, this.trailing, this.onTap, this.showChevron = true, this.iconColor = AppColors.nav});
  final IconData? icon;
  final String title;
  final String? subtitle;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool showChevron;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    final row = Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(children: [
        if (icon != null) Padding(padding: const EdgeInsets.only(right: 14), child: Icon(icon, size: 22, color: iconColor)),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: AppText.title),
            if (subtitle != null) Padding(padding: const EdgeInsets.only(top: 1), child: Text(subtitle!, style: AppText.small)),
          ]),
        ),
        if (value != null) Flexible(child: Padding(padding: const EdgeInsets.only(left: 8), child: Text(value!, style: AppText.small, maxLines: 1, overflow: TextOverflow.ellipsis))),
        if (trailing != null) Padding(padding: const EdgeInsets.only(left: 8), child: trailing!),
        if (onTap != null && showChevron && trailing == null) const Padding(padding: EdgeInsets.only(left: 6), child: Icon(Icons.chevron_right_rounded, color: Color(0xFF9AA6B5))),
      ]),
    );
    if (onTap == null) return row;
    return PressScale(onTap: onTap, scale: 0.99, semanticLabel: subtitle == null ? title : '$title. $subtitle', child: row);
  }
}

/// One white rounded container holding rows separated by inset hairlines. Used by Profile, Guides and settings lists.
class GroupedList extends StatelessWidget {
  const GroupedList({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(AppRadii.lg), border: Border.all(color: AppColors.line)),
      child: Column(children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const Padding(padding: EdgeInsets.only(left: 16), child: Divider(height: 1, thickness: 1, color: AppColors.line)),
          children[i],
        ],
      ]),
    );
  }
}
