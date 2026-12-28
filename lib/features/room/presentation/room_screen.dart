import 'dart:math' as math;

import '../../../core/widgets/app_notice.dart';

import 'package:flutter/material.dart';

import 'room_bottom_bar.dart';
import 'room_background.dart';
import 'room_model_view.dart';
import 'room_mood_hashtags.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_text_styles.dart';
import '../domain/room_data.dart';
import '../domain/room_weather.dart';
import '../../auth/data/guest_session.dart';
import '../../mypage/presentation/widgets/my_page_style.dart';
import '../../mypage/presentation/widgets/profile_photo.dart';
import '../data/room_weather_service.dart';
import '../data/weather_region_store.dart';
import '../domain/room_furniture_catalog.dart';
import 'room_action_icon.dart';
import 'room_sky.dart';

/// 고정 카메라와 가구 터치. 실제 회원의 가구 표시는 서버 배치를 따릅니다.
class RoomScreen extends StatefulWidget {
  const RoomScreen({
    super.key,
    this.onProfile,
    this.profileImageUrl,
    this.onRecord,
    this.recordKey,
    this.onBounds,
    this.targetKey,
    this.targetBounds,
    this.showHint = true,
    this.onShare,
    this.onEdit,
    this.onCategory,
    this.onFurnitureTap,
    this.moodHashtags = const [],
    this.furniture,
    this.sparklingFurnitureTypeId,
    this.weather,
    this.useGuestWeather = false,
  });

  final GlobalKey? recordKey, targetKey;
  final ValueChanged<Rect>? onBounds;
  final Rect? targetBounds;
  final bool showHint;
  final VoidCallback? onProfile;

  /// 마이페이지 아이콘에 보여줄 내 프로필 사진. null이면 기본 이미지예요.
  final String? profileImageUrl;
  final List<RoomFurniture>? furniture;
  final int? sparklingFurnitureTypeId;
  final RoomWeather? weather;
  final bool useGuestWeather;
  final VoidCallback? onRecord;
  final VoidCallback? onShare;
  final VoidCallback? onEdit;
  final ValueChanged<String>? onCategory;

  /// Pinboard integration callback. Uses the room furniture catalog codes.
  /// onCategory remains as a fallback for the existing router.
  final ValueChanged<String>? onFurnitureTap;

  /// Empty means no analysis result; sample tags are passed only by the demo route.
  final List<RoomMoodHashtag> moodHashtags;

  @override
  State<RoomScreen> createState() => _RoomScreenState();
}

class _RoomScreenState extends State<RoomScreen> with WidgetsBindingObserver {
  RoomWeather? _guestWeather;
  WeatherRegion? _guestRegion;
  int _weatherRequest = 0;

  RoomWeather? get _weather =>
      widget.useGuestWeather ? _guestWeather : widget.weather;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.useGuestWeather) _loadGuestWeather();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        widget.useGuestWeather &&
        ModalRoute.of(context)?.isCurrent == true) {
      _loadGuestWeather();
    }
  }

  @override
  void didUpdateWidget(RoomScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.useGuestWeather != oldWidget.useGuestWeather) {
      _guestWeather = null;
      _weatherRequest++;
      if (widget.useGuestWeather) _loadGuestWeather();
    }
  }

  Future<void> _loadGuestWeather() async {
    final request = ++_weatherRequest;
    bool active() =>
        mounted && widget.useGuestWeather && request == _weatherRequest;
    final region = await const WeatherRegionStore().read(memberId: null);
    if (!active()) return;
    if (_guestRegion != region) {
      _guestRegion = region;
      if (_guestWeather != null) setState(() => _guestWeather = null);
    }
    if (region == null) return;
    final weather = await roomWeatherService.readGuest(
      session: guestSession,
      region: region,
      isActive: () =>
          mounted && widget.useGuestWeather && _guestRegion == region,
    );
    if (active() && weather != _guestWeather) {
      setState(() => _guestWeather = weather);
    }
  }

  void _openFurniture(String id) {
    if (!_isPlaced(id)) return;
    final name = RoomFurnitureCatalog.byCode[id]?.label;
    if (name == null) return;
    if (widget.onFurnitureTap != null) {
      widget.onFurnitureTap!(id);
    } else if (widget.onCategory != null) {
      widget.onCategory!(name);
    } else {
      _showFurnitureDetails((name, id));
    }
  }

  bool _isPlaced(String id) => widget.furniture == null
      ? RoomFurnitureCatalog.byCode.containsKey(id)
      : widget.furniture!.any(
          (e) =>
              e.code == id &&
              !e.hidden &&
              RoomFurnitureCatalog.forFurniture(e) != null,
        );

  void _showFurnitureDetails((String, String) category) {
    final placed = _isPlaced(category.$2);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _background,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(category.$1, style: AppTextStyles.head2),
                  ),
                  IconButton(
                    tooltip: '닫기',
                    onPressed: () => Navigator.pop(sheetContext),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              Text(placed ? '방에 배치되어 있어요.' : '아직 배치되지 않았어요.'),
              const SizedBox(height: 16),
              if (placed &&
                  (widget.onFurnitureTap != null || widget.onCategory != null))
                FilledButton(
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    _openFurniture(category.$2);
                  },
                  child: const Text('기록 보기'),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static const _background = AppColors.roomBackground;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      body: RoomDaylight(
        builder: (context, isNight) => RoomBackground(
          isNight: isNight,
          child: Stack(
            fit: StackFit.expand,
            children: [
              RoomStage(child: _buildScene(isNight)),
              SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(10, 14, 10, 0),
                          child: SizedBox(
                            width: double.infinity,
                            height: 46,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Image.asset(
                                  'assets/room/raster/title.png',
                                  width: 120,
                                  height: 24,
                                  semanticLabel: 'Toggle me',
                                ),
                                Positioned(
                                  left: 0,
                                  child: IconButton(
                                    tooltip: '마이페이지',
                                    style: IconButton.styleFrom(
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    onPressed: widget.onProfile,
                                    // 사진이 없으면 설정 화면과 같은 기본 이미지
                                    icon: ProfilePhoto(
                                      size: 46,
                                      imageUrl: widget.profileImageUrl,
                                      placeholder: const ColoredBox(
                                        color: MyPageStyle.placeholder,
                                        child: Icon(
                                          Icons.person,
                                          size: 28,
                                          color: AppColors.white,
                                        ),
                                      ),
                                    ),
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints.tightFor(
                                      width: 46,
                                      height: 46,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 22),
                        RoomMoodHashtags(tags: widget.moodHashtags),
                        Padding(
                          padding: const EdgeInsets.only(right: 20, top: 14),
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: IconButton(
                              tooltip: '방 편집',
                              onPressed:
                                  widget.onEdit ??
                                  () => showAppNotice(
                                    context,
                                    '방 편집 기능은 준비 중이에요.',
                                  ),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints.tightFor(
                                width: 46,
                                height: 46,
                              ),
                              icon: const RoomActionIcon(edit: true),
                            ),
                          ),
                        ),
                        const Spacer(),
                        if (widget.showHint) RoomRecordHint(weather: _weather),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(10, 12, 10, 0),
                          child: RoomBottomBar(
                            recordKey: widget.recordKey,
                            onRecord: widget.onRecord,
                            onShare:
                                widget.onShare ??
                                () => showAppNotice(context, '공유 기능은 준비 중이에요.'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildScene(bool isNight) => LayoutBuilder(
    builder: (context, size) {
      final bounds = widget.targetBounds;
      final region = bounds == null
          ? null
          : Rect.fromLTRB(
              bounds.left * size.maxWidth,
              bounds.top * size.maxHeight,
              bounds.right * size.maxWidth,
              bounds.bottom * size.maxHeight,
            );
      return Stack(
        fit: StackFit.expand,
        children: [
          RoomModelView(
            onBounds: widget.onBounds,
            furniture: widget.furniture,
            sparklingFurnitureTypeId: widget.sparklingFurnitureTypeId,
            weather: _weather,
            onFurniture: _openFurniture,
          ),
          if (_weather?.hasSky ?? true)
            Positioned.fill(
              child: RoomSky(weather: _weather, isNight: isNight),
            ),
          if (region != null) ...[
            Positioned.fromRect(
              rect: region,
              child: GestureDetector(
                key: widget.targetKey,
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  final target = widget.furniture
                      ?.where(
                        (f) => f.typeId == widget.sparklingFurnitureTypeId,
                      )
                      .firstOrNull;
                  if (target != null) {
                    _openFurniture(target.code);
                  }
                },
              ),
            ),
            Positioned(
              left: (region.right - 21).clamp(
                0.0,
                math.max(0.0, size.maxWidth - 26),
              ),
              top: math.max(0, region.top - 4),
              child: const IgnorePointer(
                child: CircleAvatar(
                  radius: 13,
                  backgroundColor: AppColors.roomAccent,
                  child: Text(
                    '1',
                    style: TextStyle(fontSize: 16, color: Colors.white),
                  ),
                ),
              ),
            ),
          ],
        ],
      );
    },
  );
}
