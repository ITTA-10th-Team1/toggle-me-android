import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../mypage/presentation/widgets/my_page_style.dart';

/// 설정 화면들에서 쓰는 크기·색·글자 모양 모음
/// 카드 모양과 배경은 마이페이지와 같아요.
// TODO(design): 간격·크기는 시안 그림을 보고 맞춘 값이에요. 피그마 수치를 받으면 확인
// TODO(design): 시안 일부 글씨가 임시로 Noto Sans KR → 확정되면 Pretendard로 통일
abstract final class SettingsStyle {
  static const sidePadding = MyPageStyle.sidePadding;
  static const background = MyPageStyle.background;
  static const circleButton = MyPageStyle.circleButton;
  static const divider = MyPageStyle.cardBorder;
  static const grayText = MyPageStyle.grayText;
  static const placeholder = MyPageStyle.placeholder;
  static const accent = AppColors.authAccent;
  static const error = Colors.redAccent;

  /// 팝업 배경 (시안: 연한 아이보리)
  static const dialogBackground = AppColors.background;

  static BoxDecoration card() => MyPageStyle.card();

  static const title = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
  );
  static const sectionLabel = TextStyle(fontSize: 14, color: grayText);
  static const rowTitle = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w500,
    color: AppColors.textPrimary,
  );
  static const rowSubtitle = TextStyle(fontSize: 14, color: grayText);
  static const rowValue = TextStyle(
    fontSize: 16,
    color: AppColors.textSecondary,
  );
  static const nickname = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
  );
  static const fieldLabel = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
  );
  static const fieldText = TextStyle(
    fontSize: 15,
    color: AppColors.textPrimary,
  );
  static const fieldHint = TextStyle(fontSize: 14, color: AppColors.textHint);
  static const errorText = TextStyle(fontSize: 13, color: error);
  static const withdraw = TextStyle(
    fontSize: 13,
    color: grayText,
    decoration: TextDecoration.underline,
    decorationColor: grayText,
  );
}
