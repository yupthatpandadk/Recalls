import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models.dart';

/// Product photo, or the category icon when the recall has no photo.
class RecallImage extends StatelessWidget {
  final String? url;
  final String category;
  final BoxFit fit;
  final double iconSize;

  const RecallImage({super.key, required this.url, required this.category, this.fit = BoxFit.cover, this.iconSize = 40});

  @override
  Widget build(BuildContext context) {
    final color = categoryColor(category);
    final placeholder = Container(
      color: color.withValues(alpha: 0.12),
      alignment: Alignment.center,
      child: Icon(categoryById(category).iconData, size: iconSize, color: color),
    );
    if (url == null || url!.isEmpty) return placeholder;
    return CachedNetworkImage(
      imageUrl: url!,
      fit: fit,
      placeholder: (_, __) => placeholder,
      errorWidget: (_, __, ___) => placeholder,
    );
  }
}
