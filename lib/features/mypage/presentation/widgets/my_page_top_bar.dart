import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import 'my_page_style.dart';

/// 마이페이지 화면 맨 위 줄: 뒤로가기 + 제목 (+ 오른쪽 버튼)
class MyPageTopBar extends StatelessWidget {
  const MyPageTopBar({
    super.key,
    required this.title,
    required this.onBack,
    this.trailing,
  });

  final String title;
  final VoidCallback onBack;

  /// 오른쪽 끝 버튼 (예: 설정). 없으면 비워둬요.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          MyPageCircleButton(
            tooltip: '뒤로가기',
            icon: Icons.arrow_back_ios_new,
            iconSize: 18,
            onPressed: onBack,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: MyPageStyle.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// 연한 베이지색 동그란 아이콘 버튼 (뒤로가기, 설정)
class MyPageCircleButton extends StatelessWidget {
  const MyPageCircleButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.iconSize = 22,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;
  final double iconSize;

  static const size = 48.0;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        style: IconButton.styleFrom(
          backgroundColor: MyPageStyle.circleButton,
          shape: const CircleBorder(),
        ),
        icon: Icon(icon, size: iconSize, color: AppColors.textPrimary),
      ),
    );
  }
}
