import 'package:flutter/material.dart';
import 'package:vce1_sakuraview/core/utils/post_normalization.dart';
import 'package:vce1_sakuraview/providers/settings_provider.dart';
import 'package:vce1_sakuraview/widgets/common/sakura_animated_image.dart';

/// 根据可视宽度、列数与设备像素比计算瀑布流缩略图解码宽度，防止后台因超高分辨率位图触发 LMK 强杀。
int computeGridTileCacheWidth(
  BuildContext context, {
  required int columns,
  double? tileWidth,
}) {
  final logical =
      tileWidth ?? MediaQuery.sizeOf(context).width / columns.clamp(1, 100);
  final physical = logical * MediaQuery.devicePixelRatioOf(context);
  // Avoid decoding every intermediate width during a live window resize.
  return ((physical / 32).ceil() * 32).clamp(160, 896);
}

/// 首页、搜索页与桌面端复用的统一作品瀑布流卡片。
class SakuraPostCard extends StatefulWidget {
  final Map<String, dynamic> item;
  final int cacheWidth;
  final VoidCallback onTap;
  final VoidCallback? onPreview;
  final bool? showGroupBadgeOverride;
  final bool? showR18BadgeOverride;

  const SakuraPostCard({
    super.key,
    required this.item,
    required this.cacheWidth,
    required this.onTap,
    this.onPreview,
    this.showGroupBadgeOverride,
    this.showR18BadgeOverride,
  });

  @override
  State<SakuraPostCard> createState() => _SakuraPostCardState();
}

class _SakuraPostCardState extends State<SakuraPostCard> {
  bool _isHovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final cs = Theme.of(context).colorScheme;
    final settings = SettingsProvider.maybeOf(context);
    final showGroupBadge =
        widget.showGroupBadgeOverride ?? (settings?.showGroupBadge ?? true);
    final showR18Badge =
        widget.showR18BadgeOverride ?? (settings?.showR18Badge ?? true);

    final num imgWidth = item['preview_width'] as num? ??
        item['width'] as num? ??
        item['sample_width'] as num? ??
        1;
    final num imgHeight = item['preview_height'] as num? ??
        item['height'] as num? ??
        item['sample_height'] as num? ??
        1;
    final double aspectRatio = (imgWidth <= 0 || imgHeight <= 0)
        ? 1.0
        : (imgWidth / imgHeight).clamp(0.42, 2.4);

    final String imageUrl =
        item['preview_url'] as String? ?? item['sample_url'] as String? ?? '';
    final String site = (item['site'] ?? item['site_id'])?.toString() ?? 'post';
    final String rating =
        (item['rating'] as String? ?? 'unknown').toLowerCase();
    final String fileExt = (item['file_ext'] as String? ?? '').toLowerCase();

    final bool hasGroup = PostGroupHelper.hasGroup(item);
    final bool isExplicit =
        ContentRating.parse(rating, siteId: site).isExplicit;
    final bool isGif = const {
      'gif',
      'webm',
      'mp4',
      'webp',
      'mkv',
      'mov',
      'apng',
    }.contains(fileExt);
    final String postId = item['id']?.toString() ?? '';
    final String heroTag = 'post_hero_${site}_$postId';

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) {
        if (!_isHovered) setState(() => _isHovered = true);
      },
      onExit: (_) {
        if (_isHovered) setState(() => _isHovered = false);
      },
      child: Material(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(6),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          onLongPress: widget.onPreview,
          onFocusChange: (value) => setState(() => _focused = value),
          mouseCursor: SystemMouseCursors.click,
          child: AspectRatio(
            aspectRatio: aspectRatio,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Hero(
                  tag: heroTag,
                  child: SakuraAnimatedImage(
                    imageUrl: imageUrl,
                    siteId: site,
                    cacheWidth: widget.cacheWidth,
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.medium,
                    enableRetryTap: false,
                  ),
                ),
                if ((showGroupBadge && hasGroup) || isGif)
                  Positioned(
                    top: 6,
                    left: 6,
                    right: showR18Badge && isExplicit ? 44 : 6,
                    child: Align(
                        alignment: Alignment.topLeft,
                        child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (showGroupBadge && hasGroup)
                                  _SakuraCardBadge(
                                    icon: Icons.photo_library_rounded,
                                    text: '图组',
                                    color: Colors.black.withAlpha(155),
                                  ),
                                if (showGroupBadge && hasGroup && isGif)
                                  const SizedBox(width: 4),
                                if (isGif)
                                  _SakuraCardBadge(
                                    text: fileExt.toUpperCase(),
                                    color: Colors.black.withAlpha(155),
                                  ),
                              ],
                            ))),
                  ),
                if (showR18Badge && isExplicit)
                  Positioned(
                    top: 6,
                    right: 6,
                    child: _SakuraCardBadge(
                      text: 'R18',
                      color: cs.error.withAlpha(215),
                      textColor: cs.onError,
                    ),
                  ),
                if (_focused || _isHovered)
                  IgnorePointer(
                      child: DecoratedBox(
                          decoration: BoxDecoration(
                    border: Border.all(
                        color: _focused ? cs.primary : Colors.white54,
                        width: 2),
                    borderRadius: BorderRadius.circular(6),
                  ))),
                if (widget.onPreview != null && (_focused || _isHovered))
                  Positioned(
                      bottom: 6,
                      right: 6,
                      child: Material(
                        color: Colors.black.withAlpha(165),
                        borderRadius: BorderRadius.circular(6),
                        child: IconButton(
                          tooltip: '直接看大图',
                          onPressed: widget.onPreview,
                          constraints: const BoxConstraints.tightFor(
                              width: 34, height: 34),
                          padding: EdgeInsets.zero,
                          icon: const Icon(Icons.open_in_full,
                              color: Colors.white, size: 18),
                        ),
                      )),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SakuraCardBadge extends StatelessWidget {
  final String text;
  final IconData? icon;
  final Color color;
  final Color textColor;

  const _SakuraCardBadge({
    required this.text,
    this.icon,
    required this.color,
    this.textColor = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 10, color: textColor),
            const SizedBox(width: 3),
          ],
          Text(
            text,
            style: TextStyle(
              color: textColor,
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
