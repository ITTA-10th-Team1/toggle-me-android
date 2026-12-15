import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';

/// 마이페이지 화면에서 쓰는 크기·색·글자 모양 모음
abstract final class MyPageStyle {
  /// 화면 양옆 여백 (팀 공통 레이아웃: 10px)
  static const sidePadding = 10.0;

  static const background = AppColors.background;
  static const circleButton = Color(0xFFF5EFE3);
  static const cardBorder = Color(0xFFF1E9DC);
  static const chipBorder = Color(0xFFEFE7DA);
  static const strongChipBorder = Color(0xFFF9D5C0);
  static const placeholder = Color(0xFFD9D9D9);
  static const grayText = Color(0xFF8E8E8E);
  static const count = AppColors.roomAccent;

  static const title = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
  );
  static const sectionTitle = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
  );
  static const sectionAction = TextStyle(fontSize: 14, color: grayText);
  static const nickname = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
  );
  static const chip = TextStyle(fontSize: 15, color: AppColors.textPrimary);
  static const categoryLabel = TextStyle(
    fontSize: 14,
    color: AppColors.textSecondary,
  );
  static const categoryCount = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w700,
    color: count,
  );
  static const row = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w500,
    color: AppColors.textPrimary,
  );
  static const message = TextStyle(fontSize: 15, color: grayText);

  /// 흰 바탕 + 옅은 테두리의 둥근 카드
  static BoxDecoration card({double radius = 16}) => BoxDecoration(
    color: AppColors.white,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: cardBorder),
  );
}
