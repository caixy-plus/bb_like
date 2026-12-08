import 'package:flutter/material.dart';

import '../models/bili_models.dart';
import '../theme/app_theme.dart';
import 'video_card.dart';

/// Shared responsive video grid supporting pull-to-refresh, infinite pagination, and rank badges.
class ResponsiveVideoGrid extends StatefulWidget {
  const ResponsiveVideoGrid({
    super.key,
    required this.videos,
    required this.onVideoTap,
    this.onAuthorTap,
    this.onRefresh,
    this.onLoadMore,
    this.loadingMore = false,
    this.hasMore = true,
    this.showRank = false,
    this.header,
  });

  final List<VideoItem> videos;
  final void Function(VideoItem video) onVideoTap;
  final void Function(VideoItem video)? onAuthorTap;
  final Future<void> Function()? onRefresh;
  final VoidCallback? onLoadMore;
  final bool loadingMore;
  final bool hasMore;
  final bool showRank;
  final Widget? header;

  @override
  State<ResponsiveVideoGrid> createState() => _ResponsiveVideoGridState();
}

class _ResponsiveVideoGridState extends State<ResponsiveVideoGrid> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (widget.onLoadMore == null || !widget.hasMore || widget.loadingMore) {
      return;
    }
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 360) {
      widget.onLoadMore!();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    Widget content = LayoutBuilder(
      builder: (context, constraints) {
        final padding = constraints.maxWidth >= 700 ? 20.0 : 14.0;
        final spacing = constraints.maxWidth >= 700 ? 16.0 : 12.0;
        final innerWidth =
            (constraints.maxWidth - padding * 2).clamp(200.0, 2400.0);
        final cols = computeGridColumns(constraints.maxWidth);
        final extent = computeVideoCardExtent(innerWidth, cols, spacing);

        return CustomScrollView(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            if (widget.header != null)
              SliverToBoxAdapter(child: widget.header!),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(padding, 8, padding, 16),
              sliver: SliverGrid(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: cols,
                  crossAxisSpacing: spacing,
                  mainAxisSpacing: 18,
                  mainAxisExtent: extent,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final video = widget.videos[index];
                    return VideoCard(
                      video: video,
                      rank: widget.showRank ? index + 1 : null,
                      onTap: () => widget.onVideoTap(video),
                      onAuthorTap: widget.onAuthorTap != null && video.authorMid > 0
                          ? () => widget.onAuthorTap!(video)
                          : null,
                    );
                  },
                  childCount: widget.videos.length,
                ),
              ),
            ),
            if (widget.loadingMore)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: p.accent,
                      ),
                    ),
                  ),
                ),
              )
            else if (widget.onLoadMore != null && !widget.hasMore && widget.videos.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 24, top: 8),
                  child: Center(
                    child: Text(
                      '— 已经到底了 —',
                      style: TextStyle(fontSize: 12, color: p.textMuted),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );

    if (widget.onRefresh != null) {
      content = RefreshIndicator(
        color: p.accent,
        onRefresh: widget.onRefresh!,
        child: content,
      );
    }
    return content;
  }
}

/// Clean error/empty state card with optional retry action.
class FeedStatusView extends StatelessWidget {
  const FeedStatusView({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: p.surfaceElevated,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 28, color: p.textSecondary),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: p.textPrimary,
              ),
            ),
            if (subtitle != null && subtitle!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: p.textSecondary),
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: onAction,
                style: FilledButton.styleFrom(
                  backgroundColor: p.accent,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 11,
                  ),
                ),
                icon: const Icon(Icons.refresh_rounded, size: 17),
                label: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
