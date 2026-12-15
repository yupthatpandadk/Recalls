import 'package:flutter/material.dart';

import '../models.dart';
import 'recall_image.dart';

class RecallCard extends StatelessWidget {
  final Recall recall;
  final VoidCallback onTap;
  final bool isNew;
  const RecallCard({super.key, required this.recall, required this.onTap, this.isNew = false});

  Widget _badge(String text, Color bg, Color fg) => Container(
        margin: const EdgeInsets.only(right: 6),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
        child: Text(text, style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 0.5)),
      );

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
              child: Stack(fit: StackFit.expand, children: [
                Hero(
                  tag: 'img-${recall.id}',
                  child: RecallImage(url: recall.imageUrl, category: recall.category),
                ),
                Positioned(
                  top: 10,
                  left: 10,
                  child: Row(children: [
                    if (isNew) _badge('NY', theme.colorScheme.primary, theme.colorScheme.onPrimary),
                    if (recall.serious) _badge('ALVORLIG RISIKO', theme.colorScheme.error, theme.colorScheme.onError),
                  ]),
                ),
              ]),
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
                  if (recall.facts.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final f in recall.facts.take(4))
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Icon(factIcon(f.label), size: 16, color: theme.colorScheme.primary),
                                const SizedBox(width: 6),
                                Text('${f.label}: ', style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700)),
                                Expanded(
                                  child: Text(f.value, maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
                                ),
                              ]),
                            ),
                        ],
                      ),
                    ),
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
