import 'package:flutter/material.dart';

import '../models/bili_models.dart';
import '../services/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/bili_image.dart';
import '../widgets/qr_login_dialog.dart';
import 'feed_screen.dart';
import 'library_screen.dart';
import 'popular_screen.dart';
import 'ranking_screen.dart';
import 'search_screen.dart';
import 'up_space_screen.dart';
import 'video_player_screen.dart';

/// Responsive shell adapting between desktop minimalist sidebar and mobile bottom navigation.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _selectedIndex = 0;
  final GlobalKey<FeedScreenState> _feedKey = GlobalKey<FeedScreenState>();
  final TextEditingController _topSearchController = TextEditingController();

  static const List<({IconData icon, IconData activeIcon, String label})>
      _navItems = [
    (
      icon: Icons.explore_outlined,
      activeIcon: Icons.explore_rounded,
      label: '推荐',
    ),
    (
      icon: Icons.whatshot_outlined,
      activeIcon: Icons.whatshot_rounded,
      label: '热门',
    ),
    (
      icon: Icons.leaderboard_outlined,
      activeIcon: Icons.leaderboard_rounded,
      label: '排行',
    ),
    (
      icon: Icons.person_outline_rounded,
      activeIcon: Icons.person_rounded,
      label: '我的',
    ),
  ];

  @override
  void dispose() {
    _topSearchController.dispose();
    super.dispose();
  }

  void _openVideo(VideoItem video) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VideoPlayerScreen(
          initialVideo: video,
          onOpenUp: (mid, name, face) => _openUpByInfo(mid, name, face),
        ),
      ),
    );
  }

  void _openUpFromVideo(VideoItem video) {
    _openUpByInfo(video.authorMid, video.authorName, video.authorFace);
  }

  void _openUpByInfo(int mid, String name, String face) {
    if (mid <= 0) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => UpSpaceScreen(
          mid: mid,
          initialName: name,
          initialAvatar: face,
          onOpenVideo: _openVideo,
        ),
      ),
    );
  }

  void _openSearch([String initialQuery = '']) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SearchScreen(
          initialQuery: initialQuery,
          onOpenVideo: _openVideo,
          onOpenUp: _openUpFromVideo,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 840;
        final isExpandedSidebar = constraints.maxWidth >= 1180;

        final body = IndexedStack(
          index: _selectedIndex,
          children: [
            FeedScreen(
              key: _feedKey,
              onOpenVideo: _openVideo,
              onOpenUp: _openUpFromVideo,
            ),
            PopularScreen(
              onOpenVideo: _openVideo,
              onOpenUp: _openUpFromVideo,
            ),
            RankingScreen(
              onOpenVideo: _openVideo,
              onOpenUp: _openUpFromVideo,
            ),
            LibraryScreen(
              onOpenVideo: _openVideo,
              onOpenUp: _openUpFromVideo,
            ),
          ],
        );

        if (isDesktop) {
          return Scaffold(
            body: Row(
              children: [
                _DesktopSidebar(
                  expanded: isExpandedSidebar,
                  selectedIndex: _selectedIndex,
                  navItems: _navItems,
                  onSelect: (idx) => setState(() => _selectedIndex = idx),
                  onRefreshFeed: () {
                    setState(() => _selectedIndex = 0);
                    _feedKey.currentState?.reload();
                  },
                ),
                VerticalDivider(color: p.border, width: 1),
                Expanded(
                  child: Column(
                    children: [
                      _DesktopTopBar(
                        controller: _topSearchController,
                        onOpenSearch: _openSearch,
                        onSubmitSearch: (q) {
                          _topSearchController.clear();
                          _openSearch(q);
                        },
                      ),
                      Expanded(child: body),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        return Scaffold(
          appBar: AppBar(
            titleSpacing: 16,
            title: Row(
              children: [
                _BrandLogo(size: 26),
                const SizedBox(width: 8),
                Text(
                  'BiliPure',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    color: p.textPrimary,
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: '搜索',
                icon: const Icon(Icons.search_rounded),
                onPressed: () => _openSearch(),
              ),
              IconButton(
                tooltip: '切换明暗主题',
                icon: Icon(
                  p.isDark
                      ? Icons.light_mode_outlined
                      : Icons.dark_mode_outlined,
                ),
                onPressed: () => AppScope.of(context).toggleLightDark(),
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: body,
          bottomNavigationBar: NavigationBar(
            selectedIndex: _selectedIndex,
            backgroundColor: p.surface,
            indicatorColor: p.accentSoft,
            elevation: 0,
            height: 64,
            onDestinationSelected: (idx) =>
                setState(() => _selectedIndex = idx),
            destinations: _navItems.map((item) {
              return NavigationDestination(
                icon: Icon(item.icon, color: p.textSecondary),
                selectedIcon: Icon(item.activeIcon, color: p.accent),
                label: item.label,
              );
            }).toList(),
          ),
        );
      },
    );
  }
}

class _DesktopSidebar extends StatelessWidget {
  const _DesktopSidebar({
    required this.expanded,
    required this.selectedIndex,
    required this.navItems,
    required this.onSelect,
    required this.onRefreshFeed,
  });

  final bool expanded;
  final int selectedIndex;
  final List<({IconData icon, IconData activeIcon, String label})> navItems;
  final void Function(int index) onSelect;
  final VoidCallback onRefreshFeed;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final app = AppScope.of(context);
    final user = app.currentUser;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: expanded ? 210 : 74,
      color: p.surface,
      child: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 16),
            InkWell(
              onTap: onRefreshFeed,
              borderRadius: BorderRadius.circular(14),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: expanded ? 18 : 12,
                  vertical: 10,
                ),
                child: Row(
                  mainAxisAlignment: expanded
                      ? MainAxisAlignment.start
                      : MainAxisAlignment.center,
                  children: [
                    const _BrandLogo(size: 30),
                    if (expanded) ...[
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'BiliPure',
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                              color: p.textPrimary,
                            ),
                          ),
                          Text(
                            '轻享 B站',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: p.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            Expanded(
              child: ListView.separated(
                padding: EdgeInsets.symmetric(horizontal: expanded ? 12 : 10),
                itemCount: navItems.length,
                separatorBuilder: (_, _) => const SizedBox(height: 4),
                itemBuilder: (context, index) {
                  final item = navItems[index];
                  final selected = selectedIndex == index;
                  return Tooltip(
                    message: expanded ? '' : item.label,
                    child: InkWell(
                      onTap: () => onSelect(index),
                      borderRadius: BorderRadius.circular(14),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        height: 44,
                        padding: EdgeInsets.symmetric(
                          horizontal: expanded ? 14 : 0,
                        ),
                        decoration: BoxDecoration(
                          color: selected ? p.accentSoft : Colors.transparent,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          mainAxisAlignment: expanded
                              ? MainAxisAlignment.start
                              : MainAxisAlignment.center,
                          children: [
                            Icon(
                              selected ? item.activeIcon : item.icon,
                              size: 21,
                              color: selected ? p.accent : p.textSecondary,
                            ),
                            if (expanded) ...[
                              const SizedBox(width: 12),
                              Text(
                                item.label,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: selected ? p.accent : p.textPrimary,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: expanded ? 12 : 10,
                vertical: 12,
              ),
              child: Column(
                children: [
                  InkWell(
                    onTap: app.toggleLightDark,
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      height: 42,
                      padding: EdgeInsets.symmetric(
                        horizontal: expanded ? 14 : 0,
                      ),
                      child: Row(
                        mainAxisAlignment: expanded
                            ? MainAxisAlignment.start
                            : MainAxisAlignment.center,
                        children: [
                          Icon(
                            p.isDark
                                ? Icons.light_mode_outlined
                                : Icons.dark_mode_outlined,
                            size: 20,
                            color: p.textSecondary,
                          ),
                          if (expanded) ...[
                            const SizedBox(width: 12),
                            Text(
                              p.isDark ? '浅色模式' : '深色模式',
                              style: TextStyle(
                                fontSize: 13.5,
                                color: p.textSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  InkWell(
                    onTap: () {
                      if (user == null) {
                        showQrLoginDialog(context);
                      } else {
                        onSelect(3);
                      }
                    },
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: expanded ? 10 : 6,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: p.surfaceElevated,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        mainAxisAlignment: expanded
                            ? MainAxisAlignment.start
                            : MainAxisAlignment.center,
                        children: [
                          if (user != null)
                            BiliImage(
                              url: user.face,
                              width: 30,
                              height: 30,
                              borderRadius: BorderRadius.circular(999),
                              placeholderIcon: Icons.person_rounded,
                            )
                          else
                            CircleAvatar(
                              radius: 15,
                              backgroundColor: p.accentSoft,
                              child: Icon(
                                Icons.person_outline_rounded,
                                size: 17,
                                color: p.accent,
                              ),
                            ),
                          if (expanded) ...[
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                user?.uname ?? '扫码登录',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: p.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DesktopTopBar extends StatelessWidget {
  const _DesktopTopBar({
    required this.controller,
    required this.onOpenSearch,
    required this.onSubmitSearch,
  });

  final TextEditingController controller;
  final void Function([String query]) onOpenSearch;
  final void Function(String query) onSubmitSearch;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Container(
      height: 62,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: p.bg,
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      child: Row(
        children: [
          const Spacer(),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Container(
              height: 38,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: p.border),
              ),
              child: Row(
                children: [
                  Icon(Icons.search_rounded, size: 18, color: p.textMuted),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: controller,
                      onSubmitted: onSubmitSearch,
                      style: TextStyle(fontSize: 13.5, color: p.textPrimary),
                      decoration: InputDecoration(
                        hintText: '搜索视频、番剧、UP 主或 BV 号...',
                        hintStyle: TextStyle(fontSize: 13, color: p.textMuted),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => onOpenSearch(controller.text),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(36, 28),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      foregroundColor: p.accent,
                    ),
                    child: const Text('热搜', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ),
          ),
          const Spacer(),
        ],
      ),
    );
  }
}

class _BrandLogo extends StatelessWidget {
  const _BrandLogo({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [p.accent, const Color(0xFFFF93B0)],
        ),
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Icon(
        Icons.play_arrow_rounded,
        color: Colors.white,
        size: size * 0.65,
      ),
    );
  }
}
