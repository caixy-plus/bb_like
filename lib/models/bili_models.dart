import 'package:flutter/material.dart';

/// Normalizes Bilibili media URLs (protocol-relative or HTTP) to HTTPS.
String normalizeBiliUrl(String? url) {
  if (url == null || url.isEmpty) return '';
  final trimmed = url.trim();
  if (trimmed.startsWith('//')) {
    return 'https:$trimmed';
  }
  if (trimmed.startsWith('http://')) {
    return 'https://${trimmed.substring(7)}';
  }
  return trimmed;
}

/// Unescapes common HTML entities and numeric character references.
String unescapeHtml(String input) {
  if (input.isEmpty) return input;
  var result = input
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&apos;', "'")
      .replaceAll('&nbsp;', ' ');

  result = result.replaceAllMapped(RegExp(r'&#(\d+);'), (match) {
    final code = int.tryParse(match.group(1) ?? '');
    return code != null ? String.fromCharCode(code) : match.group(0)!;
  });

  result = result.replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'), (match) {
    final code = int.tryParse(match.group(1) ?? '', radix: 16);
    return code != null ? String.fromCharCode(code) : match.group(0)!;
  });

  return result;
}

/// Strips HTML highlight tags (e.g. `<em class="keyword">`) and unescapes entities.
String cleanBiliText(String? input) {
  if (input == null || input.isEmpty) return '';
  final noTags = input.replaceAll(RegExp(r'<[^>]*>'), '');
  return unescapeHtml(noTags).trim();
}

/// Formats large counts cleanly in Chinese units (e.g., `1.2万`, `3.4亿`).
String formatCount(int count) {
  if (count < 0) return '0';
  if (count >= 100000000) {
    final val = count / 100000000;
    return '${val.toStringAsFixed(val >= 10 ? 0 : 1)}亿';
  }
  if (count >= 10000) {
    final val = count / 10000;
    return '${val.toStringAsFixed(val >= 100 ? 0 : 1)}万';
  }
  return '$count';
}

/// Formats seconds into `MM:SS` or `H:MM:SS`.
String formatDuration(int totalSeconds) {
  if (totalSeconds <= 0) return '00:00';
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  final seconds = totalSeconds % 60;
  final mm = minutes.toString().padLeft(2, '0');
  final ss = seconds.toString().padLeft(2, '0');
  if (hours > 0) {
    return '$hours:$mm:$ss';
  }
  return '$mm:$ss';
}

/// Parses duration strings like `"12:34"` or `"1:02:03"` from search results.
int parseDurationText(String? text) {
  if (text == null || text.isEmpty) return 0;
  final parts = text.split(':').map((e) => int.tryParse(e.trim()) ?? 0).toList();
  if (parts.length == 2) {
    return parts[0] * 60 + parts[1];
  }
  if (parts.length == 3) {
    return parts[0] * 3600 + parts[1] * 60 + parts[2];
  }
  return int.tryParse(text) ?? 0;
}

/// Formats a Unix timestamp in seconds as a concise relative or calendar label.
String formatRelativeTime(int unixSeconds) {
  if (unixSeconds <= 0) return '';
  final dt = DateTime.fromMillisecondsSinceEpoch(unixSeconds * 1000);
  final now = DateTime.now();
  final diff = now.difference(dt);
  if (diff.inMinutes < 1) return '刚刚';
  if (diff.inMinutes < 60) return '${diff.inMinutes}分钟前';
  if (diff.inHours < 24) return '${diff.inHours}小时前';
  if (diff.inDays < 7) return '${diff.inDays}天前';
  if (dt.year == now.year) return '${dt.month}-${dt.day}';
  return '${dt.year}-${dt.month}-${dt.day}';
}

int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? fallback;
  return fallback;
}

/// Represents a Bilibili video summary across feeds, rankings, search, and local lists.
class VideoItem {
  const VideoItem({
    required this.aid,
    required this.bvid,
    required this.cid,
    required this.title,
    required this.pic,
    required this.authorName,
    required this.authorMid,
    this.authorFace = '',
    this.durationSec = 0,
    this.viewCount = 0,
    this.danmakuCount = 0,
    this.likeCount = 0,
    this.pubDate = 0,
    this.desc = '',
    this.tname = '',
    this.rcmdReason = '',
  });

  final int aid;
  final String bvid;
  final int cid;
  final String title;
  final String pic;
  final String authorName;
  final int authorMid;
  final String authorFace;
  final int durationSec;
  final int viewCount;
  final int danmakuCount;
  final int likeCount;
  final int pubDate;
  final String desc;
  final String tname;
  final String rcmdReason;

  factory VideoItem.fromRcmdJson(Map<String, dynamic> json) {
    final owner = json['owner'] as Map<String, dynamic>? ?? const {};
    final stat = json['stat'] as Map<String, dynamic>? ?? const {};
    final reason = json['rcmd_reason'] as Map<String, dynamic>? ?? const {};
    return VideoItem(
      aid: _asInt(json['id']),
      bvid: (json['bvid'] ?? '').toString(),
      cid: _asInt(json['cid']),
      title: cleanBiliText(json['title']?.toString()),
      pic: normalizeBiliUrl(json['pic']?.toString()),
      authorName: cleanBiliText(owner['name']?.toString()),
      authorMid: _asInt(owner['mid']),
      authorFace: normalizeBiliUrl(owner['face']?.toString()),
      durationSec: _asInt(json['duration']),
      viewCount: _asInt(stat['view']),
      danmakuCount: _asInt(stat['danmaku']),
      likeCount: _asInt(stat['like']),
      pubDate: _asInt(json['pubdate']),
      tname: (json['tname'] ?? '').toString(),
      rcmdReason: cleanBiliText(reason['content']?.toString()),
    );
  }

  factory VideoItem.fromPopularJson(Map<String, dynamic> json) {
    final owner = json['owner'] as Map<String, dynamic>? ?? const {};
    final stat = json['stat'] as Map<String, dynamic>? ?? const {};
    final reason = json['rcmd_reason'] as Map<String, dynamic>? ?? const {};
    return VideoItem(
      aid: _asInt(json['aid']),
      bvid: (json['bvid'] ?? '').toString(),
      cid: _asInt(json['cid']),
      title: cleanBiliText(json['title']?.toString()),
      pic: normalizeBiliUrl(json['pic']?.toString()),
      authorName: cleanBiliText(owner['name']?.toString()),
      authorMid: _asInt(owner['mid']),
      authorFace: normalizeBiliUrl(owner['face']?.toString()),
      durationSec: _asInt(json['duration']),
      viewCount: _asInt(stat['view']),
      danmakuCount: _asInt(stat['danmaku']),
      likeCount: _asInt(stat['like']),
      pubDate: _asInt(json['pubdate']),
      desc: cleanBiliText(json['desc']?.toString()),
      tname: (json['tname'] ?? '').toString(),
      rcmdReason: cleanBiliText(reason['content']?.toString()),
    );
  }

  factory VideoItem.fromSearchJson(Map<String, dynamic> json) {
    return VideoItem(
      aid: _asInt(json['aid']),
      bvid: (json['bvid'] ?? '').toString(),
      cid: _asInt(json['cid']),
      title: cleanBiliText(json['title']?.toString()),
      pic: normalizeBiliUrl(json['pic']?.toString()),
      authorName: cleanBiliText(json['author']?.toString()),
      authorMid: _asInt(json['mid']),
      authorFace: normalizeBiliUrl(json['upic']?.toString()),
      durationSec: parseDurationText(json['duration']?.toString()),
      viewCount: _asInt(json['play']),
      danmakuCount: _asInt(json['video_review']),
      likeCount: _asInt(json['like']),
      pubDate: _asInt(json['pubdate']),
      desc: cleanBiliText(json['description']?.toString()),
      tname: (json['typename'] ?? '').toString(),
    );
  }

  factory VideoItem.fromSpaceArchiveJson(Map<String, dynamic> json) {
    return VideoItem(
      aid: _asInt(json['aid']),
      bvid: (json['bvid'] ?? '').toString(),
      cid: 0,
      title: cleanBiliText(json['title']?.toString()),
      pic: normalizeBiliUrl(json['pic']?.toString()),
      authorName: cleanBiliText(json['author']?.toString()),
      authorMid: _asInt(json['mid']),
      durationSec: parseDurationText(json['length']?.toString()),
      viewCount: _asInt(json['play']),
      danmakuCount: _asInt(json['video_review']),
      pubDate: _asInt(json['created']),
      desc: cleanBiliText(json['description']?.toString()),
    );
  }

  factory VideoItem.fromJson(Map<String, dynamic> json) {
    return VideoItem(
      aid: _asInt(json['aid']),
      bvid: (json['bvid'] ?? '').toString(),
      cid: _asInt(json['cid']),
      title: (json['title'] ?? '').toString(),
      pic: normalizeBiliUrl(json['pic']?.toString()),
      authorName: (json['authorName'] ?? '').toString(),
      authorMid: _asInt(json['authorMid']),
      authorFace: normalizeBiliUrl(json['authorFace']?.toString()),
      durationSec: _asInt(json['durationSec']),
      viewCount: _asInt(json['viewCount']),
      danmakuCount: _asInt(json['danmakuCount']),
      likeCount: _asInt(json['likeCount']),
      pubDate: _asInt(json['pubDate']),
      desc: (json['desc'] ?? '').toString(),
      tname: (json['tname'] ?? '').toString(),
      rcmdReason: (json['rcmdReason'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'aid': aid,
        'bvid': bvid,
        'cid': cid,
        'title': title,
        'pic': pic,
        'authorName': authorName,
        'authorMid': authorMid,
        'authorFace': authorFace,
        'durationSec': durationSec,
        'viewCount': viewCount,
        'danmakuCount': danmakuCount,
        'likeCount': likeCount,
        'pubDate': pubDate,
        'desc': desc,
        'tname': tname,
        'rcmdReason': rcmdReason,
      };

  VideoItem copyWith({
    int? aid,
    String? bvid,
    int? cid,
    String? title,
    String? pic,
    String? authorName,
    int? authorMid,
    String? authorFace,
    int? durationSec,
    int? viewCount,
    int? danmakuCount,
    int? likeCount,
    int? pubDate,
    String? desc,
    String? tname,
    String? rcmdReason,
  }) {
    return VideoItem(
      aid: aid ?? this.aid,
      bvid: bvid ?? this.bvid,
      cid: cid ?? this.cid,
      title: title ?? this.title,
      pic: pic ?? this.pic,
      authorName: authorName ?? this.authorName,
      authorMid: authorMid ?? this.authorMid,
      authorFace: authorFace ?? this.authorFace,
      durationSec: durationSec ?? this.durationSec,
      viewCount: viewCount ?? this.viewCount,
      danmakuCount: danmakuCount ?? this.danmakuCount,
      likeCount: likeCount ?? this.likeCount,
      pubDate: pubDate ?? this.pubDate,
      desc: desc ?? this.desc,
      tname: tname ?? this.tname,
      rcmdReason: rcmdReason ?? this.rcmdReason,
    );
  }
}

/// Represents a single part/episode of a multi-P video.
class VideoPagePart {
  const VideoPagePart({
    required this.cid,
    required this.page,
    required this.partTitle,
    required this.durationSec,
  });

  final int cid;
  final int page;
  final String partTitle;
  final int durationSec;

  factory VideoPagePart.fromJson(Map<String, dynamic> json) {
    return VideoPagePart(
      cid: _asInt(json['cid']),
      page: _asInt(json['page'], 1),
      partTitle: cleanBiliText(json['part']?.toString()),
      durationSec: _asInt(json['duration']),
    );
  }
}

/// Full video metadata including episodes and engagement statistics.
class VideoDetail {
  const VideoDetail({
    required this.item,
    required this.pages,
    this.replyCount = 0,
    this.favoriteCount = 0,
    this.coinCount = 0,
    this.shareCount = 0,
    this.ownerFans = 0,
  });

  final VideoItem item;
  final List<VideoPagePart> pages;
  final int replyCount;
  final int favoriteCount;
  final int coinCount;
  final int shareCount;
  final int ownerFans;

  factory VideoDetail.fromViewJson(Map<String, dynamic> json) {
    final base = VideoItem.fromPopularJson(json);
    final stat = json['stat'] as Map<String, dynamic>? ?? const {};
    final rawPages = json['pages'] as List<dynamic>? ?? const [];
    final pages = rawPages
        .whereType<Map<String, dynamic>>()
        .map(VideoPagePart.fromJson)
        .toList();
    return VideoDetail(
      item: base,
      pages: pages,
      replyCount: _asInt(stat['reply']),
      favoriteCount: _asInt(stat['favorite']),
      coinCount: _asInt(stat['coin']),
      shareCount: _asInt(stat['share']),
    );
  }
}

/// Selectable video stream quality and its resolved URLs.
class VideoQualityOption {
  const VideoQualityOption({
    required this.qn,
    required this.description,
    required this.url,
    this.backupUrls = const [],
    this.audioUrl,
  });

  final int qn;
  final String description;
  final String url;
  final List<String> backupUrls;
  final String? audioUrl;

  List<String> get allCandidateUrls => [
        if (url.isNotEmpty) url,
        ...backupUrls.where((u) => u.isNotEmpty),
      ];
}

/// Resolved stream payload for a video part.
class PlayStreamInfo {
  const PlayStreamInfo({
    required this.currentQuality,
    required this.qualities,
  });

  final int currentQuality;
  final List<VideoQualityOption> qualities;

  VideoQualityOption? get activeOption {
    if (qualities.isEmpty) return null;
    for (final q in qualities) {
      if (q.qn == currentQuality && q.url.isNotEmpty) return q;
    }
    for (final q in qualities) {
      if (q.url.isNotEmpty) return q;
    }
    return qualities.first;
  }

  String get primaryUrl => activeOption?.url ?? '';
}

/// Single Danmaku bullet comment parsed from Bilibili XML.
class DanmakuItem {
  const DanmakuItem({
    required this.timeSec,
    required this.mode,
    required this.fontSize,
    required this.colorValue,
    required this.text,
  });

  final double timeSec;
  final int mode;
  final int fontSize;
  final int colorValue;
  final String text;
}

/// Comment item with optional nested sub-replies.
class ReplyItem {
  const ReplyItem({
    required this.rpid,
    required this.userName,
    required this.userAvatar,
    required this.userLevel,
    required this.message,
    required this.likeCount,
    required this.ctime,
    this.subReplies = const [],
  });

  final int rpid;
  final String userName;
  final String userAvatar;
  final int userLevel;
  final String message;
  final int likeCount;
  final int ctime;
  final List<ReplyItem> subReplies;

  factory ReplyItem.fromJson(Map<String, dynamic> json) {
    final member = json['member'] as Map<String, dynamic>? ?? const {};
    final levelInfo = member['level_info'] as Map<String, dynamic>? ?? const {};
    final content = json['content'] as Map<String, dynamic>? ?? const {};
    final rawSub = json['replies'] as List<dynamic>? ?? const [];

    return ReplyItem(
      rpid: _asInt(json['rpid']),
      userName: cleanBiliText(member['uname']?.toString()),
      userAvatar: normalizeBiliUrl(member['avatar']?.toString()),
      userLevel: _asInt(levelInfo['current_level']),
      message: unescapeHtml((content['message'] ?? '').toString()),
      likeCount: _asInt(json['like']),
      ctime: _asInt(json['ctime']),
      subReplies: rawSub
          .whereType<Map<String, dynamic>>()
          .map(ReplyItem.fromJson)
          .toList(),
    );
  }
}

/// Logged-in Bilibili account profile.
class UserInfo {
  const UserInfo({
    required this.mid,
    required this.uname,
    required this.face,
    required this.level,
    this.isVip = false,
    this.vipLabel = '',
  });

  final int mid;
  final String uname;
  final String face;
  final int level;
  final bool isVip;
  final String vipLabel;

  factory UserInfo.fromNavData(Map<String, dynamic> data) {
    final levelInfo = data['level_info'] as Map<String, dynamic>? ?? const {};
    final vip = data['vip'] as Map<String, dynamic>? ?? const {};
    final vipLabelMap = vip['label'] as Map<String, dynamic>? ?? const {};
    final vipStatus = _asInt(vip['status']);
    return UserInfo(
      mid: _asInt(data['mid']),
      uname: cleanBiliText(data['uname']?.toString()),
      face: normalizeBiliUrl(data['face']?.toString()),
      level: _asInt(levelInfo['current_level']),
      isVip: vipStatus == 1,
      vipLabel: cleanBiliText(vipLabelMap['text']?.toString()),
    );
  }
}

/// Public UP主 card profile.
class UpProfile {
  const UpProfile({
    required this.mid,
    required this.name,
    required this.face,
    required this.sign,
    required this.follower,
    required this.following,
    required this.archiveCount,
  });

  final int mid;
  final String name;
  final String face;
  final String sign;
  final int follower;
  final int following;
  final int archiveCount;

  factory UpProfile.fromCardData(Map<String, dynamic> data) {
    final card = data['card'] as Map<String, dynamic>? ?? const {};
    return UpProfile(
      mid: _asInt(card['mid']),
      name: cleanBiliText(card['name']?.toString()),
      face: normalizeBiliUrl(card['face']?.toString()),
      sign: cleanBiliText(card['sign']?.toString()),
      follower: _asInt(data['follower']),
      following: _asInt(card['attention']),
      archiveCount: _asInt(data['archive_count']),
    );
  }
}

/// Trending search keyword entry.
class HotSearchItem {
  const HotSearchItem({
    required this.keyword,
    required this.showName,
    this.iconUrl = '',
    this.isHot = false,
  });

  final String keyword;
  final String showName;
  final String iconUrl;
  final bool isHot;
}

/// Result from QR code generation.
class QrCodeSession {
  const QrCodeSession({required this.url, required this.qrcodeKey});

  final String url;
  final String qrcodeKey;
}

/// Result from polling QR code login state.
class QrPollResult {
  const QrPollResult({
    required this.code,
    required this.message,
    this.cookieHeader = '',
  });

  /// `0`: success, `86101`: waiting scan, `86090`: scanned awaiting confirm, `86038`: expired.
  final int code;
  final String message;
  final String cookieHeader;
}

/// Bilibili partition metadata for ranking tabs.
class PartitionItem {
  const PartitionItem({
    required this.rid,
    required this.name,
    required this.icon,
  });

  final int rid;
  final String name;
  final IconData icon;
}

const List<PartitionItem> kBiliPartitions = [
  PartitionItem(rid: 0, name: '全站', icon: Icons.local_fire_department_rounded),
  PartitionItem(rid: 1, name: '动画', icon: Icons.auto_awesome_rounded),
  PartitionItem(rid: 3, name: '音乐', icon: Icons.music_note_rounded),
  PartitionItem(rid: 129, name: '舞蹈', icon: Icons.nightlife_rounded),
  PartitionItem(rid: 4, name: '游戏', icon: Icons.sports_esports_rounded),
  PartitionItem(rid: 36, name: '知识', icon: Icons.menu_book_rounded),
  PartitionItem(rid: 188, name: '科技', icon: Icons.memory_rounded),
  PartitionItem(rid: 160, name: '生活', icon: Icons.coffee_rounded),
  PartitionItem(rid: 211, name: '美食', icon: Icons.restaurant_rounded),
  PartitionItem(rid: 217, name: '动物圈', icon: Icons.pets_rounded),
  PartitionItem(rid: 119, name: '鬼畜', icon: Icons.bolt_rounded),
  PartitionItem(rid: 155, name: '时尚', icon: Icons.checkroom_rounded),
  PartitionItem(rid: 5, name: '娱乐', icon: Icons.theater_comedy_rounded),
  PartitionItem(rid: 181, name: '影视', icon: Icons.movie_rounded),
];
