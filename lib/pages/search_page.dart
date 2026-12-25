import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:vce1_sakuraview/core/sources/source_models.dart';
import 'package:vce1_sakuraview/providers/recent_tags_notifier.dart';
import 'package:vce1_sakuraview/providers/site_config_provider.dart';
import 'package:vce1_sakuraview/services/blacklist_service.dart';
import 'package:vce1_sakuraview/services/followed_tags_service.dart';
import 'package:vce1_sakuraview/widgets/common/sakura_page_route.dart';
import 'package:vce1_sakuraview/widgets/common/search_results_page.dart';
import 'package:vce1_sakuraview/widgets/common/tag_action_sheet.dart';

/// 搜索主入口页：负责标签联想补全、多条件高级筛选、最近历史与快速搜索预设。
///
/// 提交检索或点击历史标签时会以独立路由压入 [SearchResultsPage]，从而保证
/// 任意层级返回时必然先回到本搜索页（且输入法保持收起），绝不直接跳回主页。
class SearchPage extends StatefulWidget {
  final Widget Function(Widget field, Widget results)? desktopBuilder;
  final VoidCallback? onActivate;
  final bool active;
  final String? initialTag;
  final String? initialQuery;

  const SearchPage({
    super.key,
    this.initialTag,
    this.initialQuery,
    this.desktopBuilder,
    this.onActivate,
    this.active = true,
  });

  @override
  State<SearchPage> createState() => SearchPageState();
}

class SearchPageState extends State<SearchPage> {
  final _results = GlobalKey<SearchResultsViewState>();
  int _suggestRevision = 0;
  String? _sourceId;
  bool get _desktop => widget.desktopBuilder != null;

  void focusSearch() {
    _searchFocusNode.requestFocus();
    _searchController.selection = TextSelection(
        baseOffset: 0, extentOffset: _searchController.text.length);
  }

  void refreshResults() => _results.currentState?.reload();

  void _cancelSuggestions() {
    ++_suggestRevision;
    _suggestDebounce?.cancel();
    _suggestions = const [];
    _isSuggestLoading = false;
  }

  bool dismissInput() {
    final hadPanel =
        _showFilters || _suggestions.isNotEmpty || _isSuggestLoading;
    _unfocusAll();
    setState(() {
      _cancelSuggestions();
      _showFilters = false;
    });
    return hadPanel;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final source = Provider.of<SiteConfigProvider>(context).currentSourceId;
    if (source != _sourceId) {
      _sourceId = source;
      _cancelSuggestions();
      _inlineSort = _selectedSort = null;
    }
  }

  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _uploaderController = TextEditingController();
  final TextEditingController _artistController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final FocusNode _uploaderFocusNode = FocusNode();
  final FocusNode _artistFocusNode = FocusNode();

  List<TagSuggestion> _suggestions = const [];
  Timer? _suggestDebounce;
  bool _isSuggestLoading = false;
  bool _showFilters = false;
  String? _selectedSort;

  // 若旧调用方以 `SearchPage(initialQuery: ...)` 直接传入初始词，保留内嵌结果视图兼容
  String? _inlineQuery;
  String _inlineUploader = '';
  String _inlineArtist = '';
  String? _inlineSort;

  @override
  void initState() {
    super.initState();
    final incoming = (widget.initialQuery ?? widget.initialTag)?.trim();
    if (incoming != null && incoming.isNotEmpty) {
      _searchController.text = incoming;
      _inlineQuery = incoming;
    }
  }

  @override
  void didUpdateWidget(SearchPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final incoming = (widget.initialQuery ?? widget.initialTag)?.trim();
    final previous = (oldWidget.initialQuery ?? oldWidget.initialTag)?.trim();
    if (incoming != null && incoming != previous && incoming.isNotEmpty) {
      _searchController.text = incoming;
      setState(() {
        _inlineQuery = incoming;
        _suggestions = const [];
      });
    }
  }

  void _unfocusAll() {
    _searchFocusNode.unfocus();
    _uploaderFocusNode.unfocus();
    _artistFocusNode.unfocus();
  }

  @override
  void dispose() {
    _suggestDebounce?.cancel();
    _searchController.dispose();
    _uploaderController.dispose();
    _artistController.dispose();
    _searchFocusNode.dispose();
    _uploaderFocusNode.dispose();
    _artistFocusNode.dispose();
    super.dispose();
  }

  String _currentEditingToken(String text) {
    final trimmedLeft = text.trimLeft();
    if (trimmedLeft.isEmpty || text.endsWith(' ')) return '';
    final parts = text.split(RegExp(r'\s+'));
    return parts.isNotEmpty ? parts.last.trim() : '';
  }

  void _onQueryChanged(String value) {
    widget.onActivate?.call();
    setState(() {
      _cancelSuggestions();
      if (value.trim().isEmpty && _inlineQuery?.isNotEmpty == true) {
        _inlineQuery = null;
      }
    });
    final revision = _suggestRevision;
    final token = _currentEditingToken(value);
    if (token.isEmpty) return;

    final siteConfig = context.read<SiteConfigProvider>();
    if (!siteConfig.currentSource.capabilities.supportsTagAutocomplete) {
      return;
    }

    _suggestDebounce = Timer(const Duration(milliseconds: 280), () async {
      if (!mounted) return;
      setState(() => _isSuggestLoading = true);
      try {
        final suggestions = await siteConfig.apiClient.suggestTags(token);
        if (!mounted) return;
        if (revision == _suggestRevision &&
            _currentEditingToken(_searchController.text) == token) {
          setState(() {
            _suggestions = suggestions;
            _isSuggestLoading = false;
          });
        }
      } catch (_) {
        if (mounted && revision == _suggestRevision) {
          setState(() => _isSuggestLoading = false);
        }
      }
    });
  }

  void _acceptSuggestion(TagSuggestion suggestion) {
    final text = _searchController.text;
    final lastSpace = text.lastIndexOf(RegExp(r'\s'));
    final prefix = lastSpace >= 0 ? text.substring(0, lastSpace + 1) : '';
    final nextText = '$prefix${suggestion.value} ';
    _searchController.value = TextEditingValue(
      text: nextText,
      selection: TextSelection.collapsed(offset: nextText.length),
    );
    setState(_cancelSuggestions);
    _searchFocusNode.requestFocus();
  }

  Future<void> _submitSearch({
    String? overrideQuery,
    String? overrideUploader,
    String? overrideArtist,
    String? overrideSort,
  }) async {
    final query = (overrideQuery ?? _searchController.text).trim();
    final uploader = (overrideUploader ?? _uploaderController.text).trim();
    final artist = (overrideArtist ?? _artistController.text).trim();
    final sort = overrideSort ?? _selectedSort;
    if (query.isEmpty && uploader.isEmpty && artist.isEmpty) return;

    widget.onActivate?.call();
    dismissInput();
    if (query.isNotEmpty) {
      _searchController.text = query;
      unawaited(context.read<RecentTagsNotifier>().addTag(query));
    }

    if (!mounted) return;

    if (_desktop || widget.initialQuery != null || widget.initialTag != null) {
      setState(() {
        if (_inlineQuery == query &&
            _inlineUploader == uploader &&
            _inlineArtist == artist &&
            _inlineSort == sort) {
          refreshResults();
        }
        _inlineQuery = query;
        _inlineUploader = uploader;
        _inlineArtist = artist;
        _inlineSort = sort;
      });
      return;
    }

    await Navigator.of(context).push(
      SakuraPageRoute(
        builder: (_) => SearchResultsPage(
          query: query,
          uploader: uploader,
          artist: artist,
          sort: sort,
        ),
      ),
    );
    if (mounted) {
      _unfocusAll();
    }
  }

  String _categoryLabel(String cat) {
    switch (cat) {
      case 'artist':
        return '画师';
      case 'character':
        return '角色';
      case 'copyright':
        return '原作';
      case 'meta':
        return '元标签';
      default:
        return '标签';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final caps = context.watch<SiteConfigProvider>().currentSource.capabilities;
    final filtered = _uploaderController.text.trim().isNotEmpty ||
        _artistController.text.trim().isNotEmpty ||
        (_selectedSort ?? '').isNotEmpty;
    final recent = context.watch<RecentTagsNotifier>();
    final query = _inlineQuery;
    final saved = query != null &&
        recent.hasQuickSearch(
            query: query,
            uploader: _inlineUploader,
            artist: _inlineArtist,
            sort: _inlineSort);
    final hasQuery = _searchController.text.isNotEmpty;
    final field = Row(children: [
      Expanded(
          child: SizedBox(
              height: _desktop ? 38 : 44,
              child: TextField(
                controller: _searchController,
                focusNode: _searchFocusNode,
                style: const TextStyle(fontSize: 14),
                textAlignVertical: TextAlignVertical.center,
                textInputAction: TextInputAction.search,
                onChanged: _onQueryChanged,
                onSubmitted: (_) => _submitSearch(),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: '搜索标签',
                  prefixIcon: _desktop && hasQuery
                      ? IconButton(
                          tooltip: '执行搜索',
                          icon: const Icon(Icons.search_rounded, size: 20),
                          onPressed: _submitSearch,
                        )
                      : const Icon(Icons.search_rounded, size: 20),
                  prefixIconConstraints: BoxConstraints(
                      minWidth: 38, minHeight: _desktop ? 38 : 44),
                  suffixIconConstraints: BoxConstraints(
                      minWidth: 34, minHeight: _desktop ? 38 : 44),
                  contentPadding: const EdgeInsets.only(right: 8),
                  suffixIcon: hasQuery
                      ? IconButton(
                          tooltip: '清除搜索',
                          padding: EdgeInsets.zero,
                          icon: _isSuggestLoading
                              ? const SizedBox.square(
                                  dimension: 14,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 1.5))
                              : const Icon(Icons.close, size: 17),
                          onPressed: () {
                            _searchController.clear();
                            setState(() {
                              _cancelSuggestions();
                              _inlineQuery = null;
                            });
                            _searchFocusNode.requestFocus();
                          })
                      : _desktop
                          ? Padding(
                              padding: const EdgeInsets.only(right: 12),
                              child: Center(
                                  widthFactor: 1,
                                  child: Text('Ctrl F',
                                      style: TextStyle(
                                          fontSize: 12,
                                          color: cs.onSurfaceVariant))))
                          : null,
                ),
              ))),
      if (!_desktop) ...[
        const SizedBox(width: 8),
        FilledButton(
            style: FilledButton.styleFrom(
                minimumSize: const Size(56, 42),
                padding: const EdgeInsets.symmetric(horizontal: 12)),
            onPressed: _submitSearch,
            child: const Text('搜索')),
      ],
      const SizedBox(width: 4),
      IconButton(
          tooltip: '高级筛选',
          color: filtered || _showFilters ? cs.primary : cs.onSurfaceVariant,
          icon: Icon(filtered ? Icons.filter_alt_rounded : Icons.tune_rounded,
              size: 21),
          onPressed: () {
            widget.onActivate?.call();
            _unfocusAll();
            setState(() {
              _cancelSuggestions();
              _showFilters = !_showFilters;
            });
          }),
      if (_desktop && widget.active && query != null)
        IconButton(
            tooltip: saved ? '已加入快速搜索' : '收藏到快速搜索',
            icon: Icon(saved ? Icons.bookmark : Icons.bookmark_add_outlined,
                size: 20),
            onPressed: () => recent.toggleQuickSearch(
                query: query,
                uploader: _inlineUploader,
                artist: _inlineArtist,
                sort: _inlineSort,
                label: query.isNotEmpty
                    ? query
                    : [_inlineArtist, _inlineUploader].join(' ').trim())),
    ]);

    final results = GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: dismissInput,
      child: LayoutBuilder(builder: (context, box) {
        final showPanel = _suggestions.isNotEmpty || _showFilters;
        return Column(children: [
          if (showPanel)
            ConstrainedBox(
                constraints: BoxConstraints(
                    maxWidth: 760, maxHeight: box.maxHeight * 0.82),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
                  child: _suggestions.isNotEmpty
                      ? _buildSuggestionsPanel(context)
                      : _buildFilterPanel(context, caps),
                )),
          Expanded(
              child: query != null
                  ? SearchResultsView(
                      key: _results,
                      query: query,
                      uploader: _inlineUploader,
                      artist: _inlineArtist,
                      sort: _inlineSort)
                  : _buildSearchHub(theme)),
        ]);
      }),
    );

    if (_desktop) return widget.desktopBuilder!(field, results);
    return Material(
        type: MaterialType.transparency,
        child: Column(children: [
          ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 62),
              child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 8, 8),
                  child: Center(
                    child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: field),
                  ))),
          Expanded(child: results),
        ]));
  }

  Widget _buildFilterPanel(BuildContext context, SourceCapabilities caps) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _artistController,
                  focusNode: _artistFocusNode,
                  enabled: caps.supportsArtistFilter,
                  style: const TextStyle(fontSize: 13),
                  decoration: InputDecoration(
                    labelText: '画师筛选',
                    hintText: caps.supportsArtistFilter ? '输入画师名' : '当前图源不支持',
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _submitSearch(),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _uploaderController,
                  focusNode: _uploaderFocusNode,
                  enabled: caps.supportsUploaderFilter,
                  style: const TextStyle(fontSize: 13),
                  decoration: InputDecoration(
                    labelText: '上传者筛选',
                    hintText:
                        caps.supportsUploaderFilter ? '输入上传者用户名' : '当前图源不支持',
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _submitSearch(),
                ),
              ),
            ],
          ),
          if (caps.supportsSort && caps.sortOptions.isNotEmpty) ...[
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: caps.sortOptions.map((opt) {
                  final selected = (_selectedSort ?? '') == opt.value;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label:
                          Text(opt.label, style: const TextStyle(fontSize: 12)),
                      selected: selected,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) {
                        setState(() => _selectedSort = opt.value);
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
          if (caps.uploaderHint != null || caps.artistHint != null) ...[
            const SizedBox(height: 6),
            Text(
              [
                if (!caps.supportsUploaderFilter && caps.uploaderHint != null)
                  caps.uploaderHint!,
                if (caps.artistHint != null) caps.artistHint!,
              ].join(' · '),
              style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () {
                  _uploaderController.clear();
                  _artistController.clear();
                  setState(() => _selectedSort = null);
                },
                child: const Text('重置筛选'),
              ),
              const SizedBox(width: 8),
              FilledButton.tonal(
                onPressed: _submitSearch,
                child: const Text('应用并搜索'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSuggestionsPanel(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      elevation: 3,
      color: cs.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 230),
        child: ListView.separated(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 4),
          itemCount: _suggestions.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (context, index) {
            final item = _suggestions[index];
            return ListTile(
              dense: true,
              visualDensity: VisualDensity.compact,
              title: Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13.5),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _categoryLabel(item.category),
                    style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                  ),
                  if (item.postCount != null) ...[
                    const SizedBox(width: 8),
                    Text(
                      '${item.postCount}',
                      style: TextStyle(
                        fontSize: 11,
                        color: cs.outline,
                      ),
                    ),
                  ],
                ],
              ),
              onTap: () => _acceptSuggestion(item),
            );
          },
        ),
      ),
    );
  }

  Widget _buildSearchHub(ThemeData theme) {
    final recentTags = context.watch<RecentTagsNotifier>();
    final presets = recentTags.quickSearches;
    final tags = recentTags.tags;
    final cs = theme.colorScheme;

    return ListenableBuilder(
      listenable: Listenable.merge([
        FollowedTagsService.instance,
        BlacklistService.instance,
      ]),
      builder: (context, _) {
        final followedTags = FollowedTagsService.instance.tags;

        if (presets.isEmpty && tags.isEmpty && followedTags.isEmpty) {
          return Center(
              child: SingleChildScrollView(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.search_rounded,
                    size: 36, color: cs.onSurfaceVariant),
                const SizedBox(height: 12),
                Text(
                  '输入标签，或按画师和上传者筛选',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 15),
                ),
              ],
            ),
          ));
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (presets.isNotEmpty) ...[
                    Row(
                      children: [
                        Text(
                          '快速搜索预设',
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: cs.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          icon: const Icon(Icons.bookmarks_outlined, size: 16),
                          label: const Text('清空预设'),
                          onPressed: () => recentTags.clearQuickSearches(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: presets.map((entry) {
                        return InputChip(
                          avatar: Icon(
                            Icons.bookmark_rounded,
                            size: 16,
                            color: cs.primary,
                          ),
                          label: Text(
                            entry.label,
                            style: const TextStyle(fontSize: 13),
                          ),
                          deleteIcon: const Icon(Icons.close, size: 16),
                          onDeleted: () =>
                              recentTags.removeQuickSearch(entry.id),
                          onPressed: () => _submitSearch(
                            overrideQuery: entry.query,
                            overrideUploader: entry.uploader,
                            overrideArtist: entry.artist,
                            overrideSort: entry.sort,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(7),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (followedTags.isNotEmpty) ...[
                    Row(
                      children: [
                        Text(
                          '特别关注',
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: cs.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          icon:
                              const Icon(Icons.star_outline_rounded, size: 16),
                          label: const Text('清空关注'),
                          onPressed: () =>
                              FollowedTagsService.instance.clearAll(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: followedTags.map((tag) {
                        return GestureDetector(
                          onLongPress: () => showTagActionSheet(
                            context,
                            tag,
                            onSearchTag: () =>
                                _submitSearch(overrideQuery: tag),
                          ),
                          onSecondaryTap: () => showTagActionSheet(
                            context,
                            tag,
                            onSearchTag: () =>
                                _submitSearch(overrideQuery: tag),
                          ),
                          child: InputChip(
                            avatar: Icon(
                              Icons.star_rounded,
                              size: 16,
                              color: cs.primary,
                            ),
                            label: Text(
                              tag.replaceAll('_', ' '),
                              style: const TextStyle(fontSize: 13),
                            ),
                            deleteIcon: const Icon(Icons.close, size: 16),
                            onDeleted: () =>
                                FollowedTagsService.instance.removeTag(tag),
                            onPressed: () => _submitSearch(overrideQuery: tag),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(7),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (tags.isNotEmpty) ...[
                    Row(
                      children: [
                        Text(
                          '最近搜索',
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: cs.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          icon: const Icon(Icons.delete_sweep, size: 16),
                          label: const Text('清空'),
                          onPressed: () => recentTags.clear(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: tags.map((tag) {
                        final isFollowed =
                            FollowedTagsService.instance.isFollowed(tag);
                        return GestureDetector(
                          onLongPress: () => showTagActionSheet(
                            context,
                            tag,
                            onSearchTag: () =>
                                _submitSearch(overrideQuery: tag),
                          ),
                          onSecondaryTap: () => showTagActionSheet(
                            context,
                            tag,
                            onSearchTag: () =>
                                _submitSearch(overrideQuery: tag),
                          ),
                          child: InputChip(
                            avatar: isFollowed
                                ? Icon(
                                    Icons.star_rounded,
                                    size: 15,
                                    color: cs.primary,
                                  )
                                : null,
                            label: Text(
                              tag,
                              style: const TextStyle(fontSize: 13),
                            ),
                            deleteIcon: const Icon(Icons.close, size: 16),
                            onDeleted: () => recentTags.removeTag(tag),
                            onPressed: () => _submitSearch(overrideQuery: tag),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(7),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
