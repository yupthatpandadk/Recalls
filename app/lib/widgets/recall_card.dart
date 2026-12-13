import 'package:flutter/material.dart';

import '../models.dart';
import 'recall_image.dart';

class RecallCard extends StatelessWidget {
  final Recall recall;
  final VoidCallback onTap;
  const RecallCard({super.key, required this.recall, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cat = categoryById(recall.category);
    final color = categoryColor(recall.category);
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Hero(
                tag: 'img-${recall.id}',
                child: RecallImage(url: recall.imageUrl, category: recall.category),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(20)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(cat.iconData, size: 14, color: color),
                          const SizedBox(width: 4),
                          Text(cat.name, style: theme.textTheme.labelSmall?.copyWith(color: color, fontWeight: FontWeight.w600)),
                        ]),
                      ),
                      const Spacer(),
                      Text('${regions[recall.region] ?? recall.region} · ${formatDate(recall.publishedAt)}',
                          style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(recall.title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700), maxLines: 3, overflow: TextOverflow.ellipsis),
                  if (recall.description.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(recall.description, maxLines: 3, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                  ],
                  const SizedBox(height: 8),
                  Text(recall.sourceName, style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.outline)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
