import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:toggle_me/app/theme/app_theme.dart';
import 'package:toggle_me/core/network/api_client.dart';
import 'package:toggle_me/features/feed/data/item_feed_model.dart';
import 'package:toggle_me/features/feed/presentation/feed_screen.dart';
import 'package:toggle_me/features/feed/presentation/providers/feed_provider.dart';
import 'package:toggle_me/features/guide/presentation/tutorial_coach.dart';
import 'package:toggle_me/features/guide/presentation/tutorial_run.dart';
import 'package:toggle_me/features/guide/presentation/usage_guide_screen.dart';
import 'package:toggle_me/features/item/data/item_image_picker.dart';
import 'package:toggle_me/features/item/data/item_repository.dart';
import 'package:toggle_me/features/item/model/item_model.dart';
import 'package:toggle_me/features/item/presentation/item_upload_screen.dart';
import 'package:toggle_me/features/item/presentation/providers/item_upload_provider.dart';
import 'package:toggle_me/features/item_detail/data/item_detail_model.dart';
import 'package:toggle_me/features/item_detail/presentation/item_detail_screen.dart';
import 'package:toggle_me/features/item_detail/presentation/providers/item_detail_provider.dart';
import 'package:toggle_me/features/room/presentation/room_bottom_bar.dart';
import 'package:toggle_me/features/auth/data/consent_service.dart';
import 'package:toggle_me/features/item/model/item_model.dart';
import 'package:toggle_me/features/item/model/item_extra_link.dart';

import 'features/auth/fake_consent_service.dart';

class _Picker implements ItemImagePicker {
  @override
  Future<XFile?> pickFromGallery() async => XFile.fromData(
    File('assets/room/raster/profile.png').readAsBytesSync(),
    name: 'photo.png',
  );
  @override
  Future<XFile?> pickFromCamera() => pickFromGallery();
}

class _Repo extends ItemRepository {
  _Repo(this.candidate, {this.waitForAnalysis}) : super(ApiClient());
  final Future<void>? waitForAnalysis;
  final bool candidate;
  int saves = 0;
  int analyses = 0;
  bool Function()? analysisShouldContinue;
  @override
  Future<String> uploadImage(Uint8List bytes) async => 'photo';
  @override
  Future<String> suggestFurniture(String key) async => 'auto';
  @override
  Future<String> requestAnalysis(String key, int id) async {
    analyses++;
    return 'manual';
  }

  @override
  Future<ImageAnalysisStatus> pollAnalysis(
    String id, {
    bool Function()? shouldContinue,
  }) async {
    if (id == 'auto') {
      analysisShouldContinue = shouldContinue;
      await waitForAnalysis;
    }
    return ImageAnalysisStatus.fromJson({
      'status': 'COMPLETED',
      'result': {
        if (id == 'manual') 'tags': ['쿠키'],
        'candidates': [
          if (candidate)
            {
              'furnitureTypeId': 82,
              'tags': ['딸기', '케이크'],
            },
        ],
      },
    });
  }

  @override
  Future<int> registerItem({
    List<ItemExtraLink> extraLinks = const [],
    required String imageKey,
    String? linkUrl,
    required int furnitureTypeId,
    int floorNumber = 1,
    required String memo,
    required String visibility,
    required List<String> tags,
  }) async {
    expect(furnitureTypeId, 82);
    expect(tags, candidate ? ['딸기', '케이크'] : ['쿠키']);
    expect(memo, candidate ? '테스트 메모' : '');
    saves++;
    return 713;
  }
}

class _Feed extends FeedNotifier {
  @override
  FeedState build() => const FeedState();
  @override
  Future<void> fetchInitial({int? furnitureTypeId, int? floorNumber}) async {
    state = FeedState(
      hasMore: false,
      items: [
        for (final id in [711, 713])
          ItemFeedModel(
            id: id,
            furnitureTypeId: 2,
            recordedOn: '',
            imageUrl: 'https://example.invalid/$id.png',
            visibility: 'PUBLIC',
            tags: const [],
            createdAt: DateTime.utc(2026),
          ),
      ],
    );
  }
}

class _Detail extends ItemDetailNotifier {
  @override
  ItemDetailState build() => const ItemDetailState(aiPhotoConsented: true);
  @override
  Future<void> fetchDetail(int itemId) async {
    state = ItemDetailState(
      aiPhotoConsented: true,
      isAiConsentLoaded: true,
      item: ItemDetailModel(
        id: itemId,
        furnitureTypeId: 2,
        recordedOn: '',
        imageUrl: '',
        visibility: 'PUBLIC',
        tags: const [],
        createdAt: DateTime.utc(2026),
      ),
    );
  }

  @override
  Future<void> fetchRecommendations(int itemId) async {
    state = state.copyWith(
      recommendations: const [
        ItemRecommendationModel(name: '파르페', imageUrl: ''),
      ],
    );
  }
}

Future<void> preview(WidgetTester tester, String name) async {
  if (!const bool.fromEnvironment('GUIDE_PREVIEW')) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byType(TutorialCard).evaluate().isNotEmpty
        ? find
              .ancestor(
                of: find.byType(TutorialCard),
                matching: find.byType(RepaintBoundary),
              )
              .first
        : find.byType(RepaintBoundary).first,
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory('build/guide-preview').createSync(recursive: true);
    File('build/guide-preview/$name.png')
        .writeAsBytesSync(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader(
      'Pretendard',
    )..addFont(rootBundle.load('assets/fonts/PretendardVariable.ttf'))).load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });

  test('box upload bypasses AI, selecting box clears previous tags', () async {
    final repo = _Repo(false);
    final container = ProviderContainer.test(
      overrides: [
        itemRepositoryProvider.overrideWithValue(repo),
        consentServiceProvider.overrideWithValue(
          FakeConsentService(
            status: const ConsentStatus(missing: [], aiPhotoConsented: true),
          ),
        ),
      ],
    );
    final sub = container.listen(itemUploadProvider, (_, _) {});
    final notifier = container.read(itemUploadProvider.notifier);
    await notifier.setImage(
      (await _Picker().pickFromGallery())!,
      furnitureTypeId: 126,
      skipAnalysis: true,
    );
    expect(sub.read().imageKey, 'photo');
    expect(sub.read().isGeneratingTags, isFalse);
    expect(repo.analyses, 0);
    await notifier.selectFurniture(82);
    notifier.toggleTag('쿠키');
    expect(sub.read().selectedTags, contains('쿠키'));
    await notifier.selectFurniture(126, skipAnalysis: true);
    expect(repo.analyses, 1);
    expect(sub.read().selectedTags, isEmpty);
    expect(sub.read().recommendedTags, isEmpty);
  });

  testWidgets('open the saved card by id, expand AI and return home', (
    tester,
  ) async {
    phone(tester);
    final run = TutorialRun()
      ..itemId = 713
      ..photo = File('assets/room/raster/profile.png').readAsBytesSync()
      ..furnitureName = '냉장고'
      ..furnitureCode = 'fridge';
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => Scaffold(
            body: TextButton(
              onPressed: () => context.push('/feed'),
              child: const Text('모아보기'),
            ),
          ),
        ),
        GoRoute(
          path: '/feed',
          builder: (_, _) => FeedScreen(furnitureTypeId: 2, tutorial: run),
        ),
        GoRoute(
          path: '/items/713',
          builder: (_, state) => ItemDetailScreen(
            itemId: 713,
            tutorial: state.extra as TutorialRun,
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          feedProvider.overrideWith(_Feed.new),
          itemDetailProvider.overrideWith(_Detail.new),
          consentServiceProvider.overrideWithValue(
            FakeConsentService(
              status: const ConsentStatus(missing: [], aiPhotoConsented: true),
            ),
          ),
        ],
        child: MaterialApp.router(
          theme: AppTheme.lightTheme,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('모아보기'));
    await tester.pumpAndSettle();
    expect(find.text('9/11'), findsOneWidget);
    await preview(tester, 'step9');
    await tester.tap(find.bySemanticsLabel('방금 기록한 사진 열기'));
    await tester.pumpAndSettle();
    expect(find.text('10/11'), findsOneWidget);
    await preview(tester, 'step10');
    await tester.tap(find.text('다음'));
    await tester.pumpAndSettle();
    expect(find.text('11/11'), findsOneWidget);
    await preview(tester, 'step11');
    expect(find.text('파르페'), findsOneWidget);
    await tester.tap(find.text('완료'));
    await tester.pumpAndSettle();
    expect(run.finished, isTrue);
    expect(find.text('모아보기'), findsOneWidget);
  });
  testWidgets('without recommendations, expand the saved record at step 10', (
    tester,
  ) async {
    phone(tester);
    final run = TutorialRun()
      ..itemId = 713
      ..furnitureCode = 'desk';
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          itemDetailProvider.overrideWith(_Detail.new),
          consentServiceProvider.overrideWithValue(
            FakeConsentService(
              status: const ConsentStatus(missing: [], aiPhotoConsented: true),
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: ItemDetailScreen(itemId: 713, tutorial: run),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('10/11'), findsOneWidget);
    expect(find.text('이것도 좋아하실 것 같아요!'), findsNothing);
    await tester.tap(find.text('기록 자세히 보기'));
    await tester.pumpAndSettle();
    expect(find.text('11/11'), findsOneWidget);
    expect(find.text('작성한 메모가 없어요.'), findsOneWidget);
    expect(find.text('완료'), findsOneWidget);
  });

  testWidgets('four intro pages lead to an explicit choice', (tester) async {
    phone(tester);
    var started = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () =>
                  showUsageGuide(context, onStart: () => started = true),
              child: const Text('열기'),
            ),
          ),
        ),
      ),
    );
    for (final label in ['열기', '다음', '다음', '다음', '이해했어요', '같이 해보기']) {
      if (label == '같이 해보기') {
        expect(find.text('혼자 둘러보기'), findsOneWidget);
        await preview(tester, 'choice');
      }
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }
    expect(started, isTrue);
  });

  testWidgets(
    'home highlights the recording button and blocks share, skip can be confirmed',
    (tester) async {
      phone(tester);
      final recordKey = GlobalKey();
      var records = 0, shares = 0, skips = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: TutorialCoach(
            step: CoachStep(
              1,
              recordKey,
              '첫 취향을 기록해볼게요!\\n‘기록하기’를 눌러주세요.',
              emphasis: '‘기록하기’',
              above: true,
            ),
            onExit: () => skips++,
            child: Scaffold(
              bottomNavigationBar: Padding(
                padding: const EdgeInsets.all(10),
                child: RoomBottomBar(
                  recordKey: recordKey,
                  onRecord: () => records++,
                  onShare: () => shares++,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('1/11'), findsOneWidget);
      await preview(tester, 'step1');
      await tester.tapAt(tester.getCenter(find.byTooltip('공유하기')));
      expect(shares, 0);
      await tester.tap(find.text('기록하기'));
      expect(records, 1);
      await tester.tap(find.text('나가기 ›'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('그만하기'));
      await tester.pumpAndSettle();
      expect(skips, 1);
    },
  );

  testWidgets('furniture highlight and completion dialog', (tester) async {
    phone(tester);
    final key = GlobalKey();
    var done = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: TutorialCoach(
          step: CoachStep(8, key, '기록한 취향은 가구에 담겨요.\\n냉장고를 다시 눌러볼까요?'),
          onExit: () {},
          child: Scaffold(
            body: Builder(
              builder: (context) => Align(
                alignment: const Alignment(.85, .15),
                child: GestureDetector(
                  key: key,
                  onTap: () => showDialog<void>(
                    context: context,
                    builder: (ctx) => TutorialCard(
                      finish: true,
                      onAction: () {
                        done = true;
                        Navigator.pop(ctx);
                      },
                    ),
                  ),
                  child: const SizedBox(
                    width: 68,
                    height: 100,
                    child: Text('냉장고'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('8/11'), findsOneWidget);
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
    expect(find.text('첫 취향이 담겼어요!'), findsOneWidget);
    await preview(tester, 'finish');
    await tester.tap(find.text('내 방으로'));
    await tester.pumpAndSettle();
    expect(done, isTrue);
  });

  for (final (candidate, exitDuringAnalysis) in [
    (true, false),
    (false, false),
    (true, true),
  ]) {
    final name = exitDuringAnalysis
        ? 'leaving during photo analysis discards the late result'
        : 'photo first to saved item, automatic selection: $candidate';
    testWidgets(name, (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final run = TutorialRun();
      final analysis = Completer<void>();
      final repo = _Repo(candidate, waitForAnalysis: analysis.future);
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => Scaffold(
              body: TextButton(
                onPressed: () => context.push<int>('/upload'),
                child: const Text('열기'),
              ),
            ),
          ),
          GoRoute(
            path: '/upload',
            builder: (_, _) =>
                ItemUploadScreen(tutorial: run, picker: _Picker()),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            recordingFurnitureProvider.overrideWith(
              (ref, floorNumber) async => {'fridge': 82, 'desk': 103, 'mirror': 71},
            ),
            itemRepositoryProvider.overrideWithValue(repo),
            consentServiceProvider.overrideWithValue(
              FakeConsentService(
                status: const ConsentStatus(
                  missing: [],
                  aiPhotoConsented: true,
                ),
              ),
            ),
          ],
          child: MaterialApp.router(
            theme: AppTheme.lightTheme,
            routerConfig: router,
            builder: exitDuringAnalysis
                ? (context, child) => MediaQuery(
                    data: MediaQuery.of(context)
                        .copyWith(disableAnimations: true),
                    child: child!,
                  )
                : null,
          ),
        ),
      );
      Future<void> tap(String label) async {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      await tester.pumpAndSettle();
      await tap('열기');
      expect(find.text('2/11'), findsOneWidget);
      if (candidate) await preview(tester, 'step2');
      await tap('나가기 ›');
      await tap('계속하기');
      await tap('사진을 올려주세요');
      await tester.tap(find.text('갤러리에서 선택'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('2/11'), findsOneWidget);
      final coachIndicator = find.byWidgetPredicate(
        (widget) =>
            widget is CircularProgressIndicator && widget.strokeWidth == 2,
      );
      expect(coachIndicator, findsOneWidget);
      expect(
        tester.widget<CircularProgressIndicator>(coachIndicator).value,
        isNull,
      );
      final indicatorPaint = find.descendant(
        of: coachIndicator,
        matching: find.byType(CustomPaint),
      );
      final before = tester.widget<CustomPaint>(indicatorPaint).painter!;
      await tester.pump(const Duration(milliseconds: 120));
      final after = tester.widget<CustomPaint>(indicatorPaint).painter!;
      expect(after.shouldRepaint(before), isTrue);
      expect(find.byIcon(Icons.more_horiz), findsNothing);
      expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, '다음'))
            .onPressed,
        isNull,
      );
      if (exitDuringAnalysis) {
        expect(repo.analysisShouldContinue?.call(), isTrue);
        await tester.tap(find.text('나가기 ›'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        await tester.tap(find.text('그만하기'));
        await tester.pumpAndSettle();

        expect(find.text('열기'), findsOneWidget);
        expect(run.skipped, isTrue);
        expect(repo.analysisShouldContinue?.call(), isFalse);
        analysis.complete();
        await tester.pumpAndSettle();
        expect(find.text('열기'), findsOneWidget);
        expect(find.text('3/11'), findsNothing);
        expect(run.itemId, isNull);
        expect(repo.analyses, 0);
        expect(repo.saves, 0);
        expect(tester.takeException(), isNull);
        return;
      }

      analysis.complete();
      await tester.pumpAndSettle();
      expect(find.text('3/11'), findsOneWidget);
      if (candidate) await preview(tester, 'step3');
      if (!candidate) await tap('냉장고');
      await tap('다음');
      expect(find.text('4/11'), findsOneWidget);
      expect(find.text('상자'), findsOneWidget);
      expect(find.text('상자').hitTestable(), findsNothing);
      if (candidate) await preview(tester, 'step4');
      await tap('다음');
      expect(find.text('5/11'), findsOneWidget);
      if (candidate) {
        await preview(tester, 'step5');
        await tester.enterText(find.byType(TextField), '테스트 메모');
        tester.view.viewInsets = const FakeViewPadding(bottom: 290);
        await tester.pumpAndSettle();
        await preview(tester, 'keyboard');
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
      }
      await tap('다음');
      expect(find.text('6/11'), findsOneWidget);
      await tap(candidate ? '딸기' : '쿠키');
      if (candidate) {
        await tap('케이크');
        await preview(tester, 'step6');
      }
      await tap('다음');
      expect(find.text('7/11'), findsOneWidget);
      if (candidate) await preview(tester, 'step7');
      await tap('다음');
      expect(run.itemId, 713);
      expect(run.typeId, 82);
      expect(repo.saves, 1);
    });
  }
}
