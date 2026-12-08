import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';

import '../models/bili_models.dart';
import 'wbi_signer.dart';

const String kBiliUserAgent =
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
    '(KHTML, like Gecko) Chrome/130.0.0.0 Safari/537.36';
const String kBiliReferer = 'https://www.bilibili.com/';

/// Exception thrown when a Bilibili API call returns a non-zero code or fails.
class BiliApiException implements Exception {
  BiliApiException(this.message, {this.code});

  final String message;
  final int? code;

  @override
  String toString() =>
      code != null ? 'BiliApiException($code): $message' : 'BiliApiException: $message';
}

/// Parses Bilibili comment XML into chronologically sorted [DanmakuItem] entries.
List<DanmakuItem> parseDanmakuXml(String xml) {
  if (xml.isEmpty) return const [];
  final regex = RegExp(r'<d\s+p="([^"]+)">([^<]*)</d>');
  final items = <DanmakuItem>[];

  for (final match in regex.allMatches(xml)) {
    final attrStr = match.group(1) ?? '';
    final rawText = match.group(2) ?? '';
    final text = unescapeHtml(rawText).trim();
    if (text.isEmpty) continue;

    final attrs = attrStr.split(',');
    if (attrs.length < 4) continue;

    final timeSec = double.tryParse(attrs[0]) ?? 0.0;
    final mode = int.tryParse(attrs[1]) ?? 1;
    final fontSize = int.tryParse(attrs[2]) ?? 25;
    final colorRgb = int.tryParse(attrs[3]) ?? 0xFFFFFF;
    final colorValue = 0xFF000000 | (colorRgb & 0x00FFFFFF);

    items.add(
      DanmakuItem(
        timeSec: timeSec,
        mode: mode,
        fontSize: fontSize,
        colorValue: colorValue,
        text: text,
      ),
    );
  }

  items.sort((a, b) => a.timeSec.compareTo(b.timeSec));
  return items;
}

/// Client for Bilibili public & WBI-signed APIs.
class BiliApi {
  BiliApi({Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 12),
                receiveTimeout: const Duration(seconds: 15),
                headers: const {
                  'User-Agent': kBiliUserAgent,
                  'Referer': kBiliReferer,
                  'Origin': 'https://www.bilibili.com',
                  'Accept': 'application/json, text/plain, */*',
                },
              ),
            );

  final Dio _dio;

  String _buvid3 = '';
  String _buvid4 = '';
  final Map<String, String> _authCookies = {};
  String _mixinKey = '';
  DateTime? _wbiFetchedAt;
  Future<void>? _initFuture;

  bool get hasAuthCookie =>
      (_authCookies['SESSDATA'] ?? '').isNotEmpty;

  String get rawAuthCookieHeader => _authCookies.entries
      .map((e) => '${e.key}=${e.value}')
      .join('; ');

  String get _fullCookieHeader {
    final map = <String, String>{};
    if (_buvid3.isNotEmpty) map['buvid3'] = _buvid3;
    if (_buvid4.isNotEmpty) map['buvid4'] = _buvid4;
    map.addAll(_authCookies);
    return map.entries.map((e) => '${e.key}=${e.value}').join('; ');
  }

  /// Stores raw `Cookie` header pairs (e.g. `SESSDATA=...; bili_jct=...`).
  void setAuthCookies(String rawHeader) {
    _authCookies.clear();
    if (rawHeader.trim().isEmpty) return;
    for (final part in rawHeader.split(';')) {
      final idx = part.indexOf('=');
      if (idx <= 0) continue;
      final k = part.substring(0, idx).trim();
      final v = part.substring(idx + 1).trim();
      if (k.isNotEmpty && v.isNotEmpty) {
        _authCookies[k] = v;
      }
    }
    _mixinKey = '';
    _wbiFetchedAt = null;
  }

  /// Clears stored authentication cookies while keeping guest `buvid` tokens.
  void clearAuthCookies() {
    _authCookies.clear();
    _mixinKey = '';
    _wbiFetchedAt = null;
  }

  /// Initializes guest fingerprint (`buvid3`/`buvid4`) and WBI signing key.
  Future<void> ensureInitialized() {
    return _initFuture ??= _doInit().catchError((Object e) {
      _initFuture = null;
      throw e;
    });
  }

  Future<void> _doInit() async {
    if (_buvid3.isEmpty) {
      try {
        final resp = await _dio.get<Map<String, dynamic>>(
          'https://api.bilibili.com/x/frontend/finger/spi',
        );
        final data = resp.data?['data'] as Map<String, dynamic>?;
        if (data != null) {
          _buvid3 = (data['b_3'] ?? '').toString();
          _buvid4 = (data['b_4'] ?? '').toString();
        }
      } catch (_) {
        // Proceed gracefully; WBI nav will still be attempted.
      }
    }
    await _ensureWbiKey();
  }

  Future<String> _ensureWbiKey() async {
    final now = DateTime.now();
    if (_mixinKey.isNotEmpty &&
        _wbiFetchedAt != null &&
        now.difference(_wbiFetchedAt!) < const Duration(hours: 1)) {
      return _mixinKey;
    }

    final nav = await _getJson('https://api.bilibili.com/x/web-interface/nav');
    final data = nav['data'] as Map<String, dynamic>?;
    final wbiImg = data?['wbi_img'] as Map<String, dynamic>?;
    if (wbiImg != null) {
      final imgKey = WbiSigner.extractKey((wbiImg['img_url'] ?? '').toString());
      final subKey = WbiSigner.extractKey((wbiImg['sub_url'] ?? '').toString());
      final key = WbiSigner.getMixinKey(imgKey, subKey);
      if (key.isNotEmpty) {
        _mixinKey = key;
        _wbiFetchedAt = now;
      }
    }
    if (_mixinKey.isEmpty) {
      throw BiliApiException('无法获取 B站 WBI 签名密钥');
    }
    return _mixinKey;
  }

  Future<Map<String, dynamic>> _getJson(String url) async {
    final cookie = _fullCookieHeader;
    final resp = await _dio.get<dynamic>(
      url,
      options: Options(
        headers: {
          if (cookie.isNotEmpty) 'Cookie': cookie,
        },
      ),
    );
    final body = resp.data;
    if (body is Map<String, dynamic>) {
      return body;
    }
    if (body is String && body.isNotEmpty) {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
    }
    throw BiliApiException('服务器返回了无效的数据格式');
  }

  Future<Map<String, dynamic>> _getWbiJson(
    String baseUrl,
    Map<String, dynamic> params,
  ) async {
    await ensureInitialized();
    final key = await _ensureWbiKey();
    final query = WbiSigner.signQueryString(params, key);
    return _getJson('$baseUrl?$query');
  }

  void _checkCode(Map<String, dynamic> json, [String fallbackMsg = '请求失败']) {
    final code = json['code'];
    if (code != 0) {
      final msg = (json['message'] ?? fallbackMsg).toString();
      throw BiliApiException(msg, code: code is int ? code : null);
    }
  }

  /// Fetches personalized or homepage recommended videos.
  Future<List<VideoItem>> fetchRecommended({
    int freshIdx = 1,
    int ps = 20,
  }) async {
    final json = await _getWbiJson(
      'https://api.bilibili.com/x/web-interface/wbi/index/top/feed/rcmd',
      {
        'ps': ps,
        'fresh_idx': freshIdx,
        'fresh_idx_1h': freshIdx,
        'feed_version': 'V8',
        'fresh_type': 4,
        'y_num': 5,
      },
    );
    if (json['code'] == 0) {
      final items = (json['data']?['item'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .where((e) => (e['bvid'] ?? '').toString().isNotEmpty)
          .map(VideoItem.fromRcmdJson)
          .toList();
      if (items.isNotEmpty) return items;
    }
    return fetchPopular(page: freshIdx, pageSize: ps);
  }

  /// Fetches Bilibili's综合热门 (Popular) feed.
  Future<List<VideoItem>> fetchPopular({
    int page = 1,
    int pageSize = 20,
  }) async {
    await ensureInitialized();
    final json = await _getJson(
      'https://api.bilibili.com/x/web-interface/popular?ps=$pageSize&pn=$page',
    );
    _checkCode(json, '获取热门视频失败');
    final list = json['data']?['list'] as List<dynamic>? ?? const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(VideoItem.fromPopularJson)
        .toList();
  }

  /// Fetches 入站必刷 (Precious / Must-Watch Classics).
  Future<List<VideoItem>> fetchPrecious({
    int page = 1,
    int pageSize = 20,
  }) async {
    await ensureInitialized();
    final json = await _getJson(
      'https://api.bilibili.com/x/web-interface/popular/precious?page_size=$pageSize&page=$page',
    );
    _checkCode(json, '获取入站必刷失败');
    final list = json['data']?['list'] as List<dynamic>? ?? const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(VideoItem.fromPopularJson)
        .toList();
  }

  /// Fetches partition ranking (`rid = 0` for 全站).
  Future<List<VideoItem>> fetchRanking(int rid) async {
    final json = await _getWbiJson(
      'https://api.bilibili.com/x/web-interface/ranking/v2',
      {'rid': rid, 'type': 'all'},
    );
    _checkCode(json, '获取排行榜失败');
    final list = json['data']?['list'] as List<dynamic>? ?? const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(VideoItem.fromPopularJson)
        .toList();
  }

  /// Fetches trending hot search keywords.
  Future<List<HotSearchItem>> fetchHotSearch() async {
    final json = await _getWbiJson(
      'https://api.bilibili.com/x/web-interface/wbi/search/square',
      {'limit': 12},
    );
    if (json['code'] != 0) return const [];
    final list =
        json['data']?['trending']?['list'] as List<dynamic>? ?? const [];
    return list.whereType<Map<String, dynamic>>().map((item) {
      return HotSearchItem(
        keyword: (item['keyword'] ?? '').toString(),
        showName: (item['show_name'] ?? item['keyword'] ?? '').toString(),
        iconUrl: normalizeBiliUrl(item['icon']?.toString()),
        isHot: item['hot_id'] != null && item['hot_id'] != 0,
      );
    }).where((e) => e.keyword.isNotEmpty).toList();
  }

  /// Fetches instant autocomplete suggestions for search input.
  Future<List<String>> fetchSearchSuggestions(String term) async {
    final trimmed = term.trim();
    if (trimmed.isEmpty) return const [];
    try {
      final resp = await _dio.get<dynamic>(
        'https://s.search.bilibili.com/main/suggest',
        queryParameters: {'term': trimmed, 'main_ver': 'v1'},
      );
      final data = resp.data is Map<String, dynamic>
          ? resp.data as Map<String, dynamic>
          : jsonDecode(resp.data.toString()) as Map<String, dynamic>;
      final tags = data['result']?['tag'] as List<dynamic>? ?? const [];
      return tags
          .whereType<Map<String, dynamic>>()
          .map((e) => cleanBiliText(e['value']?.toString()))
          .where((e) => e.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  /// Searches Bilibili videos by keyword and sort order (`totalrank`, `click`, `pubdate`, `dm`).
  Future<List<VideoItem>> searchVideos(
    String keyword, {
    int page = 1,
    String order = 'totalrank',
  }) async {
    final json = await _getWbiJson(
      'https://api.bilibili.com/x/web-interface/wbi/search/type',
      {
        'search_type': 'video',
        'keyword': keyword.trim(),
        'page': page,
        'page_size': 20,
        'order': order,
      },
    );
    _checkCode(json, '搜索失败');
    final list = json['data']?['result'] as List<dynamic>? ?? const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(VideoItem.fromSearchJson)
        .toList();
  }

  /// Fetches full video metadata, multi-P episode list, and owner follower count.
  Future<VideoDetail> fetchVideoDetail(String bvid) async {
    await ensureInitialized();
    final json = await _getJson(
      'https://api.bilibili.com/x/web-interface/view?bvid=$bvid',
    );
    _checkCode(json, '获取视频详情失败');
    final data = json['data'] as Map<String, dynamic>;
    var detail = VideoDetail.fromViewJson(data);

    if (detail.item.authorMid > 0) {
      try {
        final profile = await fetchUpProfile(detail.item.authorMid);
        detail = VideoDetail(
          item: detail.item,
          pages: detail.pages,
          replyCount: detail.replyCount,
          favoriteCount: detail.favoriteCount,
          coinCount: detail.coinCount,
          shareCount: detail.shareCount,
          ownerFans: profile.follower,
        );
      } catch (_) {
        // Non-critical if UP card fails.
      }
    }
    return detail;
  }

  /// Fetches related video recommendations for a given `bvid`.
  Future<List<VideoItem>> fetchRelatedVideos(String bvid) async {
    await ensureInitialized();
    final json = await _getJson(
      'https://api.bilibili.com/x/web-interface/archive/related?bvid=$bvid',
    );
    if (json['code'] != 0) return const [];
    final list = json['data'] as List<dynamic>? ?? const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(VideoItem.fromPopularJson)
        .toList();
  }

  /// Resolves playable video stream URLs for [bvid] and [cid].
  ///
  /// Uses progressive MP4 (`fnval=1&platform=html5&high_quality=1`) as the reliable
  /// universal baseline (720P for guests, higher when logged in). When authenticated
  /// and requesting >= 1080P (`qn >= 80`), attempts DASH (`fnval=16`) first with
  /// clean fallback to progressive MP4.
  Future<PlayStreamInfo> fetchPlayStream(
    String bvid,
    int cid, {
    int qn = 64,
  }) async {
    if (hasAuthCookie && qn >= 80) {
      try {
        final dashInfo = await _fetchDashStream(bvid, cid, qn: qn);
        if (dashInfo.primaryUrl.isNotEmpty) {
          return dashInfo;
        }
      } catch (_) {
        // Fallback to progressive MP4 below.
      }
    }

    final json = await _getWbiJson(
      'https://api.bilibili.com/x/player/wbi/playurl',
      {
        'bvid': bvid,
        'cid': cid,
        'qn': qn,
        'fnval': 1,
        'fnver': 0,
        'fourk': 1,
        'platform': 'html5',
        'high_quality': 1,
      },
    );
    _checkCode(json, '获取视频播放地址失败');

    final data = json['data'] as Map<String, dynamic>;
    final actualQn = (data['quality'] as int?) ?? qn;
    final durl = data['durl'] as List<dynamic>? ?? const [];
    final first = durl.isNotEmpty ? durl.first as Map<String, dynamic> : null;
    final mainUrl = (first?['url'] ?? '').toString();
    final backups = (first?['backup_url'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toList();

    final acceptQns =
        (data['accept_quality'] as List<dynamic>? ?? const [64, 32])
            .whereType<int>()
            .toList();
    final acceptDescs =
        (data['accept_description'] as List<dynamic>? ?? const ['高清 720P', '清晰 480P'])
            .map((e) => e.toString())
            .toList();

    final options = <VideoQualityOption>[];
    for (var i = 0; i < acceptQns.length; i++) {
      final q = acceptQns[i];
      final desc = i < acceptDescs.length ? acceptDescs[i] : '${q}P';
      if (q == actualQn) {
        options.add(
          VideoQualityOption(
            qn: q,
            description: desc,
            url: mainUrl,
            backupUrls: backups,
          ),
        );
      } else {
        options.add(
          VideoQualityOption(
            qn: q,
            description: desc,
            url: '',
          ),
        );
      }
    }

    if (options.isEmpty && mainUrl.isNotEmpty) {
      options.add(
        VideoQualityOption(
          qn: actualQn,
          description: '${actualQn}P',
          url: mainUrl,
          backupUrls: backups,
        ),
      );
    }

    return PlayStreamInfo(currentQuality: actualQn, qualities: options);
  }

  Future<PlayStreamInfo> _fetchDashStream(
    String bvid,
    int cid, {
    required int qn,
  }) async {
    final json = await _getWbiJson(
      'https://api.bilibili.com/x/player/wbi/playurl',
      {
        'bvid': bvid,
        'cid': cid,
        'qn': qn,
        'fnval': 16,
        'fnver': 0,
        'fourk': 1,
      },
    );
    _checkCode(json, '获取 DASH 流失败');
    final data = json['data'] as Map<String, dynamic>;
    final dash = data['dash'] as Map<String, dynamic>? ?? const {};
    final videos = (dash['video'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final audios = (dash['audio'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    if (videos.isEmpty) {
      throw BiliApiException('DASH 视频流为空');
    }

    audios.sort(
      (a, b) => ((b['bandwidth'] as num?) ?? 0)
          .compareTo((a['bandwidth'] as num?) ?? 0),
    );
    final bestAudio = audios.isNotEmpty
        ? (audios.first['baseUrl'] ?? audios.first['base_url'] ?? '').toString()
        : null;

    final acceptQns =
        (data['accept_quality'] as List<dynamic>? ?? const [])
            .whereType<int>()
            .toList();
    final acceptDescs =
        (data['accept_description'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList();

    final descByQn = <int, String>{};
    for (var i = 0; i < acceptQns.length; i++) {
      if (i < acceptDescs.length) {
        descByQn[acceptQns[i]] = acceptDescs[i];
      }
    }

    // Group best stream per quality id (preferring AVC codecid=7 for max compatibility)
    final bestById = <int, Map<String, dynamic>>{};
    for (final v in videos) {
      final id = (v['id'] as int?) ?? 0;
      if (id == 0) continue;
      final existing = bestById[id];
      if (existing == null) {
        bestById[id] = v;
      } else {
        final vCodec = (v['codecid'] as int?) ?? 0;
        final eCodec = (existing['codecid'] as int?) ?? 0;
        if (vCodec == 7 && eCodec != 7) {
          bestById[id] = v;
        }
      }
    }

    final sortedIds = bestById.keys.toList()..sort((a, b) => b.compareTo(a));
    final actualQn = sortedIds.contains(qn)
        ? qn
        : sortedIds.firstWhere(
            (id) => id <= qn,
            orElse: () => sortedIds.first,
          );

    final options = sortedIds.map((id) {
      final stream = bestById[id]!;
      final url = (stream['baseUrl'] ?? stream['base_url'] ?? '').toString();
      final backups = (stream['backupUrl'] ?? stream['backup_url'] ?? const [])
          as List<dynamic>;
      return VideoQualityOption(
        qn: id,
        description: descByQn[id] ?? '${id}P',
        url: url,
        backupUrls: backups.map((e) => e.toString()).toList(),
        audioUrl: bestAudio,
      );
    }).toList();

    return PlayStreamInfo(currentQuality: actualQn, qualities: options);
  }

  /// Fetches and parses Danmaku bullet comments for [cid].
  Future<List<DanmakuItem>> fetchDanmaku(int cid) async {
    if (cid <= 0) return const [];
    final resp = await _dio.get<List<int>>(
      'https://comment.bilibili.com/$cid.xml',
      options: Options(responseType: ResponseType.bytes),
    );
    final bytes = resp.data ?? const <int>[];
    if (bytes.isEmpty) return const [];

    String xml;
    try {
      final decompressed = ZLibDecoder(raw: true).convert(bytes);
      xml = utf8.decode(decompressed, allowMalformed: true);
    } catch (_) {
      xml = utf8.decode(bytes, allowMalformed: true);
    }
    return parseDanmakuXml(xml);
  }

  /// Fetches video comments (`sort`: `2` hot, `0` latest).
  Future<List<ReplyItem>> fetchReplies(
    int aid, {
    int page = 1,
    int sort = 2,
  }) async {
    if (aid <= 0) return const [];
    try {
      final mode = sort == 2 ? 3 : 2;
      final json = await _getWbiJson(
        'https://api.bilibili.com/x/v2/reply/wbi/main',
        {
          'type': 1,
          'oid': aid,
          'mode': mode,
          'next': page == 1 ? 0 : page,
          'ps': 20,
        },
      );
      if (json['code'] == 0) {
        final raw = json['data']?['replies'] as List<dynamic>? ?? const [];
        if (raw.isNotEmpty) {
          return raw
              .whereType<Map<String, dynamic>>()
              .map(ReplyItem.fromJson)
              .toList();
        }
      }
    } catch (_) {
      // Fallback to v2 reply endpoint below.
    }

    final json = await _getJson(
      'https://api.bilibili.com/x/v2/reply?type=1&oid=$aid&sort=$sort&ps=20&pn=$page',
    );
    if (json['code'] != 0) return const [];
    final raw = json['data']?['replies'] as List<dynamic>? ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(ReplyItem.fromJson)
        .toList();
  }

  /// Fetches public UP主 card profile.
  Future<UpProfile> fetchUpProfile(int mid) async {
    await ensureInitialized();
    final json = await _getJson(
      'https://api.bilibili.com/x/web-interface/card?mid=$mid',
    );
    _checkCode(json, '获取 UP 主信息失败');
    return UpProfile.fromCardData(json['data'] as Map<String, dynamic>);
  }

  /// Fetches videos uploaded by [mid], falling back to keyword search if guest space API is rate-limited.
  Future<List<VideoItem>> fetchUpVideos(
    int mid,
    String upName, {
    int page = 1,
  }) async {
    try {
      final json = await _getWbiJson(
        'https://api.bilibili.com/x/space/wbi/arc/search',
        {
          'mid': mid,
          'ps': 24,
          'pn': page,
          'order': 'pubdate',
        },
      );
      if (json['code'] == 0) {
        final vlist =
            json['data']?['list']?['vlist'] as List<dynamic>? ?? const [];
        if (vlist.isNotEmpty) {
          return vlist
              .whereType<Map<String, dynamic>>()
              .map(VideoItem.fromSpaceArchiveJson)
              .toList();
        }
      }
    } catch (_) {
      // Guest access to space/wbi/arc/search can return HTTP 412; fallback below.
    }

    if (upName.trim().isEmpty) return const [];
    final searched = await searchVideos(upName, page: page, order: 'pubdate');
    final exact = searched.where((v) => v.authorMid == mid).toList();
    return exact.isNotEmpty ? exact : searched;
  }

  /// Generates a web QR login session.
  Future<QrCodeSession> generateQrCode() async {
    final json = await _getJson(
      'https://passport.bilibili.com/x/passport-login/web/qrcode/generate',
    );
    _checkCode(json, '生成登录二维码失败');
    final data = json['data'] as Map<String, dynamic>;
    return QrCodeSession(
      url: (data['url'] ?? '').toString(),
      qrcodeKey: (data['qrcode_key'] ?? '').toString(),
    );
  }

  /// Polls QR scan/confirm status and extracts auth cookies upon completion.
  Future<QrPollResult> pollQrCode(String qrcodeKey) async {
    final resp = await _dio.get<Map<String, dynamic>>(
      'https://passport.bilibili.com/x/passport-login/web/qrcode/poll',
      queryParameters: {'qrcode_key': qrcodeKey},
    );
    final body = resp.data ?? const <String, dynamic>{};
    final data = body['data'] as Map<String, dynamic>? ?? const {};
    final code = (data['code'] as int?) ?? -1;
    final message = (data['message'] ?? '').toString();

    if (code != 0) {
      return QrPollResult(code: code, message: message);
    }

    final cookiePairs = <String, String>{};
    final setCookies = resp.headers.map['set-cookie'] ?? const <String>[];
    for (final header in setCookies) {
      final firstPart = header.split(';').first;
      final eq = firstPart.indexOf('=');
      if (eq > 0) {
        final k = firstPart.substring(0, eq).trim();
        final v = firstPart.substring(eq + 1).trim();
        if (k.isNotEmpty && v.isNotEmpty) {
          cookiePairs[k] = v;
        }
      }
    }

    // Fallback: parse cross-domain callback URL params if headers omitted them.
    final callbackUrl = (data['url'] ?? '').toString();
    if (callbackUrl.isNotEmpty) {
      final uri = Uri.tryParse(callbackUrl);
      if (uri != null) {
        for (final key in ['SESSDATA', 'bili_jct', 'DedeUserID', 'DedeUserID__ckMd5']) {
          final val = uri.queryParameters[key];
          if (val != null && val.isNotEmpty && !cookiePairs.containsKey(key)) {
            cookiePairs[key] = val;
          }
        }
      }
    }

    final cookieHeader =
        cookiePairs.entries.map((e) => '${e.key}=${e.value}').join('; ');
    return QrPollResult(
      code: 0,
      message: message,
      cookieHeader: cookieHeader,
    );
  }

  /// Fetches currently authenticated user's profile, or `null` when logged out.
  Future<UserInfo?> fetchCurrentUser() async {
    final json = await _getJson('https://api.bilibili.com/x/web-interface/nav');
    if (json['code'] != 0) return null;
    final data = json['data'] as Map<String, dynamic>?;
    if (data == null || data['isLogin'] != true) return null;
    return UserInfo.fromNavData(data);
  }
}
