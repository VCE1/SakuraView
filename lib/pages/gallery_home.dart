import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'package:vce1_sakuraview/pages/about_page.dart';
import 'package:vce1_sakuraview/pages/blacklist_page.dart';
import 'package:vce1_sakuraview/pages/history_page.dart';
import 'package:vce1_sakuraview/pages/search_page.dart';
import 'package:vce1_sakuraview/pages/site_accounts_page.dart';
import 'package:vce1_sakuraview/pages/source_management_page.dart';
import 'package:vce1_sakuraview/providers/base_download_notifier.dart';
import 'package:vce1_sakuraview/providers/settings_provider.dart';
import 'package:vce1_sakuraview/providers/site_config_provider.dart';
import 'package:vce1_sakuraview/utils/settings_page.dart';
import 'package:vce1_sakuraview/utils/settings_service.dart';
import 'package:vce1_sakuraview/widgets/common/favorite_display_widget.dart';
import 'package:vce1_sakuraview/widgets/common/quick_search_drawer.dart';
import 'package:vce1_sakuraview/widgets/common/rating_filter_pill.dart';
import 'package:vce1_sakuraview/widgets/common/sakura_drawer_swipe_region.dart';
import 'package:vce1_sakuraview/widgets/common/sakura_page_route.dart';
import 'package:vce1_sakuraview/widgets/common/search_results_page.dart';
import 'package:vce1_sakuraview/widgets/drawer_widget.dart';

class GalleryHome extends StatefulWidget {
  const GalleryHome({super.key, required this.desktop});
  final bool desktop;

  @override
  State<GalleryHome> createState() => _GalleryHomeState();
}

class _GalleryHomeState extends State<GalleryHome> {
  final _scaffold = GlobalKey<ScaffoldState>();
  final _search = GlobalKey<SearchPageState>();
  final _discover = GlobalKey<SearchResultsViewState>();
  int _tab = 0;
  bool _navVisible = true;

  void _push(Widget page) {
    _search.currentState?.dismissInput();
    Navigator.push(context, SakuraPageRoute(builder: (_) => page));
  }

  void _select(int index, {bool focus = false}) {
    if (index == 3) {
      Navigator.pushNamed(context, '/downloads');
      return;
    }
    if (index == 4) {
      _push(const HistoryPage());
      return;
    }
    if (index != 1) _search.currentState?.dismissInput();
    if (index == 0 && _tab == 0) _discover.currentState?.scrollToStart();
    setState(() {
      _tab = index;
      _navVisible = true;
    });
    if (index == 1 && focus) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _search.currentState?.focusSearch());
    }
  }

  void _refresh() {
    if (_tab == 0) _discover.currentState?.reload();
    if (_tab == 1) _search.currentState?.refreshResults();
  }

  void _back() {
    final scaffold = _scaffold.currentState;
    if (scaffold == null) return;
    if (scaffold.isEndDrawerOpen) {
      scaffold.closeEndDrawer();
    } else if (scaffold.isDrawerOpen) {
      scaffold.closeDrawer();
    } else if (_tab == 1 && (_search.currentState?.dismissInput() ?? false)) {
      return;
    } else if (_tab != 0) {
      _select(0);
    }
  }

  AppDrawer _drawer(SiteConfigProvider site) => AppDrawer(
        isSafeMode: site.safeMode,
        onSafeModeChanged: site.setSafeMode,
        ratingFilter: site.ratingFilter,
        onRatingFilterChanged: site.setRatingFilter,
        onSiteChanged: site.setSourceById,
        activeIndex: _tab,
        onHomeTapped: () => _select(0),
        onSearchTapped: () => _select(1, focus: widget.desktop),
        onFavoritesTapped: () => _select(2),
        onDownloadsTapped: () => _select(3),
        onHistoryTapped: () => _select(4),
        onSettingsTapped: () => _push(const SettingsPage()),
        onBlacklistTapped: () => _push(const BlacklistPage()),
        onSiteAccountsTapped: () => _push(const SiteAccountsPage()),
        onAboutTapped: () => _push(const AboutPage()),
      );

  @override
  Widget build(BuildContext context) {
    final site = context.watch<SiteConfigProvider>();
    final settings = SettingsProvider.maybeOf(context);
    final navMode = settings?.floatingNavMode ?? FloatingNavMode.auto;
    final size = MediaQuery.sizeOf(context);
    final desktop = widget.desktop;
    final rail = size.width >= (desktop ? 860 : 760) && size.height >= 440;
    final full = rail && desktop && size.width >= 1080;
    final narrow = !rail && desktop;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    final shortSearch = !desktop &&
        _tab == 1 &&
        keyboard &&
        size.height - MediaQuery.viewInsetsOf(context).bottom < 250;
    final showBottom = !rail &&
        !keyboard &&
        (narrow ||
            navMode == FloatingNavMode.always ||
            (navMode == FloatingNavMode.auto && _navVisible));

    // Keep the tab stack at a stable location when the window crosses breakpoints.
    Widget workspace(Widget? field, Widget results) {
      return Column(children: [
        if (!shortSearch) _toolbar(site, field: field, full: full, rail: rail),
        if (!shortSearch) const Divider(),
        Expanded(
          key: const ValueKey('pages'),
          child: IndexedStack(index: _tab, sizing: StackFit.expand, children: [
            for (final (index, page) in <Widget>[
              SearchResultsView.discover(key: _discover),
              results,
              const FavoriteDisplayWidget(topPadding: 4, bottomPadding: 20),
            ].indexed)
              TickerMode(
                  enabled: index == _tab,
                  child: ExcludeFocus(
                      excluding: index != _tab,
                      child: HeroMode(enabled: index == _tab, child: page))),
          ]),
        ),
      ]);
    }

    final content = desktop
        ? SearchPage(
            key: _search,
            desktopBuilder: workspace,
            active: _tab == 1,
            onActivate: () {
              if (_tab != 1) _select(1);
            })
        : workspace(null, SearchPage(key: _search, active: _tab == 1));
    final body = Row(children: [
      if (rail)
        _Sidebar(
          extended: full,
          desktop: desktop,
          index: _tab,
          site: site,
          onSelect: (i) => _select(i, focus: desktop && i == 1),
          onSettings: () => _push(const SettingsPage()),
          onManage: () => _push(const SourceManagementPage()),
          onAccounts: () => _push(const SiteAccountsPage()),
          onBlacklist: () => _push(const BlacklistPage()),
          onAbout: () => _push(const AboutPage()),
        ),
      if (rail) const VerticalDivider(),
      Expanded(key: const ValueKey('workspace'), child: content),
    ]);

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyF, control: true): () =>
            _select(1, focus: true),
        const SingleActivator(LogicalKeyboardKey.keyR, control: true): _refresh,
        const SingleActivator(LogicalKeyboardKey.f5): _refresh,
        const SingleActivator(LogicalKeyboardKey.keyD, control: true): () =>
            _select(3),
        const SingleActivator(LogicalKeyboardKey.comma, control: true): () =>
            _push(const SettingsPage()),
        const SingleActivator(LogicalKeyboardKey.escape): _back,
        const SingleActivator(LogicalKeyboardKey.digit1, control: true): () =>
            _select(0),
        const SingleActivator(LogicalKeyboardKey.digit2, control: true): () =>
            _select(1, focus: true),
        const SingleActivator(LogicalKeyboardKey.digit3, control: true): () =>
            _select(2),
      },
      child: FocusScope(
          autofocus: true,
          child: PopScope(
            canPop: _tab == 0,
            onPopInvokedWithResult: (popped, _) {
              if (!popped) _back();
            },
            child: Scaffold(
              key: _scaffold,
              drawer: desktop && rail ? null : _drawer(site),
              drawerEnableOpenDragGesture: !desktop,
              endDrawer: const QuickSearchDrawer(),
              endDrawerEnableOpenDragGesture: !desktop,
              body: SafeArea(
                bottom: rail || !showBottom,
                child: desktop
                    ? body
                    : NotificationListener<UserScrollNotification>(
                        onNotification: (event) {
                          if (!rail &&
                              navMode == FloatingNavMode.auto &&
                              event.depth == 0 &&
                              event.metrics.axis == Axis.vertical &&
                              event.direction != ScrollDirection.idle) {
                            final show =
                                event.direction == ScrollDirection.forward ||
                                    event.metrics.pixels < 60 ||
                                    event.metrics.extentAfter < 12;
                            if (show != _navVisible) {
                              setState(() => _navVisible = show);
                            }
                          }
                          return false;
                        },
                        child: SakuraDrawerSwipeDetector(
                          onSwipeRightFromLeft: () =>
                              _scaffold.currentState?.openDrawer(),
                          onSwipeLeftFromRight: () =>
                              _scaffold.currentState?.openEndDrawer(),
                          child: body,
                        ),
                      ),
              ),
              bottomNavigationBar: rail || keyboard
                  ? null
                  : ClipRect(
                      child: AnimatedAlign(
                        heightFactor: showBottom ? 1 : 0,
                        alignment: Alignment.topCenter,
                        duration: const Duration(milliseconds: 160),
                        curve: Curves.easeOutCubic,
                        child: ExcludeFocus(
                            excluding: !showBottom,
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Divider(),
                                  NavigationBar(
                                    selectedIndex: _tab,
                                    height:
                                        narrow || size.height < 480 ? 54 : 62,
                                    onDestinationSelected: (i) =>
                                        _select(i, focus: i == 1),
                                    destinations: [
                                      for (final item in _destinations.take(4))
                                        NavigationDestination(
                                            icon: _navIcon(item),
                                            label: item.label),
                                    ],
                                  ),
                                ])),
                      ),
                    ),
            ),
          )),
    );
  }

  Widget _toolbar(SiteConfigProvider site,
      {required Widget? field, required bool full, required bool rail}) {
    final desktop = widget.desktop;
    final cs = Theme.of(context).colorScheme;
    final title = ['发现', '搜索', '我的收藏'][_tab];
    return LayoutBuilder(builder: (context, constraints) {
      final width = constraints.maxWidth;
      final showMenu = !desktop || !rail;
      final compact = width < 590;
      final smallDesktop = desktop && width < 660;
      final source = PopupMenuButton<String>(
        position: PopupMenuPosition.under,
        tooltip: '切换图站',
        onSelected: site.setSourceById,
        itemBuilder: (_) => [
          for (final source in site.enabledSources)
            CheckedPopupMenuItem(
                value: source.id,
                checked: source.id == site.currentSourceId,
                child: Text(source.name)),
        ],
        child: SizedBox(
            height: 44,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Flexible(
                  child: Text(site.currentSource.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: desktop ? 16 : 17,
                          fontWeight: FontWeight.w600,
                          color: cs.onSurface))),
              Icon(Icons.keyboard_arrow_down,
                  size: 18, color: cs.onSurfaceVariant),
            ])),
      );
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: showMenu ? 4 : 18),
        child: SizedBox(
          height: desktop ? 66 : 54,
          child: Row(children: [
            if (showMenu)
              IconButton(
                  tooltip: '导航菜单',
                  icon: const Icon(Icons.menu_rounded),
                  onPressed: () => _scaffold.currentState?.openDrawer()),
            if (full || (!desktop && _tab != 0))
              Flexible(
                  flex: desktop ? 0 : 1,
                  fit: desktop ? FlexFit.loose : FlexFit.tight,
                  child: Text(title,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                      style: TextStyle(
                          fontSize: desktop ? 20 : 17,
                          fontWeight: FontWeight.w600,
                          color: cs.onSurface))),
            if (!full && !smallDesktop && (_tab == 0 || desktop || !compact))
              Flexible(
                  flex: desktop ? 0 : 1,
                  fit: desktop ? FlexFit.loose : FlexFit.tight,
                  child: ConstrainedBox(
                      constraints:
                          BoxConstraints(maxWidth: desktop ? 136 : 200),
                      child: source)),
            if (field != null) ...[
              SizedBox(width: smallDesktop ? 0 : 20),
              Expanded(
                  flex: 5,
                  child: Align(
                      alignment: Alignment.centerLeft,
                      child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 530),
                          child: field))),
              const SizedBox(width: 8),
            ] else
              const SizedBox(width: 6),
            if (!desktop || width >= 480)
              RatingFilterPill(
                  mode: site.ratingFilter, onSelected: site.setRatingFilter),
            if (width >= 380) _GridMenu(),
            IconButton(
                tooltip: '快速搜索预设',
                icon: const Icon(Icons.bookmarks_outlined, size: 20),
                onPressed: () => _scaffold.currentState?.openEndDrawer()),
            if (_tab == 0 && !compact)
              IconButton(
                  tooltip: '刷新 (F5)',
                  onPressed: _refresh,
                  icon: const Icon(Icons.refresh_rounded)),
          ]),
        ),
      );
    });
  }
}

typedef _Destination = ({String label, IconData icon});
const _destinations = <_Destination>[
  (label: '发现', icon: Icons.grid_view_outlined),
  (label: '搜索', icon: Icons.search_rounded),
  (label: '收藏', icon: Icons.favorite_border_rounded),
  (label: '下载', icon: Icons.file_download_outlined),
  (label: '历史', icon: Icons.history_rounded),
];

Widget _navIcon(_Destination item) {
  if (item.icon != Icons.file_download_outlined) return Icon(item.icon);
  return Selector<BaseDownloadNotifier?, int>(
    selector: (_, downloads) => downloads?.downloadingTasks.length ?? 0,
    builder: (_, count, icon) =>
        Badge.count(count: count, isLabelVisible: count > 0, child: icon),
    child: Icon(item.icon),
  );
}

class _GridMenu extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final settings = SettingsProvider.maybeOf(context);
    if (settings == null) return const SizedBox.shrink();
    final preset = settings.gridSizePreset;
    return PopupMenuButton<GridSizePreset>(
      tooltip: '缩略图大小',
      position: PopupMenuPosition.under,
      icon: Icon(
          switch (preset) {
            GridSizePreset.large => Icons.crop_square,
            GridSizePreset.standard => Icons.grid_view_outlined,
            GridSizePreset.compact => Icons.apps_rounded,
          },
          size: 21),
      onSelected: settings.setGridSizePreset,
      itemBuilder: (_) => [
        for (final p in GridSizePreset.values)
          CheckedPopupMenuItem(
              value: p, checked: p == preset, child: Text(p.label)),
      ],
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar(
      {required this.extended,
      required this.desktop,
      required this.index,
      required this.site,
      required this.onSelect,
      required this.onSettings,
      required this.onManage,
      required this.onAccounts,
      required this.onBlacklist,
      required this.onAbout});
  final bool extended;
  final bool desktop;
  final int index;
  final SiteConfigProvider site;
  final ValueChanged<int> onSelect;
  final VoidCallback onSettings, onManage, onAccounts, onBlacklist, onAbout;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final width = extended ? 188.0 : 68.0;
    final options = [
      ('图源管理', onManage),
      ('站点账号', onAccounts),
      ('黑名单', onBlacklist),
      ('关于', onAbout)
    ];
    return Material(
        color: cs.surfaceContainerLow,
        child: SizedBox(
          width: width,
          child: Column(children: [
            if (extended)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 22, 12, 24),
                child: Row(children: [
                  Icon(Icons.photo_library_outlined,
                      color: cs.primary, size: 21),
                  const SizedBox(width: 10),
                  Flexible(
                      child: Text('SakuraView',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: cs.onSurface,
                              fontSize: 17,
                              letterSpacing: -0.4,
                              fontWeight: FontWeight.w600))),
                ]),
              )
            else
              const SizedBox(height: 10),
            Expanded(
                child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    IntrinsicHeight(
                        child: NavigationRail(
                      key: ValueKey(extended),
                      extended: extended,
                      minWidth: 52,
                      minExtendedWidth: width - 16,
                      backgroundColor: Colors.transparent,
                      useIndicator: !extended,
                      indicatorShape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                      indicatorColor: cs.primaryContainer,
                      labelType: extended
                          ? NavigationRailLabelType.none
                          : NavigationRailLabelType.all,
                      selectedLabelTextStyle: Theme.of(context)
                          .textTheme
                          .labelLarge
                          ?.copyWith(
                              color: cs.primary,
                              fontSize: extended ? 14 : 11.5,
                              fontWeight: FontWeight.w600),
                      unselectedLabelTextStyle: Theme.of(context)
                          .textTheme
                          .labelLarge
                          ?.copyWith(
                              color: cs.onSurfaceVariant,
                              fontSize: extended ? 14 : 11.5),
                      selectedIconTheme:
                          IconThemeData(color: cs.primary, size: 21),
                      unselectedIconTheme:
                          IconThemeData(color: cs.onSurfaceVariant, size: 21),
                      selectedIndex: index,
                      onDestinationSelected: onSelect,
                      destinations: [
                        for (final item in _destinations)
                          NavigationRailDestination(
                              icon: _navIcon(item), label: Text(item.label)),
                      ],
                    )),
                    if (extended) ...[
                      const SizedBox(height: 14),
                      const Divider(indent: 10, endIndent: 10),
                      const SizedBox(height: 10),
                      Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: Row(children: [
                            Text('图源',
                                style: TextStyle(
                                    color: cs.onSurfaceVariant, fontSize: 12)),
                            const Spacer(),
                            IconButton(
                                tooltip: '图源管理',
                                onPressed: onManage,
                                icon: const Icon(Icons.tune_rounded, size: 17)),
                          ])),
                      for (final source in site.enabledSources)
                        _source(context, source.id, source.name),
                    ],
                  ]),
            )),
            if (desktop) ...[
              const Divider(indent: 12, endIndent: 12),
              Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                  child: Flex(
                      direction: extended ? Axis.horizontal : Axis.vertical,
                      children: [
                        if (extended)
                          Expanded(
                              child: TextButton.icon(
                                  style: TextButton.styleFrom(
                                      alignment: Alignment.centerLeft,
                                      foregroundColor: cs.onSurfaceVariant),
                                  onPressed: onSettings,
                                  icon: const Icon(Icons.settings_outlined,
                                      size: 19),
                                  label: const Text('设置')))
                        else
                          IconButton(
                              tooltip: '设置 (Ctrl+,)',
                              onPressed: onSettings,
                              icon: const Icon(Icons.settings_outlined,
                                  size: 20)),
                        PopupMenuButton<int>(
                            tooltip: '更多',
                            icon: const Icon(Icons.more_horiz),
                            onSelected: (i) => options[i].$2(),
                            itemBuilder: (_) => [
                                  for (final (i, option) in options.indexed)
                                    PopupMenuItem(
                                        value: i, child: Text(option.$1)),
                                ]),
                      ])),
            ],
          ]),
        ));
  }

  Widget _source(BuildContext context, String id, String name) {
    final cs = Theme.of(context).colorScheme;
    final selected = site.currentSourceId == id;
    return Semantics(
        selected: selected,
        button: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: () => site.setSourceById(id),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(children: [
              const SizedBox(width: 5),
              Icon(
                  selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  size: 14,
                  color: selected ? cs.primary : cs.onSurfaceVariant),
              const SizedBox(width: 19),
              Expanded(
                  child: Text(name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 14,
                          color: selected ? cs.onSurface : cs.onSurfaceVariant,
                          fontWeight:
                              selected ? FontWeight.w600 : FontWeight.w400))),
            ]),
          ),
        ));
  }
}
