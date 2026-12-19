import 'dart:math' as math;

import '../../../core/widgets/app_notice.dart';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'room_bottom_bar.dart';
import 'room_background.dart';
import 'room_model_view.dart';
import 'room_mood_hashtags.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_text_styles.dart';
import '../domain/room_data.dart';
import '../domain/room_weather.dart';
import '../../auth/data/guest_session.dart';
import '../data/room_weather_service.dart';
import '../data/weather_region_store.dart';
import '../domain/room_furniture_catalog.dart';
import '../../guide/presentation/guide_book_icon.dart';
import 'room_action_icon.dart';
import 'room_sky.dart';

/// 고정 카메라와 가구 터치. 실제 회원의 가구 표시는 서버 배치를 따릅니다.
class RoomScreen extends StatefulWidget {
  const RoomScreen({
    super.key,
    this.onProfile,
    this.onLogout,
    this.onGuide,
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
  final List<RoomFurniture>? furniture;
  final int? sparklingFurnitureTypeId;
  final RoomWeather? weather;
  final bool useGuestWeather;
  final VoidCallback? onLogout;
  final VoidCallback? onGuide;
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
  Widget _svg(String name, {double? width, double? height}) => name == 'profile'
      ? ClipOval(
          child: Image.asset(
            'assets/room/raster/profile.png',
            width: width,
            height: height,
            fit: BoxFit.cover,
          ),
        )
      : SvgPicture.asset(
          'assets/room/icons/$name.svg',
          width: width,
          height: height,
        );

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
                          padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
                          child: Row(
                            children: [
                              IconButton(
                                tooltip: '마이페이지',
                                style: IconButton.styleFrom(
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                onPressed: widget.onProfile,
                                icon: _svg('profile', width: 46, height: 46),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 46,
                                  maxWidth: 46,
                                  minHeight: 46,
                                  maxHeight: 46,
                                ),
                              ),
                              const SizedBox(width: 6),
                              IconButton(
                                tooltip: '로그아웃',
                                onPressed: widget.onLogout,
                                icon: _svg('logout', width: 46, height: 46),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints.tightFor(
                                  width: 46,
                                  height: 46,
                                ),
                                style: IconButton.styleFrom(
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                              ),
                              const SizedBox(width: 6),
                              IconButton(
                                tooltip: '이용가이드',
                                style: IconButton.styleFrom(
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                onPressed: widget.onGuide,
                                icon: const GuideBookIcon(),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 46,
                                  maxWidth: 46,
                                  minHeight: 46,
                                  maxHeight: 46,
                                ),
                              ),
                            ],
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
