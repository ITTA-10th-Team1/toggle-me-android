import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/network/member_api.dart';
import '../../../core/widgets/app_notice.dart';
import '../../guide/data/guide_progress_store.dart';
import '../../guide/presentation/tutorial_coach.dart';
import '../../guide/presentation/tutorial_run.dart';
import '../../guide/presentation/usage_guide_screen.dart';
import '../../mypage/data/models/my_profile.dart';
import '../../social/presentation/widgets/share_taste_dialog.dart';
import '../data/room_repository.dart';
import '../data/room_weather_service.dart';
import '../data/weather_region_store.dart';
import '../domain/room_data.dart';
import '../domain/room_weather.dart';
import 'room_edit_screen.dart';
import 'room_mood_hashtags.dart';
import 'room_screen.dart';

class MemberRoomScreen extends StatefulWidget {
  const MemberRoomScreen({
    super.key,
    this.repository,
    this.guideProgress,
    this.tutorialReplay,
  });
  final RoomRepository? repository;
  final GuideProgressStore? guideProgress;
  final TutorialReplayRequest? tutorialReplay;
  @override
  State<MemberRoomScreen> createState() => _MemberRoomScreenState();
}

class _MemberRoomScreenState extends State<MemberRoomScreen>
    with WidgetsBindingObserver {
  late final repo = widget.repository ?? RoomRepository(memberApi);
  RoomData? room;
  String? error;
  bool loading = true;
  int generation = 0;
  late final guideProgress = widget.guideProgress ?? GuideProgressStore();
  bool guideChecked = false;
  bool guideOpen = false;
  final _recordKey = GlobalKey();
  final _targetKey = GlobalKey();
  TutorialRun? _run;
  bool _opening = false;
  bool _arrived = false;
  Rect? _bounds;
  Timer? _arrival;

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _arrival?.cancel();
    super.dispose();
  }

  void _clearTutorial() {
    _arrival?.cancel();
    _run = null;
    _bounds = null;
    _arrived = false;
  }

  Future<void> _endGuide() async {
    final id = memberId;
    if (id == null) return;
    await guideProgress.complete(id);
    if (mounted && memberId == id) {
      setState(_clearTutorial);
    }
  }

  Future<bool> _finish() async {
    try {
      await _endGuide();
      return true;
    } catch (_) {
      if (mounted) showAppNotice(context, '완료 정보를 저장하지 못했어요. 다시 시도해 주세요.');
      return false;
    }
  }

  void _markArrival(Rect bounds) {
    if (!mounted || _run?.itemId == null || _bounds != null) return;
    _arrival?.cancel();
    setState(() => _bounds = bounds);
    _arrival = Timer(const Duration(milliseconds: 2600), () {
      if (mounted) {
        setState(() {
          _arrived = true;
        });
      }
    });
  }

  Future<void> _openCollection(int typeId) async {
    if (_opening) return;
    final run = _run;
    if (run != null && (typeId != run.typeId || !_arrived)) {
      return;
    }
    _opening = true;
    try {
      await context.push(
        Uri(
          path: AppRoutes.items,
          queryParameters: {'furnitureTypeId': '$typeId'},
        ).toString(),
        extra: run,
      );
      if (!mounted) return;
      if (run != null && _run == run) {
        if (run.finished) {
          await showDialog<void>(
            context: context,
            barrierDismissible: false,
            barrierColor: const Color(0x4d000000),
            builder: (dialog) => PopScope(
              canPop: false,
              child: TutorialCard(
                finish: true,
                onAction: () async {
                  if (await _finish() && dialog.mounted) Navigator.pop(dialog);
                },
              ),
            ),
          );
        } else if (run.skipped) {
          await _finish();
        }
        return;
      }
      await load();
    } finally {
      _opening = false;
    }
  }

  bool _openingEditor = false;
  int? memberId;
  int? sparklingFurnitureTypeId;
  RoomWeather? _weather;
  WeatherRegion? _weatherRegion;
  String nickname = 'OO';
  String? _profileImageUrl;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final account = memberId;
    if (state == AppLifecycleState.resumed &&
        account != null &&
        !loading &&
        _run == null &&
        ModalRoute.of(context)?.isCurrent == true) {
      unawaited(_loadWeather(account, generation));
    }
  }

  Future<void> load({int? recordedFurnitureTypeId, int? recordedBy}) async {
    final request = ++generation;
    bool isActive() => mounted && request == generation;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final hasSession = await repo.api.hasSession;
      if (!mounted || request != generation) return;
      if (!hasSession) {
        context.go(AppRoutes.login);
        return;
      }
      final session = await repo.api.captureSession(isActive: isActive);
      final me = await repo.me(session: session);
      if (!isActive()) return;
      final account = (me['memberId'] as num).toInt();
      if (memberId != account) {
        _weather = null;
        _weatherRegion = null;
        _clearTutorial();
        guideChecked = false;
      }
      memberId = account;
      nickname = me['nickname'] as String? ?? 'OO';
      _profileImageUrl = MyProfile.profileImageUrlOf(me);
      if (me['onboardingStep'] != 'DONE') {
        if (mounted) context.go(AppRoutes.memberSetup);
        return;
      }
      final data = await repo.load(memberId: account, session: session);
      await session.ensureActive();
      if (!mounted || request != generation) return;
      if (data == null) {
        context.go(AppRoutes.memberSetup);
        return;
      }
      setState(() {
        room = data;
        sparklingFurnitureTypeId = recordedBy == memberId
            ? recordedFurnitureTypeId
            : _run?.typeId;
        loading = false;
      });
      final replay = widget.tutorialReplay;
      if (!guideChecked || replay?.pending == true) {
        final shouldOpen =
            replay?.pending == true ||
            (!guideChecked && !await guideProgress.hasCompleted(account));
        if (!mounted || request != generation) return;
        guideChecked = true;
        if (shouldOpen) {
          await WidgetsBinding.instance.endOfFrame;
          if (mounted &&
              request == generation &&
              ModalRoute.isCurrentOf(context) == true) {
            final isReplay = replay?.pending == true;
            replay?.pending = false;
            await showGuide(initial: !isReplay);
          }
        }
      }
      if (mounted &&
          _run == null &&
          request == generation &&
          ModalRoute.of(context)?.isCurrent == true) {
        unawaited(_loadWeather(account, request));
      }
    } catch (e) {
      if (!mounted || request != generation) return;
      if (e is MemberApiException &&
          ['UNAUTHORIZED', 'INVALID_REFRESH_TOKEN'].contains(e.code)) {
        context.go(AppRoutes.login);
      } else {
        setState(() {
          error = '$e';
          loading = false;
        });
      }
    }
  }

  Future<void> _loadWeather(int account, int request) async {
    bool isActive() =>
        mounted &&
        memberId == account &&
        request == generation &&
        ModalRoute.of(context)?.isCurrent == true;
    final region = await const WeatherRegionStore().read(memberId: account);
    if (!isActive()) return;
    if (_weatherRegion != region) {
      setState(() {
        _weatherRegion = region;
        _weather = null;
      });
    }
    final weather = await roomWeatherService.read(
      api: repo.api,
      memberId: account,
      region: region,
      isActive: isActive,
    );
    if (isActive() && _weatherRegion == region && weather != _weather) {
      setState(() => _weather = weather);
    }
  }

  Future<void> open(String path) async {
    await context.push(path);
    if (mounted && ModalRoute.of(context)?.isCurrent == true) await load();
  }

  Future<void> openRecording() async {
    final recordingMemberId = memberId;
    if (_opening) return;
    _opening = true;
    final run = _run;
    int? furnitureTypeId;
    try {
      furnitureTypeId = await context.push<int>(
        AppRoutes.itemCreate,
        extra: run,
      );
    } finally {
      _opening = false;
    }
    if (!mounted) return;
    if (run?.skipped == true) await _finish();
    if (run != null && furnitureTypeId == null) return;
    if (mounted) {
      await load(
        recordedFurnitureTypeId: furnitureTypeId,
        recordedBy: recordingMemberId,
      );
      if (mounted &&
          run != null &&
          run == _run &&
          run.itemId != null &&
          _bounds == null) {
        _arrival = Timer(const Duration(seconds: 10), () {
          if (mounted && _run == run && _bounds == null) {
            setState(() => _arrived = true);
          }
        });
      }
    }
  }

  Future<void> editRoom(RoomData data, {bool replayGuide = false}) async {
    if (_openingEditor || _run != null) return;
    _openingEditor = true;
    final request = generation;
    try {
      final session = await repo.api.captureSession(
        isActive: () => mounted && generation == request,
      );
      final member = await repo.me(session: session);
      if (!mounted || generation != request) return;
      if ((member['memberId'] as num).toInt() != memberId) {
        await load();
        return;
      }
      final account = memberId!;
      assert(() {
        final items = data.furniture.map(
          (item) =>
              "${item.code}:${item.scene['objectNodeName']}:${item.hidden ? 'hidden' : 'visible'}",
        );
        debugPrint('Room furniture: ${items.join(', ')}');
        return true;
      }());
      final showGuide =
          replayGuide || !await guideProgress.hasCompletedRoomEdit(account);
      if (!mounted || generation != request) return;
      final saved = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => RoomEditScreen(
            furniture: data.furniture,
            showGuide: showGuide,
            onGuideComplete: () => guideProgress.completeRoomEdit(account),
            onSave: (draft) =>
                repo.saveEdits(account, data, draft, session: session),
          ),
        ),
      );
      if (saved == true && mounted && generation == request) {
        await load();
      }
    } on MemberApiException catch (error) {
      if (mounted) showAppNotice(context, error.message);
    } finally {
      _openingEditor = false;
    }
  }

  Future<void> showGuide({bool initial = false}) async {
    if (guideOpen || memberId == null) return;
    guideOpen = true;
    final account = memberId!;
    try {
      final canReplayRoomEdit =
          !initial && await guideProgress.hasCompletedRoomEdit(account);
      if (!mounted ||
          memberId != account ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      await showUsageGuide(
        context,
        nickname: nickname,
        onComplete: () => _endGuide(),
        onRoomEdit: !canReplayRoomEdit
            ? null
            : () {
                final data = room;
                if (mounted && memberId == account && data != null) {
                  unawaited(editRoom(data, replayGuide: true));
                }
              },
        onStart: () {
          if (!mounted || account != memberId) return;
          setState(() {
            _clearTutorial();
            _run = TutorialRun();
          });
        },
      );
    } finally {
      guideOpen = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (error != null) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(error!, textAlign: TextAlign.center),
              TextButton(onPressed: load, child: const Text('다시 시도')),
              TextButton(
                onPressed: () => context.go(AppRoutes.login),
                child: const Text('로그인하기'),
              ),
            ],
          ),
        ),
      );
    }
    final data = room!;
    final run = _run;
    final saved = run?.itemId != null;
    final photo = run?.photo;
    final name = run?.furnitureName ?? '';
    final fallback = _arrived && _bounds == null;
    final step = run == null
        ? null
        : !saved
        ? CoachStep(
            1,
            _recordKey,
            '첫 취향을 기록해볼게요!\n‘기록하기’를 눌러주세요.',
            emphasis: '‘기록하기’',
            onNext: openRecording,
            above: true,
          )
        : !_arrived
        ? null
        : CoachStep(
            8,
            fallback ? _recordKey : _targetKey,
            fallback
                ? '기록을 저장했어요. 모아보기에서 확인해요.'
                : '기록한 취향은 가구에 담겨요.\n$name${name == "책상" || name == "거울" ? "을" : "를"} 다시 눌러볼까요?',
            blockTarget: fallback,
            onNext: () => _openCollection(run.typeId!),
          );
    return PopScope(
      canPop: run == null,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop &&
            run != null &&
            await confirmTutorialExit(context) &&
            mounted) {
          await _finish();
        }
      },
      child: TutorialCoach(
        step: step,
        onExit: () => _finish(),
        child: Stack(
          fit: StackFit.expand,
          children: [
            RoomScreen(
              recordKey: _recordKey,
              showHint: run == null,
              onBounds: saved ? _markArrival : null,
              targetKey: _targetKey,
              targetBounds: _bounds,

              key: ValueKey('${data.id}-$generation'),
              furniture: data.furniture,
              sparklingFurnitureTypeId: sparklingFurnitureTypeId,
              weather: _weather,
              moodHashtags: data.tags
                  .map(
                    (tag) => RoomMoodHashtag(
                      categoryId:
                          data.furniture
                              .where((e) => e.typeId == tag['furnitureTypeId'])
                              .firstOrNull
                              ?.code ??
                          '',
                      text: tag['name'] as String,
                    ),
                  )
                  .toList(),
              onFurnitureTap: (code) {
                final furniture = data.furniture.firstWhere(
                  (e) => e.code == code && !e.hidden,
                );

                _openCollection(furniture.feedTypeId);
              },
              onProfile: () => open(AppRoutes.mypage),
              profileImageUrl: _profileImageUrl,
              onEdit: () => editRoom(data),
              onRecord: openRecording,
              onShare: () => showShareTasteDialog(
                context,
                onRecord: openRecording,
                tags: data.tags.map((tag) => tag['name'] as String).toList(),
                nickname: nickname,
              ),
            ),
            if (saved) ...[
              if (!_arrived)
                const ModalBarrier(
                  dismissible: false,
                  color: Colors.transparent,
                ),
              if (_bounds != null) ...[
                IgnorePointer(
                  child: SafeArea(
                    child: Align(
                      alignment: const Alignment(0, -.65),
                      child: Material(
                        borderRadius: BorderRadius.circular(24),
                        color: const Color(0x99000000),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 36,
                            vertical: 8,
                          ),
                          child: Text(
                            '첫번째 취향이 담겼어요!',
                            style: AppTextStyles.body2.copyWith(
                              color: Colors.white,
                              height: 1.25,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (!_arrived &&
                    photo != null &&
                    !MediaQuery.disableAnimationsOf(context))
                  TweenAnimationBuilder<double>(
                    duration: const Duration(milliseconds: 600),
                    tween: Tween(begin: 0, end: 1),
                    curve: Curves.easeInOut,
                    builder: (context, t, child) {
                      final box =
                          _targetKey.currentContext?.findRenderObject()
                              as RenderBox?;
                      if (box == null || !box.hasSize) {
                        return const SizedBox.shrink();
                      }
                      final end = box.localToGlobal(
                        box.size.center(Offset.zero),
                      );
                      final start = MediaQuery.sizeOf(context)
                          .center(Offset.zero);
                      final point = Offset.lerp(start, end, t)!;
                      return Transform.translate(
                        offset: point - start,
                        child: Center(
                          child: Transform.scale(scale: 1 - t, child: child),
                        ),
                      );
                    },
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.memory(
                        photo,
                        width: 88,
                        height: 88,
                        fit: BoxFit.cover,
                        cacheWidth: 200,
                      ),
                    ),
                  ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
