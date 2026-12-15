import 'package:flutter/material.dart';

import 'assets_api.dart';

class ListingCover extends StatelessWidget {
  const ListingCover({
    super.key,
    required this.listing,
    this.token,
    this.fit = BoxFit.cover,
  });

  final BoxFit fit;
  final Listing listing;
  final String? token;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(14),
    child: Image.network(
      listing.coverUrl(ownerView: token != null),
      headers: token == null ? null : {'Authorization': 'Bearer $token'},
      fit: fit,
      filterQuality: FilterQuality.high,
      semanticLabel: 'Cover photo for ${listing.title}',
      loadingBuilder: (context, child, progress) => progress == null
          ? child
          : ColoredBox(
              color: const Color(0xffeaf2ff),
              child: Center(
                child: SizedBox.square(
                  dimension: 26,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    value: progress.expectedTotalBytes == null
                        ? null
                        : progress.cumulativeBytesLoaded /
                              progress.expectedTotalBytes!,
                  ),
                ),
              ),
            ),
      errorBuilder: (_, _, _) => ColoredBox(
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
        child: const Center(
          child: Icon(
            Icons.image_not_supported_outlined,
            semanticLabel: 'Photo unavailable',
          ),
        ),
      ),
    ),
  );
}
