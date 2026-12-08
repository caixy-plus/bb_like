import 'package:flutter/material.dart';

import '../models/bili_models.dart';
import '../services/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/responsive_video_grid.dart';
import '../widgets/video_card.dart';

/// Home recommendation feed (`推荐`) with refresh and infinite scroll.
class FeedScreen extends StatefulWidget {
  const FeedScreen({
    super.key,
    required this.onOpenVideo,
    required this.onOpenUp,
  });

  final void Function(VideoItem video) onOpenVideo;
  final void Function(VideoItem video) onOpenUp;

  @override
  State<FeedScreen> createState() => FeedScreenState();
}

class FeedScreenState extends State<FeedScreen> {
  final List<VideoItem> _videos = [];
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  int _freshIdx = 1;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      reload();
    }
  }

  Future<void> reload() async {
    setState(() {
      _loading = _videos.isEmpty;
      _error = null;
      _freshIdx = 1;
    });
    try {
      final api = AppScope.of(context).api;
      final items = await api.fetchRecommended(freshIdx: 1, ps: 20);
      if (!mounted) return;
      setState(() {
        _videos
          ..clear()
          ..addAll(items);
        _loading = false;
        _freshIdx = 2;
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
    if (_loadingMore) return;
    setState(() => _loadingMore = true);
    try {
      final api = AppScope.of(context).api;
      final items = await api.fetchRecommended(freshIdx: _freshIdx, ps: 20);
      if (!mounted) return;
      final existingBvids = _videos.map((v) => v.bvid).toSet();
      final fresh =
          items.where((v) => !existingBvids.contains(v.bvid)).toList();
      setState(() {
        _videos.addAll(fresh);
        _freshIdx++;
        _loadingMore = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    if (_loading && _videos.isEmpty) {
      return const VideoGridSkeleton();
    }

    if (_error != null && _videos.isEmpty) {
      return FeedStatusView(
        icon: Icons.wifi_off_rounded,
        title: '推荐内容加载失败',
        subtitle: _error,
        actionLabel: '重新加载',
        onAction: reload,
      );
    }

    if (_videos.isEmpty) {
      return FeedStatusView(
        icon: Icons.inbox_outlined,
        title: '暂无推荐视频',
        actionLabel: '换一批',
        onAction: reload,
      );
    }

    return ResponsiveVideoGrid(
      videos: _videos,
      onVideoTap: widget.onOpenVideo,
      onAuthorTap: widget.onOpenUp,
      onRefresh: reload,
      onLoadMore: _loadMore,
      loadingMore: _loadingMore,
      header: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
        child: Row(
          children: [
            Text(
              '为你推荐',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: p.textPrimary,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '简洁无广告 · 实时直连',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: p.textMuted,
                ),
              ),
            ),
            const SizedBox(width: 8),
            TextButton.icon(
              onPressed: reload,
              style: TextButton.styleFrom(
                foregroundColor: p.textSecondary,
                backgroundColor: p.surfaceElevated,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('换一换', style: TextStyle(fontSize: 12.5)),
            ),
          ],
        ),
      ),
    );
  }
}
