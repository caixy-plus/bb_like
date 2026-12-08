import 'package:flutter/material.dart';

import '../models/bili_models.dart';
import '../services/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/responsive_video_grid.dart';
import '../widgets/video_card.dart';

/// Partition ranking screen (`排行`) with horizontal category pills and rank badges.
class RankingScreen extends StatefulWidget {
  const RankingScreen({
    super.key,
    required this.onOpenVideo,
    required this.onOpenUp,
  });

  final void Function(VideoItem video) onOpenVideo;
  final void Function(VideoItem video) onOpenUp;

  @override
  State<RankingScreen> createState() => _RankingScreenState();
}

class _RankingScreenState extends State<RankingScreen> {
  int _selectedRid = 0;
  final Map<int, List<VideoItem>> _cache = {};
  bool _loading = true;
  String? _error;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      _load(_selectedRid);
    }
  }

  Future<void> _load(int rid, {bool forceRefresh = false}) async {
    if (!forceRefresh && _cache.containsKey(rid)) {
      setState(() {
        _loading = false;
        _error = null;
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final api = AppScope.of(context).api;
      final items = await api.fetchRanking(rid);
      if (!mounted) return;
      setState(() {
        _cache[rid] = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final currentVideos = _cache[_selectedRid] ?? const <VideoItem>[];

    return Column(
      children: [
        SizedBox(
          height: 52,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 6),
            itemCount: kBiliPartitions.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final part = kBiliPartitions[index];
              final selected = part.rid == _selectedRid;
              return GestureDetector(
                onTap: () {
                  if (_selectedRid == part.rid) return;
                  setState(() => _selectedRid = part.rid);
                  _load(part.rid);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: selected ? p.accentSoft : p.surfaceElevated,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: selected
                          ? p.accent.withValues(alpha: 0.45)
                          : p.border,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        part.icon,
                        size: 15,
                        color: selected ? p.accent : p.textSecondary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        part.name,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                          color: selected ? p.accent : p.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        Expanded(
          child: _loading && currentVideos.isEmpty
              ? const VideoGridSkeleton()
              : _error != null && currentVideos.isEmpty
                  ? FeedStatusView(
                      icon: Icons.leaderboard_outlined,
                      title: '排行榜加载失败',
                      subtitle: _error,
                      actionLabel: '重试',
                      onAction: () => _load(_selectedRid, forceRefresh: true),
                    )
                  : ResponsiveVideoGrid(
                      videos: currentVideos,
                      showRank: true,
                      hasMore: false,
                      onVideoTap: widget.onOpenVideo,
                      onAuthorTap: widget.onOpenUp,
                      onRefresh: () => _load(_selectedRid, forceRefresh: true),
                    ),
        ),
      ],
    );
  }
}
