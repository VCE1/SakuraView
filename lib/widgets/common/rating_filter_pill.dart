import 'package:flutter/material.dart';
import 'package:vce1_sakuraview/core/utils/post_normalization.dart';

class RatingFilterPill extends StatelessWidget {
  final RatingFilterMode mode;
  final ValueChanged<RatingFilterMode> onSelected;
  final EdgeInsetsGeometry padding;

  const RatingFilterPill({
    super.key,
    required this.mode,
    required this.onSelected,
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final icon = switch (mode) {
      RatingFilterMode.safe => Icons.shield_outlined,
      RatingFilterMode.all => Icons.layers_outlined,
      RatingFilterMode.r18 => Icons.explicit_outlined,
    };
    final color = mode == RatingFilterMode.r18 ? cs.error : cs.onSurfaceVariant;
    return Padding(
      padding: padding,
      child: PopupMenuButton<RatingFilterMode>(
        tooltip: '内容分级 (${mode.displayLabel})',
        position: PopupMenuPosition.under,
        onSelected: onSelected,
        itemBuilder: (_) => [
          for (final option in RatingFilterMode.values)
            CheckedPopupMenuItem(
                value: option,
                checked: mode == option,
                child: Text(option.displayLabel)),
        ],
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: SizedBox(
              height: 44,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon, color: color, size: 17),
                const SizedBox(width: 5),
                Text(
                    mode.isSafe
                        ? '全年龄'
                        : mode.isAll
                            ? '全部'
                            : 'R18',
                    style: TextStyle(
                        color: color,
                        fontSize: 13,
                        fontWeight: FontWeight.w500)),
                Icon(Icons.expand_more, color: color, size: 16),
              ])),
        ),
      ),
    );
  }
}
