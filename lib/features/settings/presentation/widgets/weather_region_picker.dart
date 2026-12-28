import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../room/data/weather_region_store.dart';
import '../../data/weather_region_models.dart';
import '../../data/weather_regions.dart';

/// 시·도 → 시·군·구 순서로 고르는 드롭다운 두 개 (가입 마지막 단계, 비회원 시작, 설정 바텀시트 공용)
/// - 두 목록 모두 가나다순으로 보여줘요.
/// - 시·도를 바꾸면 시·군·구는 다시 골라야 해요.
/// - 둘 다 골라야 [onChanged]로 지역을 알려줘요. 하나라도 비면 null이에요.
class WeatherRegionPicker extends StatefulWidget {
  const WeatherRegionPicker({
    super.key,
    this.initialRegion,
    required this.onChanged,
    this.provinces = weatherProvinces,
  });

  /// 전에 고른 지역. 목록에 있으면 미리 골라둬요.
  final WeatherRegion? initialRegion;
  final ValueChanged<WeatherRegion?> onChanged;

  /// 고를 수 있는 지역 목록. 테스트에서 작은 목록으로 바꿔 끼워요.
  final List<WeatherProvince> provinces;

  @override
  State<WeatherRegionPicker> createState() => _WeatherRegionPickerState();
}

class _WeatherRegionPickerState extends State<WeatherRegionPicker> {
  WeatherProvince? _province;
  WeatherDistrict? _district;

  /// 가나다순 목록. 자료 파일은 기상청 순서 그대로 두고, 보여줄 때만 정렬해요.
  late final List<WeatherProvince> _provinces = [...widget.provinces]
    ..sort((a, b) => a.name.compareTo(b.name));

  List<WeatherDistrict> _districtsOf(WeatherProvince province) =>
      [...province.districts]..sort((a, b) => a.name.compareTo(b.name));

  @override
  void initState() {
    super.initState();
    final initial = widget.initialRegion;
    if (initial == null) return;
    for (final province in widget.provinces) {
      if (province.name != initial.province) continue;
      _province = province;
      for (final district in province.districts) {
        if (district.name == initial.district) _district = district;
      }
    }
  }

  void _selectProvince(WeatherProvince? province) {
    if (province == null || province == _province) return;
    setState(() {
      _province = province;
      _district = null;
    });
    widget.onChanged(null);
  }

  void _selectDistrict(WeatherDistrict? district) {
    final province = _province;
    if (district == null || province == null) return;
    setState(() => _district = district);
    widget.onChanged(district.toRegion(province));
  }

  @override
  Widget build(BuildContext context) {
    final province = _province;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _RegionDropdown<WeatherProvince>(
          hint: '시·도 선택',
          value: _province,
          items: _provinces,
          labelOf: (p) => p.name,
          onChanged: _selectProvince,
        ),
        const SizedBox(height: 10),
        _RegionDropdown<WeatherDistrict>(
          hint: province == null ? '시·도를 먼저 골라주세요' : '시·군·구 선택',
          value: _district,
          items: province == null ? const [] : _districtsOf(province),
          labelOf: (d) => d.name,
          // 시·도를 고르기 전에는 눌러도 열리지 않아요.
          onChanged: province == null ? null : _selectDistrict,
        ),
      ],
    );
  }
}

/// 회색 칸 모양 드롭다운. 목록은 안에서 스크롤되고, 고른 항목은 주황색이에요.
class _RegionDropdown<T> extends StatelessWidget {
  const _RegionDropdown({
    required this.hint,
    required this.value,
    required this.items,
    required this.labelOf,
    required this.onChanged,
  });

  final String hint;
  final T? value;
  final List<T> items;
  final String Function(T) labelOf;
  final ValueChanged<T?>? onChanged;

  static const _text = TextStyle(fontSize: 16, color: AppColors.textPrimary);
  static const _hint = TextStyle(fontSize: 16, color: AppColors.textHint);

  @override
  Widget build(BuildContext context) {
    final hintText = Text(hint, style: _hint);
    return Container(
      height: 52,
      padding: const EdgeInsets.only(left: 20, right: 12),
      decoration: BoxDecoration(
        color: AppColors.fieldBackground,
        borderRadius: BorderRadius.circular(12),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: true,
          hint: hintText,
          disabledHint: hintText,
          // 목록이 길어도 화면을 덮지 않게, 이 높이 안에서 스크롤돼요.
          menuMaxHeight: 320,
          borderRadius: BorderRadius.circular(12),
          dropdownColor: AppColors.white,
          icon: const Icon(Icons.keyboard_arrow_down_rounded),
          iconEnabledColor: AppColors.textSecondary,
          iconDisabledColor: AppColors.border,
          style: _text,
          onChanged: onChanged,
          // 닫혀 있을 때 칸에 보이는 글자 (주황색이 아닌 기본색)
          selectedItemBuilder: (_) => [
            for (final item in items)
              Align(
                alignment: Alignment.centerLeft,
                child: Text(labelOf(item), style: _text),
              ),
          ],
          items: [
            for (final item in items)
              DropdownMenuItem<T>(
                value: item,
                child: Text(
                  labelOf(item),
                  style: item == value
                      ? _text.copyWith(
                          color: AppColors.authAccent,
                          fontWeight: FontWeight.w600,
                        )
                      : _text,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
