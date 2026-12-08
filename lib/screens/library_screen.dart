import 'package:flutter/material.dart';

import '../models/bili_models.dart';
import '../services/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/bili_image.dart';
import '../widgets/qr_login_dialog.dart';
import '../widgets/responsive_video_grid.dart';

/// Personal hub (`我的`) for Bilibili account login, local favorites, watch history, and preferences.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({
    super.key,
    required this.onOpenVideo,
    required this.onOpenUp,
  });

  final void Function(VideoItem video) onOpenVideo;
  final void Function(VideoItem video) onOpenUp;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  int _section = 0; // 0: 收藏, 1: 历史, 2: 设置

  Future<void> _handleLogin() async {
    final ok = await showQrLoginDialog(context);
    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('登录成功，已解锁高画质与完整评论')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = context.palette;
    final user = app.currentUser;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: p.border),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final narrow = constraints.maxWidth < 400;
                final actionBtn = user == null
                    ? FilledButton.icon(
                        onPressed: _handleLogin,
                        style: FilledButton.styleFrom(
                          backgroundColor: p.accent,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 11,
                          ),
                        ),
                        icon: const Icon(Icons.qr_code_scanner_rounded, size: 17),
                        label: const Text('扫码登录', style: TextStyle(fontSize: 13)),
                      )
                    : OutlinedButton(
                        onPressed: app.logout,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: p.textSecondary,
                          side: BorderSide(color: p.border),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        child:
                            const Text('退出登录', style: TextStyle(fontSize: 12.5)),
                      );

                final infoRow = Row(
                  children: [
                    if (user != null)
                      BiliImage(
                        url: user.face,
                        width: 54,
                        height: 54,
                        borderRadius: BorderRadius.circular(999),
                        placeholderIcon: Icons.person_rounded,
                      )
                    else
                      Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          color: p.accentSoft,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.person_outline_rounded,
                          size: 28,
                          color: p.accent,
                        ),
                      ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  user?.uname ?? '游客浏览模式',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: p.textPrimary,
                                  ),
                                ),
                              ),
                              if (user != null) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: p.surfaceElevated,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    'Lv.${user.level}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: p.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                              if (user?.isVip == true) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: p.accentSoft,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    user!.vipLabel.isNotEmpty
                                        ? user.vipLabel
                                        : '大会员',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: p.accent,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            user != null
                                ? 'UID: ${user.mid} · 收藏 ${app.favorites.length} · 历史 ${app.history.length}'
                                : '扫码登录 B站账号，解锁 1080P 高画质与完整评论区',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: p.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!narrow) ...[
                      const SizedBox(width: 12),
                      actionBtn,
                    ],
                  ],
                );

                if (narrow) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      infoRow,
                      const SizedBox(height: 12),
                      actionBtn,
                    ],
                  );
                }
                return infoRow;
              },
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 2, 20, 8),
          child: Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _TabPill(
                        label: '我的收藏 (${app.favorites.length})',
                        selected: _section == 0,
                        onTap: () => setState(() => _section = 0),
                      ),
                      const SizedBox(width: 8),
                      _TabPill(
                        label: '观看历史 (${app.history.length})',
                        selected: _section == 1,
                        onTap: () => setState(() => _section = 1),
                      ),
                      const SizedBox(width: 8),
                      _TabPill(
                        label: '偏好设置',
                        selected: _section == 2,
                        onTap: () => setState(() => _section = 2),
                      ),
                    ],
                  ),
                ),
              ),
              if (_section == 1 && app.history.isNotEmpty)
                TextButton(
                  onPressed: app.clearHistory,
                  child: Text(
                    '清空历史',
                    style: TextStyle(fontSize: 12.5, color: p.textMuted),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: _buildBody(app, p),
        ),
      ],
    );
  }

  Widget _buildBody(AppController app, AppPalette p) {
    if (_section == 0) {
      if (app.favorites.isEmpty) {
        return const FeedStatusView(
          icon: Icons.bookmark_border_rounded,
          title: '还没有收藏视频',
          subtitle: '在播放页点击「收藏」即可保存喜欢的视频',
        );
      }
      return ResponsiveVideoGrid(
        videos: app.favorites,
        hasMore: false,
        onVideoTap: widget.onOpenVideo,
        onAuthorTap: widget.onOpenUp,
      );
    }

    if (_section == 1) {
      if (app.history.isEmpty) {
        return const FeedStatusView(
          icon: Icons.history_rounded,
          title: '暂无观看历史',
          subtitle: '你观看过的视频会自动记录在这里',
        );
      }
      return ResponsiveVideoGrid(
        videos: app.history,
        hasMore: false,
        onVideoTap: widget.onOpenVideo,
        onAuthorTap: widget.onOpenUp,
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        _SettingsCard(
          title: '外观主题',
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final modeButtons = SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.light,
                        label: Text('浅色', style: TextStyle(fontSize: 12)),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        label: Text('深色', style: TextStyle(fontSize: 12)),
                      ),
                      ButtonSegment(
                        value: ThemeMode.system,
                        label: Text('跟随系统', style: TextStyle(fontSize: 12)),
                      ),
                    ],
                    selected: {app.themeMode},
                    onSelectionChanged: (set) => app.setThemeMode(set.first),
                  );
                  if (constraints.maxWidth < 460) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.palette_outlined,
                                size: 20, color: p.textSecondary),
                            const SizedBox(width: 12),
                            Text(
                              '显示模式',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: p.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        SizedBox(width: double.infinity, child: modeButtons),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Icon(Icons.palette_outlined,
                          size: 20, color: p.textSecondary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          '显示模式',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: p.textPrimary,
                          ),
                        ),
                      ),
                      modeButtons,
                    ],
                  );
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _SettingsCard(
          title: '播放器与弹幕',
          children: [
            SwitchListTile(
              title: Text(
                '默认开启弹幕',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: p.textPrimary,
                ),
              ),
              subtitle: Text(
                '播放视频时自动加载并展示实时弹幕',
                style: TextStyle(fontSize: 12, color: p.textMuted),
              ),
              value: app.danmakuEnabled,
              activeThumbColor: p.accent,
              onChanged: app.setDanmakuEnabled,
            ),
            Divider(color: p.border),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              child: Row(
                children: [
                  Text(
                    '弹幕不透明度',
                    style: TextStyle(fontSize: 14, color: p.textPrimary),
                  ),
                  const Spacer(),
                  Text(
                    '${(app.danmakuOpacity * 100).round()}%',
                    style: TextStyle(fontSize: 13, color: p.textSecondary),
                  ),
                ],
              ),
            ),
            Slider(
              value: app.danmakuOpacity,
              min: 0.2,
              max: 1.0,
              activeColor: p.accent,
              onChanged: app.setDanmakuOpacity,
            ),
            Divider(color: p.border),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              child: Row(
                children: [
                  Text(
                    '弹幕字号',
                    style: TextStyle(fontSize: 14, color: p.textPrimary),
                  ),
                  const Spacer(),
                  Text(
                    '${app.danmakuFontSize.round()} px',
                    style: TextStyle(fontSize: 13, color: p.textSecondary),
                  ),
                ],
              ),
            ),
            Slider(
              value: app.danmakuFontSize,
              min: 12.0,
              max: 22.0,
              divisions: 10,
              activeColor: p.accent,
              onChanged: app.setDanmakuFontSize,
            ),
          ],
        ),
        const SizedBox(height: 14),
        _SettingsCard(
          title: '本地数据',
          children: [
            ListTile(
              leading: Icon(Icons.cleaning_services_outlined, color: p.textSecondary),
              title: Text(
                '清除搜索记录',
                style: TextStyle(fontSize: 14, color: p.textPrimary),
              ),
              trailing: Text(
                '${app.searchHistory.length} 条',
                style: TextStyle(fontSize: 12.5, color: p.textMuted),
              ),
              onTap: () {
                app.clearSearchHistory();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('已清除搜索历史')),
                );
              },
            ),
            Divider(color: p.border),
            ListTile(
              leading: Icon(Icons.info_outline_rounded, color: p.textSecondary),
              title: Text(
                '关于 BiliPure · 轻享B站',
                style: TextStyle(fontSize: 14, color: p.textPrimary),
              ),
              subtitle: Text(
                '极简纯净版 Bilibili 客户端 · 直连官方公共接口',
                style: TextStyle(fontSize: 12, color: p.textMuted),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _TabPill extends StatelessWidget {
  const _TabPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? p.accentSoft : p.surfaceElevated,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? p.accent.withValues(alpha: 0.45) : p.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? p.accent : p.textPrimary,
          ),
        ),
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: p.textSecondary,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.border),
          ),
          child: Column(children: children),
        ),
      ],
    );
  }
}
