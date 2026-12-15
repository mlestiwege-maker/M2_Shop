import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// M2 brand mark: gradient shopping-bag tile + wordmark.
class M2Logo extends StatelessWidget {
  const M2Logo({super.key, this.size = 44, this.showWordmark = true, this.tagline});

  final double size;
  final bool showWordmark;
  final String? tagline;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            gradient: AppColors.gradientPrimary,
            borderRadius: BorderRadius.circular(size * 0.28),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.45),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Icon(
            Icons.shopping_bag_rounded,
            color: Colors.white,
            size: size * 0.55,
          ),
        ),
        if (showWordmark) ...[
          const SizedBox(width: 12),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'M2',
                style: TextStyle(
                  fontSize: size * 0.55,
                  fontWeight: FontWeight.w800,
                  height: 1,
                  color: Colors.white,
                  letterSpacing: 0.5,
                ),
              ),
              if (tagline != null)
                Text(
                  tagline!,
                  style: TextStyle(
                    fontSize: size * 0.24,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Decorative purple wave backdrop used behind splash/auth screens.
class PurpleGlowBackground extends StatelessWidget {
  const PurpleGlowBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: const BoxDecoration(color: AppColors.background),
          ),
        ),
        Positioned(
          top: -160,
          right: -120,
          child: Container(
            width: 340,
            height: 340,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  AppColors.primary.withValues(alpha: 0.35),
                  AppColors.primary.withValues(alpha: 0),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          bottom: -180,
          left: -140,
          child: Container(
            width: 380,
            height: 380,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  const Color(0xFFD946EF).withValues(alpha: 0.22),
                  const Color(0xFFD946EF).withValues(alpha: 0),
                ],
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}
