import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/models/content.dart';
import '../../../core/widgets/cards.dart';

class UpdateCard extends StatelessWidget {
  const UpdateCard({super.key, required this.update, required this.onTap});
  final UpdateItem update;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppCard(
        onTap: onTap,
        semanticLabel:
            '${update.category}, ${update.dateLabel}. ${update.title}',
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            AppBadge(update.category),
            const SizedBox(width: 10),
            Text(update.dateLabel, style: AppText.small)
          ]),
          const SizedBox(height: 8),
          Text(update.title, style: AppText.title),
          const SizedBox(height: 6),
          Text(update.summary,
              style: AppText.small.copyWith(height: 1.45),
              maxLines: 3,
              overflow: TextOverflow.ellipsis),
          const SizedBox(height: 8),
          Text('Read more →',
              style: AppText.bodyStrong.copyWith(color: AppColors.brand)),
        ]),
      );
}
