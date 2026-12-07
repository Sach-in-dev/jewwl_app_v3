import 'dart:math' as math;
import 'package:flutter/rendering.dart';

/// Responsive grid for [ProductCard]s: at least 2 columns, more on wide
/// screens, with a card height that follows the card width (square image
/// plus a fixed-height info area) so cards never overflow or stretch.
class ProductGridDelegate extends SliverGridDelegate {
  const ProductGridDelegate({
    this.maxTileWidth = 230,
    this.spacing = 12,
    this.infoHeight = 100,
  });

  final double maxTileWidth;
  final double spacing;
  final double infoHeight;

  @override
  SliverGridLayout getLayout(SliverConstraints constraints) {
    final cross = constraints.crossAxisExtent;
    final columns = math.max(2, (cross / maxTileWidth).ceil());
    final tileWidth = (cross - spacing * (columns - 1)) / columns;
    final tileHeight = tileWidth + infoHeight;
    return SliverGridRegularTileLayout(
      crossAxisCount: columns,
      mainAxisStride: tileHeight + spacing,
      crossAxisStride: tileWidth + spacing,
      childMainAxisExtent: tileHeight,
      childCrossAxisExtent: tileWidth,
      reverseCrossAxis: false,
    );
  }

  @override
  bool shouldRelayout(ProductGridDelegate old) =>
      old.maxTileWidth != maxTileWidth ||
      old.spacing != spacing ||
      old.infoHeight != infoHeight;
}
