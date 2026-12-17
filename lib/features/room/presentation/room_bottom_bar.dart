import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/widgets/app_button.dart';

import '../domain/room_record_prompts.dart';
import '../domain/room_weather.dart';

class RoomBottomBar extends StatelessWidget {
  const RoomBottomBar({super.key, this.onRecord, this.onShare, this.recordKey});

  final Key? recordKey;
  final VoidCallback? onRecord;
  final VoidCallback? onShare;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Center(
        heightFactor: 1,
        child: Container(
          width: 231,
          height: 63,
          padding: const EdgeInsets.symmetric(horizontal: 5.8),
          decoration: const ShapeDecoration(
            color: AppColors.surfaceMuted,
            shape: StadiumBorder(),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: AppButton(
                  key: recordKey,
                  label: '기록하기',
                  onPressed: onRecord,
                  variant: AppButtonVariant.primary,
                  backgroundColor: AppColors.roomAccent,
                  width: 160,
                  height: 52,
                  horizontalPadding: 10,
                  textStyle: AppTextStyles.head3.copyWith(
                    fontWeight: FontWeight.w500,
                    height: 19.777 / 18,
                    letterSpacing: -.45,
                  ),
                  leading: SvgPicture.asset(
                    'assets/room/icons/record_plus.svg',
                  ),
                ),
              ),
              SizedBox.square(
                dimension: 52,
                child: IconButton(
                  tooltip: '공유하기',
                  onPressed: onShare,
                  padding: EdgeInsets.zero,
                  icon: SvgPicture.asset('assets/room/icons/home_share.svg'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class RoomRecordHint extends StatefulWidget {
  const RoomRecordHint({super.key, this.weather});

  final RoomWeather? weather;

  @override
  State<RoomRecordHint> createState() => _RoomRecordHintState();
}

class _RoomRecordHintState extends State<RoomRecordHint> {
  final _random = Random();
  String? _prompt;

  void _pickPrompt() {
    final candidates = roomRecordPrompts(DateTime.now(), widget.weather);
    candidates.remove(_prompt);
    _prompt = candidates[_random.nextInt(candidates.length)];
  }

  @override
  void initState() {
    super.initState();
    _pickPrompt();
  }

  @override
  void didUpdateWidget(RoomRecordHint oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.weather != widget.weather) _pickPrompt();
  }

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    children: [
      SvgPicture.asset(
        'assets/room/icons/home_hint.svg',
        excludeFromSemantics: true,
      ),
      Positioned.fill(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 13),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              _prompt!,
              style: AppTextStyles.body2.copyWith(
                color: AppColors.white,
                height: 19.777 / 16,
              ),
            ),
          ),
        ),
      ),
    ],
  );
}
