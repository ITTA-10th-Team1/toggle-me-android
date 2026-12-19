import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../auth/presentation/widgets/login_style.dart';
import '../../../auth/presentation/widgets/primary_button.dart';
import '../../../room/data/weather_region_store.dart';
import 'settings_style.dart';
import 'weather_region_picker.dart';

/// 설정 > 날씨 맞춤 배경을 켤 때 뜨는 지역 선택 바텀시트
/// [저장]을 누르면 고른 지역을, [취소]나 바깥을 누르면 null을 돌려줘요.
Future<WeatherRegion?> showWeatherRegionSheet(BuildContext context) {
  return showModalBottomSheet<WeatherRegion>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => const _WeatherRegionSheet(),
  );
}

class _WeatherRegionSheet extends StatefulWidget {
  const _WeatherRegionSheet();

  @override
  State<_WeatherRegionSheet> createState() => _WeatherRegionSheetState();
}

class _WeatherRegionSheetState extends State<_WeatherRegionSheet> {
  WeatherRegion? _region;

  @override
  Widget build(BuildContext context) {
    final region = _region;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('날씨 지역 선택', style: SettingsStyle.title),
            const SizedBox(height: 6),
            const Text(
              '고른 지역의 날씨에 맞춰 방 배경이 바뀌어요.',
              style: SettingsStyle.rowSubtitle,
            ),
            const SizedBox(height: 20),
            WeatherRegionPicker(
              onChanged: (value) => setState(() => _region = value),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: '취소',
                    variant: AppButtonVariant.primary,
                    width: double.infinity,
                    height: LoginStyle.controlHeight,
                    backgroundColor: AppColors.fieldBackground,
                    textStyle: LoginStyle.loginButton.copyWith(
                      color: AppColors.textSecondary,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: PrimaryButton(
                    text: '저장',
                    onPressed: region == null
                        ? null
                        : () => Navigator.of(context).pop(region),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
