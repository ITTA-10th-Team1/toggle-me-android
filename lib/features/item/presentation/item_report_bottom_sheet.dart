import 'package:flutter/material.dart';
import 'package:toggle_me/app/theme/app_colors.dart';

class ItemReportSelection {
  const ItemReportSelection({required this.targets, required this.reason});

  final List<String> targets;
  final String reason;
}

class ItemReportBottomSheet extends StatefulWidget {
  const ItemReportBottomSheet({super.key});

  @override
  State<ItemReportBottomSheet> createState() => _ItemReportBottomSheetState();
}

class _ItemReportBottomSheetState extends State<ItemReportBottomSheet> {
  final Set<String> _selectedTargets = {'RECOMMENDED_TAG'};

  String _selectedReason = 'INAPPROPRIATE';

  final List<Map<String, String>> _targets = const [
    {'label': '카테고리', 'value': 'CATEGORY'},
    {'label': '추천 태그', 'value': 'RECOMMENDED_TAG'},
  ];

  final List<Map<String, String>> _reasons = const [
    {'label': '불쾌하거나 부적절한 내용이에요', 'value': 'INAPPROPRIATE'},
    {'label': '사진과 맞지 않아요', 'value': 'MISMATCH'},
    {'label': '개인정보가 드러나요', 'value': 'PRIVACY'},
    {'label': '기타', 'value': 'ETC'},
  ];

  void _toggleTarget(String value) {
    setState(() {
      if (_selectedTargets.contains(value)) {
        _selectedTargets.remove(value);
      } else {
        _selectedTargets.add(value);
      }
    });
  }

  Widget _buildRadioButton(bool selected) {
    return Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? AppColors.roomAccent : AppColors.white,
        border: selected
            ? null
            : Border.all(color: AppColors.textSecondary, width: 1.2),
      ),
      child: selected
          ? Center(
              child: Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: AppColors.white,
                  shape: BoxShape.circle,
                ),
              ),
            )
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
        decoration: const BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFD9D9D9),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 22),

            const Text(
              'AI 결과 신고',
              style: TextStyle(
                fontFamily: 'Pretendard',
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),

            const Text(
              '신고 내용은 운영자가 확인하고 AI 개선에 반영해요.',
              style: TextStyle(
                fontFamily: 'Pretendard',
                fontSize: 16,
                fontWeight: FontWeight.w400,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 24),

            const Text(
              '무엇이 문제인가요? (중복 선택 가능)',
              style: TextStyle(
                fontFamily: 'Pretendard',
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),

            Wrap(
              spacing: 8,
              children: _targets.map((target) {
                final value = target['value']!;
                final selected = _selectedTargets.contains(value);

                return ChoiceChip(
                  label: Text(target['label']!),
                  selected: selected,
                  showCheckmark: false,
                  onSelected: (_) => _toggleTarget(value),
                  backgroundColor: AppColors.white,
                  selectedColor: AppColors.uploadBackground,
                  side: BorderSide(
                    color: selected ? AppColors.roomAccent : AppColors.border,
                  ),
                  labelStyle: TextStyle(
                    fontFamily: 'Pretendard',
                    fontSize: 14,
                    color: AppColors.textPrimary,
                    fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
                  ),
                  shape: const StadiumBorder(),
                );
              }).toList(),
            ),
            const SizedBox(height: 24),

            const Text(
              '신고 이유',
              style: TextStyle(
                fontFamily: 'Pretendard',
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),

            ..._reasons.map((reason) {
              final value = reason['value']!;
              final selected = _selectedReason == value;

              return InkWell(
                onTap: () {
                  setState(() => _selectedReason = value);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      _buildRadioButton(selected),
                      const SizedBox(width: 10),
                      Text(
                        reason['label']!,
                        style: const TextStyle(
                          fontFamily: 'Pretendard',
                          fontSize: 14,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),

            const SizedBox(height: 18),

            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: _selectedTargets.isEmpty
                    ? null
                    : () {
                        Navigator.pop(
                          context,
                          ItemReportSelection(
                            targets: _selectedTargets.toList(),
                            reason: _selectedReason,
                          ),
                        );
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.black,
                  disabledBackgroundColor: AppColors.disabled,
                  foregroundColor: AppColors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                  elevation: 0,
                ),
                child: const Text(
                  '신고하기',
                  style: TextStyle(
                    fontFamily: 'Pretendard',
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
