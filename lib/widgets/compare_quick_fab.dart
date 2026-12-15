import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/shopping_behavior_provider.dart';
import '../screens/compare_screen.dart';

class CompareQuickFab extends StatelessWidget {
  final bool compact;

  const CompareQuickFab({super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    return Consumer<ShoppingBehaviorProvider>(
      builder: (context, behavior, _) {
        if (behavior.compareIds.isEmpty) {
          return const SizedBox.shrink();
        }

        final count = behavior.compareIds.length;

        return FloatingActionButton.extended(
          heroTag: null,
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const CompareScreen()),
            );
          },
          backgroundColor: Colors.indigoAccent,
          icon: const Icon(Icons.balance),
          label: Text(compact ? '$count' : 'Compare ($count)'),
        );
      },
    );
  }
}
