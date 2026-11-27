import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/models/content.dart';
import '../../../core/widgets/cards.dart';
import '../../calculator/services/dates.dart';

class GuideCard extends StatelessWidget {
  const GuideCard(
      {super.key,
      required this.guide,
      required this.categories,
      required this.onTap,
      this.compact = false});
  final Guide guide;
  final List<GuideCategory> categories;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final cat = categories.where((c) => c.id == guide.category).firstOrNull;
    return AppCard(
      onTap: onTap,
      semanticLabel: '${guide.title}. ${guide.desc}',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (cat != null) AppBadge(cat.title),
              Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.schedule_rounded,
                    size: 13, color: AppColors.muted),
                const SizedBox(width: 4),
                Text('${guide.readMinutes} min read', style: AppText.small),
              ]),
            ]),
        const SizedBox(height: 8),
        Text(guide.title, style: AppText.title),
        if (!compact && guide.desc.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(guide.desc, style: AppText.small.copyWith(height: 1.45))
        ],
        if (!compact && guide.reviewed != null) ...[
          const SizedBox(height: 6),
          Text('Reviewed ${formatLong(guide.reviewed!)}',
              style: AppText.small.copyWith(color: AppColors.faint)),
        ],
      ]),
    );
  }
}
