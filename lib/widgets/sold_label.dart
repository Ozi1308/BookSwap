import 'package:flutter/material.dart';

/// The "Sold" label in the feed and on the book details page.
class SoldLabel extends StatelessWidget {
  const SoldLabel({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.errorContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Text('Sold', style: TextStyle(color: colors.onErrorContainer)),
      ),
    );
  }
}
