import 'package:bb_like/main.dart';
import 'package:bb_like/models/bili_models.dart';
import 'package:bb_like/services/app_controller.dart';
import 'package:bb_like/services/bili_api.dart';
import 'package:bb_like/services/wbi_signer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeBiliApi extends BiliApi {
  @override
  Future<void> ensureInitialized() async {}

  @override
  Future<List<VideoItem>> fetchRecommended({
    int freshIdx = 1,
    int ps = 20,
  }) async {
    return const [
      VideoItem(
        aid: 1001,
        bvid: 'BV1xx411c7mD',
        cid: 2001,
        title: '极简美学设计解析：为什么留白这么高级',
        pic: '',
        authorName: '设计研究所',
        authorMid: 101,
        durationSec: 325,
        viewCount: 158000,
        danmakuCount: 420,
      ),
    ];
  }

  @override
  Future<List<VideoItem>> fetchPopular({
    int page = 1,
    int pageSize = 20,
  }) async {
    return const [
      VideoItem(
        aid: 1002,
        bvid: 'BV1yy411c7mE',
        cid: 2002,
        title: '全站热门测试视频标题',
        pic: '',
        authorName: '热门UP',
        authorMid: 102,
        durationSec: 185,
        viewCount: 920000,
        danmakuCount: 1200,
      ),
    ];
  }

  @override
  Future<List<VideoItem>> fetchRanking(int rid) async {
    return const [
      VideoItem(
        aid: 1003,
        bvid: 'BV1zz411c7mF',
        cid: 2003,
        title: '排行榜第一名测试视频',
        pic: '',
        authorName: '榜首UP',
        authorMid: 103,
        durationSec: 420,
        viewCount: 2400000,
        danmakuCount: 5300,
      ),
    ];
  }
}

void main() {
  group('WbiSigner', () {
    test('extracts keys and generates deterministic 32-char mixin key', () {
      const imgUrl =
          'https://i0.hdslb.com/bfs/wbi/7cd084941338484aae1ad9425b84077c.png';
      const subUrl =
          'https://i0.hdslb.com/bfs/wbi/4932caff0ff746eab6f01bf08b70ac45.png';

      final imgKey = WbiSigner.extractKey(imgUrl);
      final subKey = WbiSigner.extractKey(subUrl);
      expect(imgKey, '7cd084941338484aae1ad9425b84077c');
      expect(subKey, '4932caff0ff746eab6f01bf08b70ac45');

      final mixinKey = WbiSigner.getMixinKey(imgKey, subKey);
      expect(mixinKey, 'ea1db124af3c7062474693fa704f4ff8');
      expect(mixinKey.length, 32);
    });

    test('strips special chars, encodes spaces as %20, and produces deterministic w_rid', () {
      const mixinKey = 'ea1db124af3c7062474693fa704f4ff8';
      final qs = WbiSigner.signQueryString(
        {'keyword': "hello (world)!'*", 'page': 1},
        mixinKey,
        timestampSec: 1700000000,
      );

      expect(qs, contains('keyword=hello%20world'));
      expect(qs, isNot(contains('+')));
      expect(qs, contains('wts=1700000000'));
      expect(qs, contains('&w_rid='));

      final qsAgain = WbiSigner.signQueryString(
        {'page': 1, 'keyword': "hello (world)!'*"},
        mixinKey,
        timestampSec: 1700000000,
      );
      expect(qs, qsAgain);
    });
  });

  group('parseDanmakuXml', () {
    test('parses valid tags, unescapes XML entities, and sorts by timestamp', () {
      const xml = '''
<i>
  <d p="12.5,5,25,16711680,1700000002,0,abc,1">Top &amp; Red</d>
  <d p="3.2,1,25,16777215,1700000001,0,def,2">First &lt;Scroll&gt;</d>
  <d p="bad">Should be ignored</d>
  <d p="8.0,4,25,65280,1700000003,0,ghi,3">   </d>
</i>
''';
      final list = parseDanmakuXml(xml);
      expect(list.length, 2);
      expect(list[0].timeSec, 3.2);
      expect(list[0].mode, 1);
      expect(list[0].text, 'First <Scroll>');
      expect(list[0].colorValue, 0xFFFFFFFF);
      expect(list[1].timeSec, 12.5);
      expect(list[1].mode, 5);
      expect(list[1].text, 'Top & Red');
      expect(list[1].colorValue, 0xFFFF0000);
    });
  });

  group('Models & Formatters', () {
    test('formatCount, formatDuration, and normalizeBiliUrl work accurately', () {
      expect(formatCount(980), '980');
      expect(formatCount(12500), '1.3万');
      expect(formatCount(150000000), '1.5亿');

      expect(formatDuration(65), '01:05');
      expect(formatDuration(3665), '1:01:05');

      expect(
        normalizeBiliUrl('//i0.hdslb.com/bfs/archive/a.jpg'),
        'https://i0.hdslb.com/bfs/archive/a.jpg',
      );
      expect(
        normalizeBiliUrl('http://i0.hdslb.com/bfs/archive/a.jpg'),
        'https://i0.hdslb.com/bfs/archive/a.jpg',
      );
    });

    test('VideoItem.fromSearchJson strips highlight tags and parses duration', () {
      final item = VideoItem.fromSearchJson({
        'aid': 42,
        'bvid': 'BV1ab411c7de',
        'title': '<em class="keyword">Flutter</em> 极简客户端 &amp; 实战',
        'pic': '//i0.hdslb.com/test.jpg',
        'author': '技术UP',
        'mid': 888,
        'duration': '12:34',
        'play': 54321,
        'video_review': 123,
      });

      expect(item.title, 'Flutter 极简客户端 & 实战');
      expect(item.pic, 'https://i0.hdslb.com/test.jpg');
      expect(item.durationSec, 754);
      expect(item.viewCount, 54321);
    });
  });

  group('BiliPureApp Widget Smoke Test', () {
    testWidgets('renders home feed, navigates tabs, and toggles theme',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(1360, 860);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final controller = AppController(api: _FakeBiliApi());
      await controller.init(fetchRemote: false);

      await tester.pumpWidget(BiliPureApp(controller: controller));
      await tester.pumpAndSettle();

      expect(find.text('BiliPure'), findsOneWidget);
      expect(find.text('为你推荐'), findsOneWidget);
      expect(find.text('极简美学设计解析：为什么留白这么高级'), findsOneWidget);

      // Navigate to 热门
      await tester.tap(find.text('热门'));
      await tester.pumpAndSettle();
      expect(find.text('综合热门'), findsOneWidget);
      expect(find.text('全站热门测试视频标题'), findsOneWidget);

      // Navigate to 排行
      await tester.tap(find.text('排行'));
      await tester.pumpAndSettle();
      expect(find.text('排行榜第一名测试视频'), findsOneWidget);

      // Navigate to 我的 & toggle theme
      await tester.tap(find.text('我的'));
      await tester.pumpAndSettle();
      expect(find.text('游客浏览模式'), findsOneWidget);

      expect(controller.themeMode, ThemeMode.light);
      await tester.tap(find.text('深色模式'));
      await tester.pumpAndSettle();
      expect(controller.themeMode, ThemeMode.dark);
    });

    testWidgets('renders mobile portrait layout without overflow across tabs',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final controller = AppController(api: _FakeBiliApi());
      await controller.init(fetchRemote: false);

      await tester.pumpWidget(BiliPureApp(controller: controller));
      await tester.pumpAndSettle();

      expect(find.text('BiliPure'), findsOneWidget);
      expect(find.text('为你推荐'), findsOneWidget);

      await tester.tap(find.text('热门'));
      await tester.pumpAndSettle();
      expect(find.text('综合热门'), findsOneWidget);

      await tester.tap(find.text('排行'));
      await tester.pumpAndSettle();
      expect(find.text('排行榜第一名测试视频'), findsOneWidget);

      await tester.tap(find.text('我的'));
      await tester.pumpAndSettle();
      expect(find.text('游客浏览模式'), findsOneWidget);

      await tester.tap(find.text('偏好设置'));
      await tester.pumpAndSettle();
      expect(find.text('显示模式'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
