import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';
import 'package:vce1_sakuraview/widgets/common/artwork_grid.dart';

import 'package:vce1_sakuraview/core/sources/source_models.dart';
import 'package:vce1_sakuraview/core/utils/post_normalization.dart';
import 'package:vce1_sakuraview/pages/site_accounts_page.dart';
import 'package:vce1_sakuraview/providers/recent_tags_notifier.dart';
import 'package:vce1_sakuraview/providers/site_config_provider.dart';
import 'package:vce1_sakuraview/services/blacklist_service.dart';
import 'package:vce1_sakuraview/widgets/common/rating_filter_pill.dart';
import 'package:vce1_sakuraview/widgets/common/quick_search_drawer.dart';
import 'package:vce1_sakuraview/widgets/common/sakura_drawer_swipe_region.dart';
import 'package:vce1_sakuraview/widgets/common/sakura_page_route.dart';

/// 首页与条件搜索共享请求生命周期。图源、分级或查询变动时立即作废旧请求。
class SearchResultsView extends StatefulWidget {
  final String query;
  final String uploader;
  final String artist;
  final String? sort;
  final double bottomPadding;
  final bool discover;

  const SearchResultsView(
      {super.key,
      required this.query,
      this.uploader = '',
      this.artist = '',
      this.sort,
      this.bottomPadding = 24})
      : discover = false;

  const SearchResultsView.discover({super.key})
      : discover = true,
        query = '',
        artist = '',
        uploader = '',
        sort = null,
        bottomPadding = 24;

  @override
  State<SearchResultsView> createState() => SearchResultsViewState();
}

class SearchResultsViewState extends State<SearchResultsView> {
  final _scroll = ScrollController();
  final _blacklist = BlacklistService.instance;
  List<Map<String, dynamic>> _items = [];
  (String, RatingFilterMode)? _source;
  int _generation = 0;
  int _page = 1;
  bool _busy = false;
  bool _more = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _blacklist.addListener(_filter);
    _scroll.addListener(_paginate);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final site = Provider.of<SiteConfigProvider>(context);
    final scope = (site.currentSourceId, site.ratingFilter);
    if (scope != _source) {
      _source = scope;
      _reset();
    }
  }

  @override
  void didUpdateWidget(SearchResultsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.query != oldWidget.query ||
        widget.artist != oldWidget.artist ||
        widget.uploader != oldWidget.uploader ||
        widget.sort != oldWidget.sort) {
      _reset();
    }
  }

  @override
  void dispose() {
    _blacklist.removeListener(_filter);
    _scroll.dispose();
    super.dispose();
  }

  void _filter() {
    if (_items.any(_blacklist.isPostBlocked)) {
      setState(() =>
          _items = _items.where((p) => !_blacklist.isPostBlocked(p)).toList());
    }
  }

  void _reset() {
    final revision = ++_generation;
    _items = [];
    _error = null;
    _page = 1;
    _more = true;
    _busy = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || revision != _generation) return;
      _busy = false;
      _load();
    });
  }

  void scrollToStart() {
    if (_scroll.hasClients) {
      _scroll.animateTo(0,
          duration: const Duration(milliseconds: 230), curve: Curves.easeOut);
    }
  }

  void _paginate() {
    if (!_scroll.hasClients || _busy || !_more || _error != null) return;
    final pos = _scroll.position;
    if (pos.pixels > 80 &&
        pos.extentAfter < 600 &&
        pos.userScrollDirection == ScrollDirection.reverse) {
      _load();
    }
  }

  Future<void> reload() => _load(refresh: true);

  Future<void> _load({bool refresh = false}) async {
    if (_busy || (!refresh && !_more)) return;
    final revision = ++_generation;
    final site = context.read<SiteConfigProvider>();
    final sourceId = site.currentSourceId;
    final rating = site.ratingFilter;
    final page = refresh ? 1 : _page;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final caps = site.currentSource.capabilities;
      final posts = await site.apiClient.searchPostsWithQuery(SourceSearchQuery(
        tags: widget.query.trim(),
        artist: caps.supportsArtistFilter && widget.artist.trim().isNotEmpty
            ? widget.artist.trim()
            : null,
        uploader:
            caps.supportsUploaderFilter && widget.uploader.trim().isNotEmpty
                ? widget.uploader.trim()
                : null,
        sort: caps.supportsSort ? widget.sort : null,
        page: page,
        limit: 40,
        safeMode: rating.isSafe,
        ratingFilter: rating,
      ));
      if (!mounted || _generation != revision) return;
      final incoming = posts
          .map((p) => p.toApiMap(siteName: sourceId))
          .where((p) => rating.matchesPost(p) && !_blacklist.isPostBlocked(p))
          .toList();
      final merged =
          PostGroupHelper.mergeAndDeduplicate(refresh ? [] : _items, incoming);
      if (refresh && _scroll.hasClients) _scroll.jumpTo(0);
      setState(() {
        _items = merged;
        _busy = false;
        _more = posts.isNotEmpty;
        _page = page + 1;
      });
    } catch (e) {
      if (!mounted || revision != _generation) return;
      final auth = RegExp('401|403|Cloudflare|API Key', caseSensitive: false)
          .hasMatch(e.toString());
      setState(() {
        _busy = false;
        _error = auth
            ? '${site.currentSource.name} 需要验证访问权限'
            : '暂时无法连接 ${site.currentSource.name}';
      });
      if (_items.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(refresh ? '刷新失败，已保留原有内容' : '下一页加载失败'),
          action: SnackBarAction(
              label: '重试',
              onPressed: () {
                if (mounted && _generation == revision) _load(refresh: refresh);
              }),
        ));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty) {
      if (_busy) {
        return const Center(child: CircularProgressIndicator(strokeWidth: 2));
      }
      final auth = _error?.contains('验证') ?? false;
      final cs = Theme.of(context).colorScheme;
      return Center(
          child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                      _error == null
                          ? Icons.search_off
                          : Icons.cloud_off_outlined,
                      color: cs.onSurfaceVariant,
                      size: 32),
                  const SizedBox(height: 12),
                  Text(
                      _error ??
                          (_more
                              ? '本页作品已被筛选'
                              : widget.discover
                                  ? '暂时没有可显示的作品'
                                  : '没有找到匹配的作品'),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 6),
                  Text(
                      _error == null
                          ? '可以试试其他标签、分级或图源'
                          : auth
                              ? '请检查当前图源的账号设置'
                              : '请检查网络或切换图源',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: cs.onSurfaceVariant)),
                  const SizedBox(height: 16),
                  Wrap(spacing: 12, alignment: WrapAlignment.center, children: [
                    OutlinedButton(
                        onPressed: _more ? _load : reload,
                        child: Text(_more && _error == null ? '查看下一页' : '重试')),
                    if (auth)
                      FilledButton(
                          onPressed: () => Navigator.of(context).push(
                              SakuraPageRoute(
                                  builder: (_) => const SiteAccountsPage())),
                          child: const Text('站点账号')),
                  ]),
                ],
              )));
    }
    return RefreshIndicator(
      onRefresh: reload,
      child: ArtworkGrid(
        controller: _scroll,
        items: _items,
        bottomPadding: widget.bottomPadding,
        loading: _busy,
        onMore: _more ? _load : null,
        failed: _error != null,
      ),
    );
  }
}

/// 独立推送式搜索结果页：保留完整导航栈与严密逐级返回（结果页 -> 搜索页/上一详情页 -> 主页）。
class SearchResultsPage extends StatelessWidget {
  final String query;
  final String uploader;
  final String artist;
  final String? sort;

  const SearchResultsPage({
    super.key,
    required this.query,
    this.uploader = '',
    this.artist = '',
    this.sort,
  });

  String _buildTitle() {
    final q = query.trim();
    if (q.isNotEmpty) return q;
    final parts = <String>[
      if (artist.trim().isNotEmpty) '画师:${artist.trim()}',
      if (uploader.trim().isNotEmpty) '上传:${uploader.trim()}',
    ];
    return parts.isNotEmpty ? parts.join(' · ') : '搜索结果';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final siteConfig = context.watch<SiteConfigProvider>();
    final recentNotifier = context.watch<RecentTagsNotifier>();
    final isSavedQuick = recentNotifier.hasQuickSearch(
      query: query,
      uploader: uploader,
      artist: artist,
      sort: sort,
    );
    final title = _buildTitle();
    final filterParts = <String>[
      siteConfig.currentSource.name,
      if (query.trim().isNotEmpty && artist.trim().isNotEmpty)
        '画师:${artist.trim()}',
      if (query.trim().isNotEmpty && uploader.trim().isNotEmpty)
        '上传:${uploader.trim()}',
      if (sort != null && sort!.trim().isNotEmpty) '排序:${sort!.trim()}',
    ];

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: '返回',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            Text(
              filterParts.join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
            ),
          ],
        ),
        actions: [
          RatingFilterPill(
            mode: siteConfig.ratingFilter,
            onSelected: siteConfig.setRatingFilter,
            padding: const EdgeInsets.only(right: 4),
          ),
          IconButton(
            tooltip: isSavedQuick ? '已加入快速搜索' : '收藏到快速搜索',
            icon: Icon(
              isSavedQuick
                  ? Icons.bookmark_rounded
                  : Icons.bookmark_add_outlined,
              size: 21,
              color: isSavedQuick ? cs.primary : null,
            ),
            onPressed: () async {
              await recentNotifier.toggleQuickSearch(
                query: query,
                uploader: uploader,
                artist: artist,
                sort: sort,
                label: title,
              );
            },
          ),
          Builder(
            builder: (btnCtx) => IconButton(
              tooltip: '快速搜索预设',
              icon: const Icon(Icons.bookmarks_outlined, size: 20),
              onPressed: () => Scaffold.of(btnCtx).openEndDrawer(),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      endDrawer: const QuickSearchDrawer(),
      endDrawerEnableOpenDragGesture: true,
      body: Builder(
        builder: (innerCtx) => SakuraDrawerSwipeDetector(
          onSwipeLeftFromRight: () => Scaffold.of(innerCtx).openEndDrawer(),
          child: SearchResultsView(
            query: query,
            uploader: uploader,
            artist: artist,
            sort: sort,
          ),
        ),
      ),
    );
  }
}
