import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:vce1_sakuraview/pages/post_detail_page.dart';
import 'package:vce1_sakuraview/providers/settings_provider.dart';
import 'package:vce1_sakuraview/utils/settings_service.dart';
import 'package:vce1_sakuraview/widgets/common/sakura_post_card.dart';

/// Always size columns and image decodes against the pane, not the screen.
class ArtworkGrid extends StatelessWidget {
  const ArtworkGrid(
      {super.key,
      required this.controller,
      required this.items,
      this.onTagTap,
      this.onMore,
      this.loading = false,
      this.failed = false,
      this.bottomPadding = 24});

  final List<Map<String, dynamic>> items;
  final ScrollController controller;
  final ValueChanged<String>? onTagTap;
  final VoidCallback? onMore;
  final bool loading;
  final bool failed;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    final settings = SettingsProvider.maybeOf(context);
    final preset = settings?.gridSizePreset ?? GridSizePreset.standard;
    return LayoutBuilder(builder: (context, box) {
      final width = box.maxWidth;
      final wide = width >= 700;
      final gap = wide ? 12.0 : 7.0;
      final edge = wide ? 20.0 : 9.0;
      final columns = preset.calcColumns(width, isLandscape: wide);
      final tileWidth = (width - 2 * edge - (columns - 1) * gap) / columns;
      final decode = computeGridTileCacheWidth(context,
          columns: columns, tileWidth: tileWidth);

      return CustomScrollView(
        controller: controller,
        primary: false,
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        scrollCacheExtent: ScrollCacheExtent.pixels(
            (settings?.preloadImages ?? true) ? 550 : 0),
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(edge, wide ? 16 : 8, edge, 0),
            sliver: SliverMasonryGrid.count(
              crossAxisCount: columns,
              mainAxisSpacing: gap,
              crossAxisSpacing: gap,
              childCount: items.length,
              itemBuilder: (context, index) {
                final post = items[index];
                return SakuraPostCard(
                  key: ValueKey((
                    post['site_id'] ?? post['site'],
                    post['id'] ?? post['file_url']
                  )),
                  item: post,
                  cacheWidth: decode,
                  onTap: () => openPostSequence(context, items, index,
                      onTagTap: onTagTap),
                  onPreview: () => openPostSequence(context, items, index,
                      onTagTap: onTagTap, preview: true),
                );
              },
            ),
          ),
          SliverToBoxAdapter(
              child: Padding(
            padding: EdgeInsets.only(top: 14, bottom: bottomPadding),
            child: Center(
                child: loading
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : onMore != null
                        ? TextButton(
                            onPressed: onMore,
                            child: Text(failed ? '重试加载' : '加载更多'))
                        : const SizedBox.shrink()),
          )),
        ],
      );
    });
  }
}
