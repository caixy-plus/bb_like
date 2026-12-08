import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../models/bili_models.dart';
import '../services/app_controller.dart';
import '../services/bili_api.dart';
import '../theme/app_theme.dart';
import '../widgets/bili_image.dart';
import '../widgets/danmaku_overlay.dart';
import '../widgets/qr_login_dialog.dart';

/// Full-featured video player and detail page with Danmaku, multi-P, quality switch, and comments.
class VideoPlayerScreen extends StatefulWidget {
  const VideoPlayerScreen({
    super.key,
    required this.initialVideo,
    required this.onOpenUp,
  });

  final VideoItem initialVideo;
  final void Function(int mid, String name, String face) onOpenUp;

  @override
  State<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<VideoPlayerScreen>
    with SingleTickerProviderStateMixin {
  late final Player _player;
  late final VideoController _videoController;
  final FocusNode _keyboardFocus = FocusNode();

  late VideoItem _video;
  VideoDetail? _detail;
  PlayStreamInfo? _streamInfo;
  List<DanmakuItem> _danmaku = const [];
  List<VideoItem> _related = const [];
  List<ReplyItem> _replies = const [];

  int _activeCid = 0;
  int _selectedQn = 64;
  int _replySort = 2; // 2: hot, 0: latest
  bool _loadingStream = true;
  bool _loadingComments = true;
  String? _streamError;
  bool _descExpanded = false;

  bool _playing = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  Duration _buffer = Duration.zero;
  double _volume = 100.0;
  double _rate = 1.0;
  double? _dragSeekSec;

  bool _showControls = true;
  Timer? _hideControlsTimer;
  late bool _danmakuEnabled;

  final List<StreamSubscription<dynamic>> _subs = [];
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _video = widget.initialVideo;
    _activeCid = _video.cid;

    _player = Player();
    _videoController = VideoController(_player);

    _subs.add(_player.stream.playing.listen((v) {
      if (mounted) setState(() => _playing = v);
    }));
    _subs.add(_player.stream.position.listen((v) {
      if (mounted) setState(() => _position = v);
    }));
    _subs.add(_player.stream.duration.listen((v) {
      if (mounted) setState(() => _duration = v);
    }));
    _subs.add(_player.stream.buffer.listen((v) {
      if (mounted) setState(() => _buffer = v);
    }));
    _subs.add(_player.stream.volume.listen((v) {
      if (mounted) setState(() => _volume = v);
    }));
    _subs.add(_player.stream.rate.listen((v) {
      if (mounted) setState(() => _rate = v);
    }));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      final app = AppScope.of(context);
      _danmakuEnabled = app.danmakuEnabled;
      _selectedQn = app.api.hasAuthCookie ? 80 : 64;
      _loadVideo(_video);
    }
  }

  @override
  void dispose() {
    _hideControlsTimer?.cancel();
    for (final s in _subs) {
      s.cancel();
    }
    _keyboardFocus.dispose();
    _player.dispose();
    super.dispose();
  }

  Future<void> _loadVideo(VideoItem video) async {
    final app = AppScope.of(context);
    final api = app.api;

    setState(() {
      _video = video;
      _activeCid = video.cid;
      _detail = null;
      _streamInfo = null;
      _danmaku = const [];
      _related = const [];
      _replies = const [];
      _loadingStream = true;
      _loadingComments = true;
      _streamError = null;
      _position = Duration.zero;
      _duration = Duration.zero;
    });

    app.recordHistory(video);
    _scheduleHideControls();

    try {
      final detail = await api.fetchVideoDetail(video.bvid);
      if (!mounted || _video.bvid != video.bvid) return;

      final resolvedCid = _activeCid > 0
          ? _activeCid
          : (detail.pages.isNotEmpty ? detail.pages.first.cid : detail.item.cid);

      setState(() {
        _detail = detail;
        _video = detail.item;
        _activeCid = resolvedCid;
      });

      await Future.wait([
        _openPartStream(detail.item.bvid, resolvedCid, qn: _selectedQn),
        _loadDanmaku(resolvedCid),
        _loadRelated(detail.item.bvid),
        _loadReplies(detail.item.aid),
      ]);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingStream = false;
        _loadingComments = false;
        _streamError = '加载视频信息失败：$e';
      });
    }
  }

  Future<void> _openPartStream(
    String bvid,
    int cid, {
    required int qn,
    Duration? resumeAt,
  }) async {
    setState(() {
      _loadingStream = true;
      _streamError = null;
    });

    try {
      final api = AppScope.of(context).api;
      final info = await api.fetchPlayStream(bvid, cid, qn: qn);
      if (!mounted || _video.bvid != bvid) return;

      final option = info.activeOption;
      if (option == null || option.allCandidateUrls.isEmpty) {
        setState(() {
          _loadingStream = false;
          _streamError = '未获取到可用的视频流地址';
        });
        return;
      }

      setState(() {
        _streamInfo = info;
        _selectedQn = info.currentQuality;
        _loadingStream = false;
      });

      await _player.open(
        Media(
          option.allCandidateUrls.first,
          httpHeaders: const {
            'Referer': kBiliReferer,
            'User-Agent': kBiliUserAgent,
          },
        ),
        play: true,
      );

      if (option.audioUrl != null && option.audioUrl!.isNotEmpty) {
        try {
          await _player.setAudioTrack(AudioTrack.uri(option.audioUrl!));
        } catch (_) {
          // If separate DASH audio track fails, silently ignore or user can switch to 720P MP4.
        }
      }

      if (resumeAt != null && resumeAt > Duration.zero) {
        await _player.seek(resumeAt);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingStream = false;
        _streamError = '视频流解析失败：$e';
      });
    }
  }

  Future<void> _loadDanmaku(int cid) async {
    if (cid <= 0) return;
    try {
      final list = await AppScope.of(context).api.fetchDanmaku(cid);
      if (!mounted || _activeCid != cid) return;
      setState(() => _danmaku = list);
    } catch (_) {}
  }

  Future<void> _loadRelated(String bvid) async {
    try {
      final list = await AppScope.of(context).api.fetchRelatedVideos(bvid);
      if (!mounted || _video.bvid != bvid) return;
      setState(() => _related = list);
    } catch (_) {}
  }

  Future<void> _loadReplies(int aid) async {
    if (aid <= 0) {
      setState(() => _loadingComments = false);
      return;
    }
    setState(() => _loadingComments = true);
    try {
      final list = await AppScope.of(context)
          .api
          .fetchReplies(aid, sort: _replySort);
      if (!mounted || _video.aid != aid) return;
      setState(() {
        _replies = list;
        _loadingComments = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingComments = false);
    }
  }

  void _scheduleHideControls() {
    _hideControlsTimer?.cancel();
    _hideControlsTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && _playing) {
        setState(() => _showControls = false);
      }
    });
  }

  void _revealControls() {
    if (!_showControls) {
      setState(() => _showControls = true);
    }
    _scheduleHideControls();
  }

  void _togglePlayPause() {
    _player.playOrPause();
    _revealControls();
  }

  void _seekRelative(int seconds) {
    final target = _position + Duration(seconds: seconds);
    final clamped = target < Duration.zero
        ? Duration.zero
        : (target > _duration && _duration > Duration.zero ? _duration : target);
    _player.seek(clamped);
    _revealControls();
  }

  void _adjustVolume(double delta) {
    final next = (_volume + delta).clamp(0.0, 100.0);
    _player.setVolume(next);
    _revealControls();
  }

  Future<void> _openFullscreen() async {
    final isMobile = !kIsWeb && (Platform.isAndroid || Platform.isIOS);
    if (isMobile) {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    }
    try {
      if (!mounted) return;
      await Navigator.of(context).push(
        PageRouteBuilder<void>(
          opaque: true,
          barrierColor: Colors.black,
          pageBuilder: (ctx, _, _) {
            return _FullscreenPlayerPage(
              title: _video.title,
              buildSurface: () => _buildPlayerSurface(isFullscreen: true),
              onHandleKey: (event) => _handleKeyEvent(event, isFullscreen: true),
            );
          },
        ),
      );
    } finally {
      if (isMobile) {
        await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
        await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
      }
    }
  }

  KeyEventResult _handleKeyEvent(KeyEvent event, {bool isFullscreen = false}) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.space) {
      _togglePlayPause();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft) {
      _seekRelative(-5);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight) {
      _seekRelative(5);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      _adjustVolume(10);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      _adjustVolume(-10);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyD) {
      setState(() => _danmakuEnabled = !_danmakuEnabled);
      _revealControls();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyF) {
      if (isFullscreen) {
        Navigator.of(context).pop();
      } else {
        _openFullscreen();
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape && isFullscreen) {
      Navigator.of(context).pop();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Focus(
      focusNode: _keyboardFocus,
      autofocus: true,
      onKeyEvent: (_, event) => _handleKeyEvent(event),
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 0,
          title: Text(
            _video.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
          actions: [
            IconButton(
              tooltip: '复制 BV 号',
              icon: const Icon(Icons.copy_rounded, size: 19),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: _video.bvid));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('已复制 ${_video.bvid}')),
                );
              },
            ),
          ],
        ),
        body: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth >= 1000) {
              return _buildWideLayout(p);
            }
            return _buildCompactLayout(p);
          },
        ),
      ),
    );
  }

  Widget _buildWideLayout(AppPalette p) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 8, 16, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AspectRatio(
                  aspectRatio: 16 / 9,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: _buildPlayerSurface(isFullscreen: false),
                  ),
                ),
                const SizedBox(height: 16),
                _buildMetadataSection(p),
                const SizedBox(height: 20),
                _buildCommentsSection(p),
              ],
            ),
          ),
        ),
        SizedBox(
          width: 360,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(8, 8, 24, 32),
            child: _buildRelatedSidebar(p),
          ),
        ),
      ],
    );
  }

  Widget _buildCompactLayout(AppPalette p) {
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: _buildPlayerSurface(isFullscreen: false),
          ),
          Container(
            color: p.surface,
            child: TabBar(
              indicatorColor: p.accent,
              labelColor: p.accent,
              unselectedLabelColor: p.textSecondary,
              labelStyle: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
              tabs: [
                const Tab(text: '简介与推荐'),
                Tab(
                  text:
                      '评论 (${formatCount(_detail?.replyCount ?? _replies.length)})',
                ),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildMetadataSection(p),
                      const SizedBox(height: 20),
                      _buildRelatedSidebar(p),
                    ],
                  ),
                ),
                SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: _buildCommentsSection(p),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlayerSurface({required bool isFullscreen}) {
    final app = AppScope.of(context);
    final p = context.palette;
    final totalMs = _duration.inMilliseconds.toDouble().clamp(1.0, double.infinity);
    final currentSec =
        _dragSeekSec ?? (_position.inMilliseconds / 1000.0);
    final totalSec = _duration.inMilliseconds / 1000.0;
    final bufferedFraction =
        (_buffer.inMilliseconds / totalMs).clamp(0.0, 1.0);

    return MouseRegion(
      onHover: (_) => _revealControls(),
      onEnter: (_) => _revealControls(),
      child: GestureDetector(
        onTap: () {
          setState(() => _showControls = !_showControls);
          if (_showControls) _scheduleHideControls();
        },
        onDoubleTap: _togglePlayPause,
        child: Container(
          color: Colors.black,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Video(
                controller: _videoController,
                controls: NoVideoControls,
              ),
              DanmakuOverlay(
                items: _danmaku,
                positionStream: _player.stream.position,
                isPlaying: _playing,
                enabled: _danmakuEnabled,
                opacity: app.danmakuOpacity,
                fontSize: app.danmakuFontSize,
              ),
              if (_loadingStream)
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        ),
                        SizedBox(width: 10),
                        Text(
                          '正在解析视频流...',
                          style: TextStyle(color: Colors.white, fontSize: 12.5),
                        ),
                      ],
                    ),
                  ),
                ),
              if (_streamError != null)
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    margin: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.78),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.error_outline_rounded,
                          color: Colors.white70,
                          size: 28,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _streamError!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 10),
                        FilledButton.icon(
                          onPressed: () => _openPartStream(
                            _video.bvid,
                            _activeCid,
                            qn: _selectedQn,
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: p.accent,
                          ),
                          icon: const Icon(Icons.refresh_rounded, size: 16),
                          label: const Text('重试播放'),
                        ),
                      ],
                    ),
                  ),
                ),
              AnimatedOpacity(
                opacity: _showControls ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 180),
                child: IgnorePointer(
                  ignoring: !_showControls,
                  child: Column(
                    children: [
                      if (isFullscreen)
                        Container(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.black.withValues(alpha: 0.72),
                                Colors.transparent,
                              ],
                            ),
                          ),
                          child: Row(
                            children: [
                              IconButton(
                                icon: const Icon(
                                  Icons.arrow_back_rounded,
                                  color: Colors.white,
                                ),
                                onPressed: () => Navigator.of(context).pop(),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _video.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                            colors: [
                              Colors.black.withValues(alpha: 0.82),
                              Colors.transparent,
                            ],
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Stack(
                              alignment: Alignment.centerLeft,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(2),
                                    child: LinearProgressIndicator(
                                      value: bufferedFraction,
                                      minHeight: 3,
                                      backgroundColor:
                                          Colors.white.withValues(alpha: 0.2),
                                      valueColor: AlwaysStoppedAnimation(
                                        Colors.white.withValues(alpha: 0.45),
                                      ),
                                    ),
                                  ),
                                ),
                                SliderTheme(
                                  data: SliderTheme.of(context).copyWith(
                                    trackHeight: 3,
                                    thumbShape: const RoundSliderThumbShape(
                                      enabledThumbRadius: 6,
                                    ),
                                    overlayShape: const RoundSliderOverlayShape(
                                      overlayRadius: 12,
                                    ),
                                    activeTrackColor: p.accent,
                                    inactiveTrackColor: Colors.transparent,
                                    thumbColor: Colors.white,
                                  ),
                                  child: Slider(
                                    value: currentSec.clamp(
                                      0.0,
                                      totalSec > 0 ? totalSec : 1.0,
                                    ),
                                    min: 0.0,
                                    max: totalSec > 0 ? totalSec : 1.0,
                                    onChangeStart: (v) {
                                      _hideControlsTimer?.cancel();
                                      setState(() => _dragSeekSec = v);
                                    },
                                    onChanged: (v) {
                                      setState(() => _dragSeekSec = v);
                                    },
                                    onChangeEnd: (v) {
                                      setState(() => _dragSeekSec = null);
                                      _player.seek(
                                        Duration(
                                          milliseconds: (v * 1000).round(),
                                        ),
                                      );
                                      _scheduleHideControls();
                                    },
                                  ),
                                ),
                              ],
                            ),
                            LayoutBuilder(
                              builder: (context, barConstraints) {
                                final isCompactBar = barConstraints.maxWidth < 460;
                                final hPad = isCompactBar ? 5.0 : 8.0;
                                return Row(
                                  children: [
                                    IconButton(
                                      onPressed: _togglePlayPause,
                                      visualDensity: isCompactBar
                                          ? VisualDensity.compact
                                          : VisualDensity.standard,
                                      icon: Icon(
                                        _playing
                                            ? Icons.pause_rounded
                                            : Icons.play_arrow_rounded,
                                        color: Colors.white,
                                        size: isCompactBar ? 22 : 24,
                                      ),
                                    ),
                                    Text(
                                      '${formatDuration(currentSec.round())} / ${formatDuration(totalSec.round())}',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: isCompactBar ? 11 : 12,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                    const Spacer(),
                                    // Danmaku toggle
                                    TextButton(
                                      onPressed: () {
                                        setState(() =>
                                            _danmakuEnabled = !_danmakuEnabled);
                                        _revealControls();
                                      },
                                      style: TextButton.styleFrom(
                                        minimumSize: Size(
                                          isCompactBar ? 32 : 38,
                                          28,
                                        ),
                                        padding: EdgeInsets.symmetric(
                                          horizontal: hPad,
                                        ),
                                        backgroundColor: _danmakuEnabled
                                            ? p.accent.withValues(alpha: 0.85)
                                            : Colors.white
                                                .withValues(alpha: 0.16),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                      ),
                                      child: const Text(
                                        '弹',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    SizedBox(width: isCompactBar ? 2 : 6),
                                    // Playback speed menu
                                    PopupMenuButton<double>(
                                      tooltip: '倍速',
                                      initialValue: _rate,
                                      onSelected: (rate) {
                                        _player.setRate(rate);
                                        _revealControls();
                                      },
                                      itemBuilder: (_) => const [
                                        PopupMenuItem(
                                            value: 0.75, child: Text('0.75x')),
                                        PopupMenuItem(
                                            value: 1.0, child: Text('1.0x')),
                                        PopupMenuItem(
                                            value: 1.25, child: Text('1.25x')),
                                        PopupMenuItem(
                                            value: 1.5, child: Text('1.5x')),
                                        PopupMenuItem(
                                            value: 2.0, child: Text('2.0x')),
                                      ],
                                      child: Padding(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: hPad,
                                          vertical: 6,
                                        ),
                                        child: Text(
                                          '${_rate}x',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                    // Quality switcher
                                    if (_streamInfo != null &&
                                        _streamInfo!.qualities.isNotEmpty)
                                      PopupMenuButton<int>(
                                        tooltip: '画质',
                                        initialValue: _selectedQn,
                                        onSelected: (qn) {
                                          _openPartStream(
                                            _video.bvid,
                                            _activeCid,
                                            qn: qn,
                                            resumeAt: _position,
                                          );
                                        },
                                        itemBuilder: (_) =>
                                            _streamInfo!.qualities
                                                .map(
                                                  (q) => PopupMenuItem<int>(
                                                    value: q.qn,
                                                    child: Text(q.description),
                                                  ),
                                                )
                                                .toList(),
                                        child: Padding(
                                          padding: EdgeInsets.symmetric(
                                            horizontal: hPad,
                                            vertical: 6,
                                          ),
                                          child: Text(
                                            _streamInfo!
                                                    .activeOption?.description ??
                                                '画质',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ),
                                    // Volume mute toggle on desktop/tablet
                                    if (!isCompactBar)
                                      IconButton(
                                        onPressed: () {
                                          _player.setVolume(
                                              _volume > 0 ? 0 : 100);
                                          _revealControls();
                                        },
                                        icon: Icon(
                                          _volume == 0
                                              ? Icons.volume_off_rounded
                                              : Icons.volume_up_rounded,
                                          color: Colors.white,
                                          size: 20,
                                        ),
                                      ),
                                    // Fullscreen toggle
                                    IconButton(
                                      visualDensity: isCompactBar
                                          ? VisualDensity.compact
                                          : VisualDensity.standard,
                                      onPressed: () {
                                        if (isFullscreen) {
                                          Navigator.of(context).pop();
                                        } else {
                                          _openFullscreen();
                                        }
                                      },
                                      icon: Icon(
                                        isFullscreen
                                            ? Icons.fullscreen_exit_rounded
                                            : Icons.fullscreen_rounded,
                                        color: Colors.white,
                                        size: isCompactBar ? 20 : 22,
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMetadataSection(AppPalette p) {
    final app = AppScope.of(context);
    final isFav = app.isFavorite(_video.bvid);
    final detail = _detail;
    final pages = detail?.pages ?? const <VideoPagePart>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _video.title,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            height: 1.35,
            color: p.textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 14,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _MetaChip(
              icon: Icons.play_circle_outline_rounded,
              text: '${formatCount(_video.viewCount)} 播放',
            ),
            _MetaChip(
              icon: Icons.subtitles_outlined,
              text: '${formatCount(_video.danmakuCount)} 弹幕',
            ),
            if (_video.pubDate > 0)
              _MetaChip(
                icon: Icons.schedule_rounded,
                text: formatRelativeTime(_video.pubDate),
              ),
            _MetaChip(
              icon: Icons.tag_rounded,
              text: _video.bvid,
            ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.border),
          ),
          child: Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    if (_video.authorMid > 0) {
                      widget.onOpenUp(
                        _video.authorMid,
                        _video.authorName,
                        _video.authorFace,
                      );
                    }
                  },
                  child: Row(
                    children: [
                      BiliImage(
                        url: _video.authorFace,
                        width: 44,
                        height: 44,
                        borderRadius: BorderRadius.circular(999),
                        placeholderIcon: Icons.person_outline_rounded,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _video.authorName.isNotEmpty
                                  ? _video.authorName
                                  : 'B站创作者',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: p.textPrimary,
                              ),
                            ),
                            if ((detail?.ownerFans ?? 0) > 0)
                              Text(
                                '${formatCount(detail!.ownerFans)} 粉丝',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: p.textMuted,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _ActionPill(
                icon: Icons.thumb_up_outlined,
                label: formatCount(_video.likeCount),
                active: false,
                onTap: () {},
              ),
              const SizedBox(width: 8),
              _ActionPill(
                icon: isFav
                    ? Icons.bookmark_rounded
                    : Icons.bookmark_border_rounded,
                label: isFav ? '已收藏' : '收藏',
                active: isFav,
                onTap: () async {
                  final added = await app.toggleFavorite(_video);
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(added ? '已加入本地收藏' : '已取消收藏'),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        if (_video.desc.isNotEmpty) ...[
          const SizedBox(height: 12),
          GestureDetector(
            onTap: () => setState(() => _descExpanded = !_descExpanded),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: p.surfaceElevated,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _video.desc,
                    maxLines: _descExpanded ? null : 3,
                    overflow: _descExpanded
                        ? TextOverflow.visible
                        : TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.55,
                      color: p.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _descExpanded ? '收起简介' : '展开全部简介',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: p.accent,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (pages.length > 1) ...[
          const SizedBox(height: 16),
          Text(
            '选集 (${pages.length})',
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: pages.map((part) {
              final active = part.cid == _activeCid;
              return GestureDetector(
                onTap: () {
                  if (active) return;
                  setState(() => _activeCid = part.cid);
                  _openPartStream(_video.bvid, part.cid, qn: _selectedQn);
                  _loadDanmaku(part.cid);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: active ? p.accentSoft : p.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: active
                          ? p.accent.withValues(alpha: 0.5)
                          : p.border,
                    ),
                  ),
                  child: Text(
                    'P${part.page} ${part.partTitle}',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                      color: active ? p.accent : p.textPrimary,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ],
    );
  }

  Widget _buildRelatedSidebar(AppPalette p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '相关推荐',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: p.textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        if (_related.isEmpty)
          Text(
            '正在加载相关推荐...',
            style: TextStyle(fontSize: 13, color: p.textMuted),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _related.length.clamp(0, 20),
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final item = _related[index];
              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _loadVideo(item),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 144,
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            BiliImage(
                              url: item.pic,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            if (item.durationSec > 0)
                              Positioned(
                                right: 5,
                                bottom: 5,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                    vertical: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.65),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  child: Text(
                                    formatDuration(item.durationSec),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              height: 1.35,
                              color: p.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            item.authorName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: p.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${formatCount(item.viewCount)} 播放',
                            style: TextStyle(
                              fontSize: 11,
                              color: p.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _buildCommentsSection(AppPalette p) {
    final app = AppScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              '评论',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: p.textPrimary,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              formatCount(_detail?.replyCount ?? _replies.length),
              style: TextStyle(fontSize: 13, color: p.textMuted),
            ),
            const Spacer(),
            TextButton(
              onPressed: () {
                if (_replySort == 2) return;
                setState(() => _replySort = 2);
                _loadReplies(_video.aid);
              },
              child: Text(
                '最热',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: _replySort == 2 ? FontWeight.w700 : FontWeight.w500,
                  color: _replySort == 2 ? p.accent : p.textSecondary,
                ),
              ),
            ),
            TextButton(
              onPressed: () {
                if (_replySort == 0) return;
                setState(() => _replySort = 0);
                _loadReplies(_video.aid);
              },
              child: Text(
                '最新',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: _replySort == 0 ? FontWeight.w700 : FontWeight.w500,
                  color: _replySort == 0 ? p.accent : p.textSecondary,
                ),
              ),
            ),
          ],
        ),
        if (!app.api.hasAuthCookie)
          Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: p.surfaceElevated,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline_rounded, size: 17, color: p.textSecondary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '游客模式仅展示精选评论，扫码登录后可查看完整评论区',
                    style: TextStyle(fontSize: 12, color: p.textSecondary),
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    final ok = await showQrLoginDialog(context);
                    if (ok && mounted) {
                      _loadReplies(_video.aid);
                    }
                  },
                  child: Text(
                    '去登录',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: p.accent,
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (_loadingComments)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          )
        else if (_replies.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: Text(
                '暂无评论',
                style: TextStyle(fontSize: 13, color: p.textMuted),
              ),
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _replies.length,
            separatorBuilder: (_, _) => Divider(color: p.border, height: 24),
            itemBuilder: (context, index) {
              final r = _replies[index];
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  BiliImage(
                    url: r.userAvatar,
                    width: 34,
                    height: 34,
                    borderRadius: BorderRadius.circular(999),
                    placeholderIcon: Icons.person_outline_rounded,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              r.userName,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: p.textSecondary,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: p.surfaceElevated,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                'Lv${r.userLevel}',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: p.textMuted,
                                ),
                              ),
                            ),
                            const Spacer(),
                            if (r.ctime > 0)
                              Text(
                                formatRelativeTime(r.ctime),
                                style: TextStyle(
                                  fontSize: 11,
                                  color: p.textMuted,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          r.message,
                          style: TextStyle(
                            fontSize: 13.5,
                            height: 1.5,
                            color: p.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Icon(
                              Icons.thumb_up_alt_outlined,
                              size: 13.5,
                              color: p.textMuted,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              formatCount(r.likeCount),
                              style: TextStyle(
                                fontSize: 11.5,
                                color: p.textMuted,
                              ),
                            ),
                          ],
                        ),
                        if (r.subReplies.isNotEmpty)
                          Container(
                            margin: const EdgeInsets.only(top: 10),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: p.surfaceElevated,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: r.subReplies.take(3).map((sub) {
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: Text.rich(
                                    TextSpan(
                                      children: [
                                        TextSpan(
                                          text: '${sub.userName}: ',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                            color: p.textSecondary,
                                          ),
                                        ),
                                        TextSpan(
                                          text: sub.message,
                                          style: TextStyle(
                                            color: p.textPrimary,
                                          ),
                                        ),
                                      ],
                                    ),
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      height: 1.4,
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
      ],
    );
  }
}

class _FullscreenPlayerPage extends StatelessWidget {
  const _FullscreenPlayerPage({
    required this.title,
    required this.buildSurface,
    required this.onHandleKey,
  });

  final String title;
  final Widget Function() buildSurface;
  final KeyEventResult Function(KeyEvent event) onHandleKey;

  @override
  Widget build(BuildContext context) {
    return Focus(
      autofocus: true,
      onKeyEvent: (_, event) => onHandleKey(event),
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: buildSurface(),
        ),
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: p.textMuted),
        const SizedBox(width: 4),
        Text(
          text,
          style: TextStyle(
            fontSize: 12,
            color: p.textSecondary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _ActionPill extends StatelessWidget {
  const _ActionPill({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: active ? p.accentSoft : p.surfaceElevated,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active ? p.accent.withValues(alpha: 0.45) : p.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: active ? p.accent : p.textSecondary,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: active ? p.accent : p.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
