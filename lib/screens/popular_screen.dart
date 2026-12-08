import 'package:flutter/material.dart';

import '../models/bili_models.dart';
import '../services/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/responsive_video_grid.dart';
import '../widgets/video_card.dart';

/// Popular feed (`热门`) switching cleanly between 综合热门 and 入站必刷.
class PopularScreen extends StatefulWidget {
  const PopularScreen({
    super.key,
    required this.onOpenVideo,
    required this.onOpenUp,
  });

  final void Function(VideoItem video) onOpenVideo;
  final void Function(VideoItem video) onOpenUp;

  @override
  State<PopularScreen> createState() => _PopularScreenState();
}

class _PopularScreenState extends State<PopularScreen> {
  int _tab = 0; // 0: 综合热门, 1: 入站必刷
  final List<VideoItem> _videos = [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  int _page = 1;
  String? _error;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      _reload();
    }
  }

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _error = null;
      _page = 1;
      _hasMore = true;
    });

    try {
      final api = AppScope.of(context).api;
      final items = _tab == 0
          ? await api.fetchPopular(page: 1, pageSize: 20)
          : await api.fetchPrecious(page: 1, pageSize: 24);
      if (!mounted) return;
      setState(() {
        _videos
          ..clear()
          ..addAll(items);
        _loading = false;
        _page = 2;
        _hasMore = _tab == 0 && items.length >= 15;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _loadMore() async {
    if (_tab != 0 || _loadingMore || !_hasMore) return;
    setState(() => _loadingMore = true);
    try {
      final api = AppScope.of(context).api;
      final items = await api.fetchPopular(page: _page, pageSize: 20);
      if (!mounted) return;
      final existing = _videos.map((e) => e.bvid).toSet();
      final fresh = items.where((e) => !existing.contains(e.bvid)).toList();
      setState(() {
        _videos.addAll(fresh);
        _page++;
        _loadingMore = false;
        if (items.isEmpty) _hasMore = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
          child: Row(
            children: [
              _SegmentChip(
                label: '综合热门',
                icon: Icons.whatshot_rounded,
                selected: _tab == 0,
                onTap: () {
                  if (_tab == 0) return;
                  setState(() => _tab = 0);
                  _reload();
                },
              ),
              const SizedBox(width: 10),
              _SegmentChip(
                label: '入站必刷',
                icon: Icons.workspace_premium_rounded,
                selected: _tab == 1,
                onTap: () {
                  if (_tab == 1) return;
                  setState(() => _tab = 1);
                  _reload();
                },
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _tab == 0 ? '实时全站热度榜' : 'B站经典高赞精选',
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: p.textMuted),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const VideoGridSkeleton()
              : _error != null && _videos.isEmpty
                  ? FeedStatusView(
                      icon: Icons.error_outline_rounded,
                      title: '热门内容加载失败',
                      subtitle: _error,
                      actionLabel: '重试',
                      onAction: _reload,
                    )
                  : ResponsiveVideoGrid(
                      videos: _videos,
                      onVideoTap: widget.onOpenVideo,
                      onAuthorTap: widget.onOpenUp,
                      onRefresh: _reload,
                      onLoadMore: _tab == 0 ? _loadMore : null,
                      loadingMore: _loadingMore,
                      hasMore: _hasMore,
                    ),
        ),
      ],
    );
  }
}

class _SegmentChip extends StatelessWidget {
  const _SegmentChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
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
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? p.accent : p.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? p.accent : p.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
