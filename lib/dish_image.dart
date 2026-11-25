import 'package:flutter/material.dart';

import 'api_client.dart';

/// Supports existing bundled recipe photos and administrator-uploaded photos.
class DishImage extends StatelessWidget {
  final String path;
  final BoxFit fit;
  final String? semanticLabel;
  final ImageErrorWidgetBuilder? errorBuilder;
  const DishImage(
    this.path, {
    super.key,
    this.fit = BoxFit.cover,
    this.semanticLabel,
    this.errorBuilder,
  });

  @override
  Widget build(BuildContext context) {
    if (path.startsWith('/api/dish-images/')) {
      return Image.network(
        '${ApiClient.baseUrl}$path',
        fit: fit,
        semanticLabel: semanticLabel,
        errorBuilder: errorBuilder,
      );
    }
    return Image.asset(
      path,
      fit: fit,
      semanticLabel: semanticLabel,
      errorBuilder: errorBuilder,
    );
  }
}
