import 'package:flutter/material.dart';

/// Read-only (or tappable, when [onRatingSelected] is set) star rating row.
class RatingStars extends StatelessWidget {
  const RatingStars({
    super.key,
    required this.rating,
    this.size = 15,
    this.onRatingSelected,
  });

  final double rating;
  final double size;
  final ValueChanged<int>? onRatingSelected;

  @override
  Widget build(BuildContext context) {
    final interactive = onRatingSelected != null;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (index) {
        final filled = rating >= index + 1;
        final half = !filled && rating > index;
        final icon = filled
            ? Icons.star_rounded
            : half
                ? Icons.star_half_rounded
                : Icons.star_border_rounded;
        final star = Icon(icon, size: size, color: const Color(0xFFF59E0B));
        if (!interactive) return star;
        return InkWell(
          onTap: () => onRatingSelected!(index + 1),
          borderRadius: BorderRadius.circular(20),
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: star),
        );
      }),
    );
  }
}
