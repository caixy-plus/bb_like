import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../models/bili_models.dart';

/// Lightweight 60fps Danmaku overlay synced to player playback stream.
class DanmakuOverlay extends StatefulWidget {
  const DanmakuOverlay({
    super.key,
    required this.items,
    required this.positionStream,
    required this.isPlaying,
    this.enabled = true,
    this.opacity = 0.88,
    this.fontSize = 15.0,
  });

  final List<DanmakuItem> items;
  final Stream<Duration> positionStream;
  final bool isPlaying;
  final bool enabled;
  final double opacity;
  final double fontSize;

  @override
  State<DanmakuOverlay> createState() => _DanmakuOverlayState();
}

class _ActiveDanmaku {
  _ActiveDanmaku({
    required this.item,
    required this.lane,
    required this.spawnElapsedSec,
    required this.durationSec,
    required this.estimatedWidth,
  });

  final DanmakuItem item;
  final int lane;
  final double spawnElapsedSec;
  final double durationSec;
  final double estimatedWidth;
}

class _DanmakuOverlayState extends State<DanmakuOverlay>
    with SingleTickerProviderStateMixin {
  static const int _scrollLaneCount = 9;
  static const int _fixedLaneCount = 4;
  static const double _scrollTravelSec = 7.6;
  static const double _fixedHoldSec = 4.0;

  late final Ticker _ticker;
  StreamSubscription<Duration>? _posSub;

  double _clockSec = 0;
  Duration? _lastTickerTimestamp;
  double _lastStreamPosSec = 0;
  int _nextIndex = 0;

  final List<_ActiveDanmaku> _activeScroll = [];
  final List<_ActiveDanmaku> _activeTop = [];
  final List<_ActiveDanmaku> _activeBottom = [];
  final List<double> _scrollLaneReadyAt =
      List.filled(_scrollLaneCount, -100.0);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    if (widget.isPlaying && widget.enabled) {
      _ticker.start();
    }
    _subscribePosition();
  }

  void _subscribePosition() {
    _posSub?.cancel();
    _posSub = widget.positionStream.listen((pos) {
      final sec = pos.inMilliseconds / 1000.0;
      if ((sec - _lastStreamPosSec).abs() > 1.6) {
        _resetForSeek(sec);
      } else {
        _emitUpTo(sec);
      }
      _lastStreamPosSec = sec;
    });
  }

  @override
  void didUpdateWidget(covariant DanmakuOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.positionStream != widget.positionStream) {
      _subscribePosition();
    }
    if (oldWidget.items != widget.items) {
      _resetForSeek(_lastStreamPosSec);
    }
    final shouldTick = widget.isPlaying && widget.enabled;
    if (shouldTick && !_ticker.isActive) {
      _lastTickerTimestamp = null;
      _ticker.start();
    } else if (!shouldTick && _ticker.isActive) {
      _ticker.stop();
      _lastTickerTimestamp = null;
    }
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _ticker.dispose();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    if (_lastTickerTimestamp != null) {
      final dt =
          (elapsed - _lastTickerTimestamp!).inMicroseconds / 1000000.0;
      if (dt > 0 && dt < 0.25) {
        _clockSec += dt;
      }
    }
    _lastTickerTimestamp = elapsed;

    _activeScroll.removeWhere(
      (d) => (_clockSec - d.spawnElapsedSec) >= d.durationSec,
    );
    _activeTop.removeWhere(
      (d) => (_clockSec - d.spawnElapsedSec) >= d.durationSec,
    );
    _activeBottom.removeWhere(
      (d) => (_clockSec - d.spawnElapsedSec) >= d.durationSec,
    );

    if (mounted) setState(() {});
  }

  void _resetForSeek(double sec) {
    _activeScroll.clear();
    _activeTop.clear();
    _activeBottom.clear();
    for (var i = 0; i < _scrollLaneReadyAt.length; i++) {
      _scrollLaneReadyAt[i] = -100.0;
    }
    _nextIndex = _lowerBound(widget.items, sec);
  }

  int _lowerBound(List<DanmakuItem> list, double targetSec) {
    var lo = 0;
    var hi = list.length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (list[mid].timeSec < targetSec) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    return lo;
  }

  void _emitUpTo(double videoSec) {
    if (!widget.enabled || widget.items.isEmpty) return;
    while (_nextIndex < widget.items.length &&
        widget.items[_nextIndex].timeSec <= videoSec) {
      final item = widget.items[_nextIndex];
      _nextIndex++;
      // Skip stale comments when jumping slightly forward
      if (videoSec - item.timeSec > 1.2) continue;
      _spawn(item);
    }
  }

  void _spawn(DanmakuItem item) {
    final estWidth = item.text.length * widget.fontSize * 0.95 + 24;
    if (item.mode == 5) {
      if (_activeTop.length >= _fixedLaneCount) return;
      final used = _activeTop.map((e) => e.lane).toSet();
      final lane = Iterable.generate(_fixedLaneCount)
          .firstWhere((l) => !used.contains(l), orElse: () => -1);
      if (lane >= 0) {
        _activeTop.add(
          _ActiveDanmaku(
            item: item,
            lane: lane,
            spawnElapsedSec: _clockSec,
            durationSec: _fixedHoldSec,
            estimatedWidth: estWidth,
          ),
        );
      }
      return;
    }

    if (item.mode == 4) {
      if (_activeBottom.length >= _fixedLaneCount) return;
      final used = _activeBottom.map((e) => e.lane).toSet();
      final lane = Iterable.generate(_fixedLaneCount)
          .firstWhere((l) => !used.contains(l), orElse: () => -1);
      if (lane >= 0) {
        _activeBottom.add(
          _ActiveDanmaku(
            item: item,
            lane: lane,
            spawnElapsedSec: _clockSec,
            durationSec: _fixedHoldSec,
            estimatedWidth: estWidth,
          ),
        );
      }
      return;
    }

    // Scrolling danmaku (mode 1..3)
    int chosenLane = -1;
    for (var i = 0; i < _scrollLaneCount; i++) {
      if (_clockSec >= _scrollLaneReadyAt[i]) {
        chosenLane = i;
        break;
      }
    }
    if (chosenLane < 0) return;

    // Reserve lane based on estimated text width so consecutive items don't overlap
    _scrollLaneReadyAt[chosenLane] =
        _clockSec + (estWidth / 220.0).clamp(0.7, 2.2);
    _activeScroll.add(
      _ActiveDanmaku(
        item: item,
        lane: chosenLane,
        spawnElapsedSec: _clockSec,
        durationSec: _scrollTravelSec,
        estimatedWidth: estWidth,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return const SizedBox.shrink();

    return IgnorePointer(
      child: Opacity(
        opacity: widget.opacity.clamp(0.1, 1.0),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final height = constraints.maxHeight;
            if (width <= 0 || height <= 0) return const SizedBox.shrink();

            final laneHeight = (widget.fontSize * 1.55).clamp(20.0, 34.0);
            final maxScrollLanes =
                ((height * 0.72) / laneHeight).floor().clamp(1, _scrollLaneCount);

            return ClipRect(
              child: Stack(
                children: [
                  for (final d in _activeScroll)
                    if (d.lane < maxScrollLanes)
                      _buildScrollItem(d, width, laneHeight),
                  for (final d in _activeTop)
                    Positioned(
                      top: 10 + d.lane * laneHeight,
                      left: 0,
                      right: 0,
                      child: Center(child: _buildText(d.item)),
                    ),
                  for (final d in _activeBottom)
                    Positioned(
                      bottom: 48 + d.lane * laneHeight,
                      left: 0,
                      right: 0,
                      child: Center(child: _buildText(d.item)),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildScrollItem(_ActiveDanmaku d, double width, double laneHeight) {
    final progress =
        ((_clockSec - d.spawnElapsedSec) / d.durationSec).clamp(0.0, 1.0);
    final totalDist = width + d.estimatedWidth + 60;
    final x = width - progress * totalDist;
    return Positioned(
      top: 10 + d.lane * laneHeight,
      left: x,
      child: _buildText(d.item),
    );
  }

  Widget _buildText(DanmakuItem item) {
    return Text(
      item.text,
      maxLines: 1,
      softWrap: false,
      style: TextStyle(
        fontSize: widget.fontSize,
        fontWeight: FontWeight.w600,
        color: Color(item.colorValue),
        shadows: const [
          Shadow(
            offset: Offset(1, 1),
            blurRadius: 2.5,
            color: Color(0xCC000000),
          ),
          Shadow(
            offset: Offset(-0.5, -0.5),
            blurRadius: 1.5,
            color: Color(0x99000000),
          ),
        ],
      ),
    );
  }
}
