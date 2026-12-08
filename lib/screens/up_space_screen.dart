import 'package:flutter/material.dart';

import '../models/bili_models.dart';
import '../services/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/bili_image.dart';
import '../widgets/responsive_video_grid.dart';
import '../widgets/video_card.dart';

/// UP主 public space page showing profile card and uploaded videos.
class UpSpaceScreen extends StatefulWidget {
  const UpSpaceScreen({
    super.key,
    required this.mid,
    required this.initialName,
    this.initialAvatar = '',
    required this.onOpenVideo,
  });

  final int mid;
  final String initialName;
  final String initialAvatar;
  final void Function(VideoItem video) onOpenVideo;

  @override
  State<UpSpaceScreen> createState() => _UpSpaceScreenState();
}

class _UpSpaceScreenState extends State<UpSpaceScreen> {
  UpProfile? _profile;
  List<VideoItem> _videos = const [];
  bool _loading = true;
  String? _error;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = AppScope.of(context).api;
      final profile = await api.fetchUpProfile(widget.mid);
      final videos = await api.fetchUpVideos(
        widget.mid,
        profile.name.isNotEmpty ? profile.name : widget.initialName,
      );
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _videos = videos;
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
    final name = _profile?.name.isNotEmpty == true
        ? _profile!.name
        : widget.initialName;
    final avatar = _profile?.face.isNotEmpty == true
        ? _profile!.face
        : widget.initialAvatar;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          '$name 的空间',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      body: Column(
        children: [
          Container(
            margin: const EdgeInsets.fromLTRB(20, 8, 20, 10),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: p.border),
            ),
            child: Row(
              children: [
                BiliImage(
                  url: avatar,
                  width: 64,
                  height: 64,
                  borderRadius: BorderRadius.circular(999),
                  placeholderIcon: Icons.person_outline_rounded,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: p.textPrimary,
                        ),
                      ),
                      if (_profile?.sign.isNotEmpty == true) ...[
                        const SizedBox(height: 4),
                        Text(
                          _profile!.sign,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: p.textSecondary,
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 14,
                        children: [
                          _StatText(
                            label: '粉丝',
                            value: formatCount(_profile?.follower ?? 0),
                          ),
                          _StatText(
                            label: '关注',
                            value: formatCount(_profile?.following ?? 0),
                          ),
                          _StatText(
                            label: '投稿',
                            value: formatCount(_profile?.archiveCount ?? _videos.length),
                          ),
                        ],
                      ),
                    ],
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
                        icon: Icons.person_off_outlined,
                        title: 'UP 主投稿加载失败',
                        subtitle: _error,
                        actionLabel: '重试',
                        onAction: _load,
                      )
                    : _videos.isEmpty
                        ? const FeedStatusView(
                            icon: Icons.video_library_outlined,
                            title: '暂无公开投稿视频',
                          )
                        : ResponsiveVideoGrid(
                            videos: _videos,
                            hasMore: false,
                            onVideoTap: widget.onOpenVideo,
                            onRefresh: _load,
                          ),
          ),
        ],
      ),
    );
  }
}

class _StatText extends StatelessWidget {
  const _StatText({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: p.textPrimary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: p.textMuted),
        ),
      ],
    );
  }
}
