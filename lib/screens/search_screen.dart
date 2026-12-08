import 'dart:async';

import 'package:flutter/material.dart';

import '../models/bili_models.dart';
import '../services/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/responsive_video_grid.dart';
import '../widgets/video_card.dart';

/// Search screen with hot search trends, history chips, autocomplete, and sorted video results.
class SearchScreen extends StatefulWidget {
  const SearchScreen({
    super.key,
    this.initialQuery = '',
    required this.onOpenVideo,
    required this.onOpenUp,
  });

  final String initialQuery;
  final void Function(VideoItem video) onOpenVideo;
  final void Function(VideoItem video) onOpenUp;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  List<HotSearchItem> _hotItems = const [];
  List<String> _suggestions = const [];
  List<VideoItem> _results = const [];

  String _activeQuery = '';
  String _order = 'totalrank';
  int _page = 1;
  bool _loading = false;
  bool _loadingMore = false;
  bool _hasMore = true;
  String? _error;
  bool _showSuggestions = false;
  Timer? _debounce;
  bool _initialized = false;

  static const List<({String label, String value})> _sortOptions = [
    (label: '综合排序', value: 'totalrank'),
    (label: '最多播放', value: 'click'),
    (label: '最新发布', value: 'pubdate'),
    (label: '最多弹幕', value: 'dm'),
  ];

  @override
  void initState() {
    super.initState();
    _controller.text = widget.initialQuery;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      _loadHotSearch();
      if (widget.initialQuery.trim().isNotEmpty) {
        _submitSearch(widget.initialQuery);
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _focusNode.requestFocus();
        });
      }
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _loadHotSearch() async {
    try {
      final items = await AppScope.of(context).api.fetchHotSearch();
      if (!mounted) return;
      setState(() => _hotItems = items);
    } catch (_) {}
  }

  void _onTextChanged(String text) {
    _debounce?.cancel();
    if (text.trim().isEmpty) {
      setState(() {
        _suggestions = const [];
        _showSuggestions = false;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 250), () async {
      if (!mounted) return;
      final list =
          await AppScope.of(context).api.fetchSearchSuggestions(text);
      if (!mounted) return;
      setState(() {
        _suggestions = list;
        _showSuggestions = list.isNotEmpty && _focusNode.hasFocus;
      });
    });
  }

  Future<void> _submitSearch(String raw) async {
    final keyword = raw.trim();
    if (keyword.isEmpty) return;

    _controller.text = keyword;
    _focusNode.unfocus();

    final app = AppScope.of(context);
    app.addSearchKeyword(keyword);

    setState(() {
      _activeQuery = keyword;
      _showSuggestions = false;
      _loading = true;
      _error = null;
      _page = 1;
      _hasMore = true;
    });

    try {
      final items =
          await app.api.searchVideos(keyword, page: 1, order: _order);
      if (!mounted) return;
      setState(() {
        _results = items;
        _loading = false;
        _page = 2;
        _hasMore = items.length >= 15;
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
    if (_loadingMore || !_hasMore || _activeQuery.isEmpty) return;
    setState(() => _loadingMore = true);
    try {
      final items = await AppScope.of(context)
          .api
          .searchVideos(_activeQuery, page: _page, order: _order);
      if (!mounted) return;
      final existing = _results.map((e) => e.bvid).toSet();
      final fresh = items.where((e) => !existing.contains(e.bvid)).toList();
      setState(() {
        _results = [..._results, ...fresh];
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

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Container(
          height: 40,
          margin: const EdgeInsets.only(right: 16),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: p.surfaceElevated,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: p.border),
          ),
          child: Row(
            children: [
              Icon(Icons.search_rounded, size: 18, color: p.textSecondary),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _controller,
                  focusNode: _focusNode,
                  onChanged: _onTextChanged,
                  onSubmitted: _submitSearch,
                  textInputAction: TextInputAction.search,
                  style: TextStyle(fontSize: 14, color: p.textPrimary),
                  decoration: InputDecoration(
                    hintText: '搜索视频、UP 主或 BV 号...',
                    hintStyle: TextStyle(fontSize: 13.5, color: p.textMuted),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
              if (_controller.text.isNotEmpty)
                GestureDetector(
                  onTap: () {
                    _controller.clear();
                    setState(() {
                      _activeQuery = '';
                      _results = const [];
                      _suggestions = const [];
                      _showSuggestions = false;
                    });
                    _focusNode.requestFocus();
                  },
                  child: Icon(Icons.close_rounded, size: 17, color: p.textMuted),
                ),
            ],
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: FilledButton(
              onPressed: () => _submitSearch(_controller.text),
              style: FilledButton.styleFrom(
                backgroundColor: p.accent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 16),
              ),
              child: const Text('搜索', style: TextStyle(fontSize: 13)),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          _activeQuery.isEmpty ? _buildDiscoverBody(p) : _buildResultsBody(p),
          if (_showSuggestions && _suggestions.isNotEmpty)
            Positioned(
              left: 16,
              right: 16,
              top: 8,
              child: Material(
                elevation: 8,
                borderRadius: BorderRadius.circular(16),
                color: p.surface,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 320),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: _suggestions.length,
                    separatorBuilder: (_, _) => Divider(color: p.border),
                    itemBuilder: (context, index) {
                      final term = _suggestions[index];
                      return ListTile(
                        dense: true,
                        leading: Icon(
                          Icons.search_rounded,
                          size: 17,
                          color: p.textMuted,
                        ),
                        title: Text(
                          term,
                          style: TextStyle(fontSize: 13.5, color: p.textPrimary),
                        ),
                        onTap: () => _submitSearch(term),
                      );
                    },
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDiscoverBody(AppPalette p) {
    final app = AppScope.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      children: [
        if (app.searchHistory.isNotEmpty) ...[
          Row(
            children: [
              Text(
                '搜索历史',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: p.textPrimary,
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: app.clearSearchHistory,
                child: Text(
                  '清空',
                  style: TextStyle(fontSize: 12.5, color: p.textMuted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: app.searchHistory.map((term) {
              return InputChip(
                label: Text(
                  term,
                  style: TextStyle(fontSize: 12.5, color: p.textPrimary),
                ),
                backgroundColor: p.surface,
                side: BorderSide(color: p.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
                onPressed: () => _submitSearch(term),
                onDeleted: () => app.removeSearchKeyword(term),
                deleteIconColor: p.textMuted,
              );
            }).toList(),
          ),
          const SizedBox(height: 24),
        ],
        Row(
          children: [
            Icon(Icons.local_fire_department_rounded, size: 18, color: p.accent),
            const SizedBox(width: 6),
            Text(
              'B站热搜',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: p.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_hotItems.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              '正在获取热搜榜单...',
              style: TextStyle(fontSize: 13, color: p.textMuted),
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth >= 720 ? 2 : 1;
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: cols,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 6,
                  mainAxisExtent: 42,
                ),
                itemCount: _hotItems.length,
                itemBuilder: (context, index) {
                  final item = _hotItems[index];
                  final rank = index + 1;
                  return InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => _submitSearch(item.keyword),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 24,
                            child: Text(
                              '$rank',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: rank <= 3 ? p.accent : p.textMuted,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              item.showName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                color: p.textPrimary,
                              ),
                            ),
                          ),
                          if (item.isHot)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: p.accentSoft,
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                '热',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: p.accent,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
      ],
    );
  }

  Widget _buildResultsBody(AppPalette p) {
    return Column(
      children: [
        SizedBox(
          height: 48,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
            itemCount: _sortOptions.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final opt = _sortOptions[index];
              final selected = _order == opt.value;
              return GestureDetector(
                onTap: () {
                  if (_order == opt.value) return;
                  setState(() => _order = opt.value);
                  _submitSearch(_activeQuery);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected ? p.accentSoft : p.surfaceElevated,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: selected
                          ? p.accent.withValues(alpha: 0.45)
                          : p.border,
                    ),
                  ),
                  child: Text(
                    opt.label,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected ? p.accent : p.textPrimary,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        Expanded(
          child: _loading
              ? const VideoGridSkeleton()
              : _error != null
                  ? FeedStatusView(
                      icon: Icons.search_off_rounded,
                      title: '搜索失败',
                      subtitle: _error,
                      actionLabel: '重试',
                      onAction: () => _submitSearch(_activeQuery),
                    )
                  : _results.isEmpty
                      ? const FeedStatusView(
                          icon: Icons.search_rounded,
                          title: '没有找到相关视频',
                          subtitle: '换个关键词试试看吧',
                        )
                      : ResponsiveVideoGrid(
                          videos: _results,
                          onVideoTap: widget.onOpenVideo,
                          onAuthorTap: widget.onOpenUp,
                          onLoadMore: _loadMore,
                          loadingMore: _loadingMore,
                          hasMore: _hasMore,
                        ),
        ),
      ],
    );
  }
}
