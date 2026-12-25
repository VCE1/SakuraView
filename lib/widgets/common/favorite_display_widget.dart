import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:vce1_sakuraview/widgets/common/artwork_grid.dart';
import 'package:vce1_sakuraview/core/utils/post_normalization.dart';
import 'package:vce1_sakuraview/core/sources/source_models.dart';
import 'package:vce1_sakuraview/pages/site_accounts_page.dart';
import 'package:vce1_sakuraview/providers/favorites_notifier.dart';
import 'package:vce1_sakuraview/providers/site_config_provider.dart';
import 'package:vce1_sakuraview/widgets/common/sakura_page_route.dart';

/// 本地与云端双模式收藏展示组件，供移动端与桌面端共用。
class FavoriteDisplayWidget extends StatefulWidget {
  final double topPadding;
  final double bottomPadding;
  final ValueChanged<String>? onTagTap;

  const FavoriteDisplayWidget({
    super.key,
    this.topPadding = 64.0,
    this.bottomPadding = 80.0,
    this.onTagTap,
  });

  @override
  State<FavoriteDisplayWidget> createState() => _FavoriteDisplayWidgetState();
}

class _FavoriteDisplayWidgetState extends State<FavoriteDisplayWidget> {
  int _favoriteMode = 0; // 0: 本地离线, 1: 云端账号
  final ScrollController _scrollController = ScrollController();

  (String, RatingFilterMode, SourceAccountCredentials)? _scope;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final site = Provider.of<SiteConfigProvider>(context);
    final id = site.currentSourceId;
    final account = site.credentialsForSource(id);
    final scope = (id, site.ratingFilter, account);
    if (scope == _scope) return;
    _scope = scope;
    if (_favoriteMode == 1 && account.isConfigured) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _favoriteMode == 1 && scope == _scope) _refreshCloud();
      });
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _syncCloudToLocal() async {
    final notifier = context.read<FavoritesNotifier>();
    final count = await notifier.syncCloudToLocal();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('已同步 $count 张作品到本地收藏'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _refreshCloud() {
    final siteConfig = context.read<SiteConfigProvider>();
    context
        .read<FavoritesNotifier>()
        .fetchCloudFavorites(siteConfig, clear: true);
  }

  void _loadMoreCloud() {
    final siteConfig = context.read<SiteConfigProvider>();
    context.read<FavoritesNotifier>().fetchCloudFavorites(siteConfig);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final favNotifier = context.watch<FavoritesNotifier>();
    final siteConfig = context.watch<SiteConfigProvider>();
    final isCloud = _favoriteMode == 1;
    final scoped = favNotifier.matchesCloud(siteConfig);
    final cloud =
        scoped ? favNotifier.cloudItems : const <Map<String, dynamic>>[];
    final items = isCloud
        ? cloud
        : favNotifier.favoriteItems
            .where(siteConfig.ratingFilter.matchesPost)
            .toList(growable: false);
    final localFiltered =
        !isCloud && items.isEmpty && favNotifier.favoriteItems.isNotEmpty;
    final compact = MediaQuery.sizeOf(context).width < 470;
    final creds = siteConfig.credentialsForSource(siteConfig.currentSourceId);
    final hasUserOrCookie = creds.isConfigured;

    return LayoutBuilder(
        builder: (_, box) => Column(
              children: [
                if (box.maxHeight > 82) ...[
                  SizedBox(height: widget.topPadding),
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 680),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: SegmentedButton<int>(
                                showSelectedIcon: false,
                                segments: [
                                  ButtonSegment<int>(
                                    value: 0,
                                    label: Text(compact
                                        ? '本地'
                                        : '本地 (${favNotifier.favoriteItems.length})'),
                                    icon: compact
                                        ? null
                                        : const Icon(Icons.offline_pin_outlined,
                                            size: 16),
                                  ),
                                  ButtonSegment<int>(
                                    value: 1,
                                    label: Text(compact
                                        ? '云端'
                                        : '云端 (${cloud.length})'),
                                    icon: compact
                                        ? null
                                        : const Icon(Icons.cloud_outlined,
                                            size: 16),
                                  ),
                                ],
                                selected: {_favoriteMode},
                                onSelectionChanged: (set) {
                                  setState(() => _favoriteMode = set.first);
                                  if (set.first == 1 &&
                                      hasUserOrCookie &&
                                      (!scoped ||
                                          (!favNotifier.isCloudLoading &&
                                              (cloud.isEmpty ||
                                                  favNotifier.cloudError !=
                                                      null)))) {
                                    _refreshCloud();
                                  }
                                },
                              ),
                            ),
                            if (isCloud && hasUserOrCookie) ...[
                              const SizedBox(width: 8),
                              IconButton.filledTonal(
                                tooltip: '同步至本地',
                                icon: const Icon(Icons.sync_alt_rounded,
                                    size: 20),
                                onPressed:
                                    cloud.isNotEmpty ? _syncCloudToLocal : null,
                              ),
                              const SizedBox(width: 6),
                              IconButton.filledTonal(
                                tooltip: '刷新云端收藏',
                                icon:
                                    const Icon(Icons.refresh_rounded, size: 20),
                                onPressed: _refreshCloud,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
                if (isCloud && !hasUserOrCookie)
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.account_circle_outlined,
                              size: 56,
                              color: cs.primary,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              '未配置 ${siteConfig.currentSource.name} 账号',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '登录当前图源后即可浏览和同步云端收藏。',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 20),
                            FilledButton.icon(
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  SakuraPageRoute(
                                    builder: (_) => const SiteAccountsPage(),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.login_rounded),
                              label: const Text('设置站点账号'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                else if (isCloud &&
                    (!scoped || favNotifier.isCloudLoading) &&
                    items.isEmpty)
                  const Expanded(
                    child: Center(
                      child: CircularProgressIndicator(strokeWidth: 2.2),
                    ),
                  )
                else if (isCloud &&
                    favNotifier.cloudError != null &&
                    items.isEmpty)
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              size: 52,
                              color: Colors.orangeAccent,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              '加载云端收藏失败\n${favNotifier.cloudError}',
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 13),
                            ),
                            const SizedBox(height: 16),
                            FilledButton.tonalIcon(
                              onPressed: _refreshCloud,
                              icon: const Icon(Icons.refresh_rounded),
                              label: const Text('重试'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                else if (items.isEmpty)
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                          child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            isCloud
                                ? Icons.cloud_off_rounded
                                : Icons.favorite_outline_rounded,
                            size: 36,
                            color: cs.onSurfaceVariant,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            isCloud
                                ? '云端收藏夹为空'
                                : localFiltered
                                    ? '当前分级下没有收藏作品'
                                    : '还没有收藏作品',
                            style: TextStyle(
                                color: cs.onSurfaceVariant, fontSize: 15),
                          ),
                        ],
                      )),
                    ),
                  )
                else
                  Expanded(
                    child: NotificationListener<ScrollUpdateNotification>(
                      onNotification: (notification) {
                        if (isCloud &&
                            favNotifier.hasMoreCloud &&
                            !favNotifier.isCloudLoading &&
                            favNotifier.cloudError == null &&
                            notification.metrics.pixels > 120 &&
                            notification.metrics.extentAfter < 500) {
                          _loadMoreCloud();
                        }
                        return false;
                      },
                      child: ArtworkGrid(
                          controller: _scrollController,
                          items: items,
                          bottomPadding: widget.bottomPadding,
                          onTagTap: widget.onTagTap,
                          onMore: isCloud && favNotifier.hasMoreCloud
                              ? _loadMoreCloud
                              : null,
                          failed: isCloud && favNotifier.cloudError != null,
                          loading: isCloud && favNotifier.isCloudLoading),
                    ),
                  ),
              ],
            ));
  }
}
