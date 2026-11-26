import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/theme/atani_theme.dart';
import '../core/utils/app_formatters.dart';
import '../models/product.dart';

class NetPhoto extends StatelessWidget {
  final String url;
  final BoxFit fit;
  const NetPhoto({super.key, required this.url, this.fit = BoxFit.cover});

  @override
  Widget build(BuildContext context) => url.isEmpty
      ? const ProductImageFallback()
      : Image.network(_optimizedPhotoUrl(url),
          cacheWidth: kIsWeb ? null : 720,
          gaplessPlayback: true,
          fit: fit,
          frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
            if (wasSynchronouslyLoaded) return child;
            return AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              switchInCurve: Curves.easeOut,
              child: frame == null
                  ? const SizedBox.expand(
                      key: ValueKey('loading'), child: ProductImageFallback())
                  : SizedBox.expand(
                      key: const ValueKey('loaded'), child: child),
            );
          },
          errorBuilder: (_, __, ___) => const ProductImageFallback());
}

String _optimizedPhotoUrl(String source) {
  final uri = Uri.tryParse(source);
  if (uri == null || uri.host != 'images.unsplash.com') return source;
  final parameters = Map<String, String>.from(uri.queryParameters);
  final requestedWidth = int.tryParse(parameters['w'] ?? '') ?? 900;
  parameters['w'] = (requestedWidth > 720 ? 720 : requestedWidth).toString();
  parameters['q'] = '72';
  parameters.putIfAbsent('auto', () => 'format');
  parameters.putIfAbsent('fit', () => 'crop');
  return uri.replace(queryParameters: parameters).toString();
}

class ProductPhoto extends StatelessWidget {
  final Product product;
  final BoxFit fit;
  const ProductPhoto(
      {super.key, required this.product, this.fit = BoxFit.cover});

  @override
  Widget build(BuildContext context) {
    final imageBase64 = product.localImageBase64;
    if (imageBase64 != null && imageBase64.isNotEmpty) {
      try {
        return Image.memory(base64Decode(imageBase64),
            fit: fit,
            errorBuilder: (_, __, ___) => const ProductImageFallback());
      } on FormatException {
        return const ProductImageFallback();
      }
    }
    final path = product.localImagePath;
    if (!kIsWeb && path != null && File(path).existsSync()) {
      return Image.file(File(path),
          fit: fit,
          errorBuilder: (_, __, ___) => const ProductImageFallback());
    }
    return NetPhoto(url: product.image, fit: fit);
  }
}

class ProductImageFallback extends StatelessWidget {
  const ProductImageFallback({super.key});

  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AtaniTheme.paleGreen, AtaniTheme.paleBlue],
          ),
        ),
        child: const Center(
            child:
                Icon(Icons.spa_rounded, color: AtaniTheme.darkGreen, size: 32)),
      );
}

class ProductCard extends StatelessWidget {
  final Product product;
  final VoidCallback onTap;
  final bool isFavorite;
  final VoidCallback? onFavorite;

  const ProductCard({
    super.key,
    required this.product,
    required this.onTap,
    this.isFavorite = false,
    this.onFavorite,
  });

  @override
  Widget build(BuildContext context) {
    final isOut = product.isOutOfStock;

    return Material(
      color: AtaniTheme.surface,
      borderRadius: BorderRadius.circular(AtaniTheme.radiusMd),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AtaniTheme.radiusMd),
        child: Container(
          decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AtaniTheme.radiusMd),
              border: Border.all(
                color: isOut ? AtaniTheme.coral.withValues(alpha: 0.35) : AtaniTheme.border,
              ),
              boxShadow: AtaniTheme.shadow),
          clipBehavior: Clip.antiAlias,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
                child: Stack(fit: StackFit.expand, children: [
              ProductPhoto(product: product),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        const Color(0x220B2418),
                        Colors.transparent,
                        isOut ? const Color(0x88000000) : const Color(0x220B2418),
                      ],
                      stops: const [0, .28, 1],
                    ),
                  ),
                ),
              ),
              // Category Badge
              Positioned(
                left: 9,
                top: 9,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                  decoration: BoxDecoration(
                    color: AtaniTheme.surface.withValues(alpha: .94),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(product.category,
                      style: const TextStyle(
                          color: AtaniTheme.darkGreen,
                          fontSize: 8,
                          letterSpacing: .2,
                          fontWeight: FontWeight.w800)),
                ),
              ),
              // Fresh or Out of stock badge
              Positioned(
                left: 0,
                bottom: 0,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    color: isOut ? AtaniTheme.error : AtaniTheme.green,
                    borderRadius: const BorderRadius.only(topRight: Radius.circular(10)),
                  ),
                  child: Text(
                    isOut ? 'STOK HABIS' : 'SEGAR HARI INI',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 8,
                        fontWeight: FontWeight.w900),
                  ),
                ),
              ),
              // Favorite Button
              Positioned(
                  right: 9,
                  top: 9,
                  child: Material(
                    color: AtaniTheme.surface.withValues(alpha: .96),
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: onFavorite,
                      child: SizedBox(
                        width: 32,
                        height: 32,
                        child: Icon(
                          isFavorite
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          size: 17,
                          color: isFavorite
                              ? AtaniTheme.coral
                              : AtaniTheme.muted,
                        ),
                      ),
                    ),
                  )),
            ])),
            Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(product.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: isOut ? AtaniTheme.muted : AtaniTheme.ink,
                              letterSpacing: -.15)),
                      const SizedBox(height: 4),
                      Row(children: [
                        const Icon(Icons.location_on_outlined,
                            color: AtaniTheme.coral, size: 12),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(product.farmer,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: AtaniTheme.muted, fontSize: 10)),
                        ),
                      ]),
                      const SizedBox(height: 6),
                      Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(formatRupiah(productPrice(product)),
                                style: TextStyle(
                                    color: isOut ? AtaniTheme.muted : AtaniTheme.darkGreen,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 14,
                                    letterSpacing: -.3)),
                            const SizedBox(width: 4),
                            Text('/${product.unit}',
                                style: const TextStyle(
                                    color: AtaniTheme.muted, fontSize: 10)),
                          ]),
                      const SizedBox(height: 6),
                      Row(children: [
                        Icon(
                          isOut ? Icons.block_rounded : Icons.inventory_2_outlined,
                          size: 12,
                          color: isOut ? AtaniTheme.coral : AtaniTheme.green,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          isOut
                              ? 'Habis'
                              : 'Sisa ${product.stock} ${product.unit}',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: isOut ? AtaniTheme.coral : AtaniTheme.darkGreen,
                          ),
                        ),
                        const Spacer(),
                        const Icon(Icons.star_rounded,
                            color: AtaniTheme.coral, size: 14),
                        const SizedBox(width: 2),
                        Text(
                            (4.6 + (product.name.hashCode.abs() % 4) / 10)
                                .toStringAsFixed(1),
                            style: const TextStyle(
                                fontSize: 10, fontWeight: FontWeight.w700)),
                      ]),
                    ])),
          ]),
        ),
      ),
    );
  }
}
