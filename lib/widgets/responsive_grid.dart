import 'package:flutter/material.dart';

/// Responsive grid that adapts column count to the available width,
/// so the shop lays out cleanly on mobile (2 cols), tablet (3-4) and desktop (5+).
class ResponsiveProductGrid extends StatelessWidget {
  final List<Widget> children;
  final EdgeInsetsGeometry padding;
  final double minChildWidth;
  final double childAspectRatio;

  const ResponsiveProductGrid({
    super.key,
    required this.children,
    this.padding = const EdgeInsets.all(12),
    this.minChildWidth = 150,
    this.childAspectRatio = 0.7,
  });

  @override
  Widget build(BuildContext context) {
    final columns = ResponsiveProductGrid.columnsFor(context, minChildWidth);
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: padding,
      itemCount: children.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: childAspectRatio,
      ),
      itemBuilder: (_, i) => children[i],
    );
  }

  /// Compute a responsive column count clamped to [1, 6].
  static int columnsFor(BuildContext context, [double minChildWidth = 150]) {
    final maxWidth = MediaQuery.of(context).size.width;
    return (maxWidth / minChildWidth).floor().clamp(1, 6);
  }

  /// A reusable responsive sliver/normal grid delegate.
  static SliverGridDelegateWithFixedCrossAxisCount delegate(BuildContext context,
      {double minChildWidth = 150, double childAspectRatio = 0.7}) {
    return SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: columnsFor(context, minChildWidth),
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      childAspectRatio: childAspectRatio,
    );
  }
}

