import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import 'settings_style.dart';

/// 설정·비밀번호 변경 화면 맨 위 줄: 왼쪽 뒤로가기(←) + 가운데 제목
class SettingsTopBar extends StatelessWidget {
  const SettingsTopBar({super.key, required this.title, required this.onBack});

  final String title;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 72,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: SizedBox.square(
              dimension: 48,
              child: IconButton(
                tooltip: '뒤로가기',
                onPressed: onBack,
                style: IconButton.styleFrom(
                  backgroundColor: SettingsStyle.circleButton,
                  shape: const CircleBorder(),
                ),
                icon: const Icon(
                  Icons.arrow_back,
                  size: 22,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ),
          // 양옆 버튼 자리만큼 비워서 긴 제목이 버튼과 겹치지 않게 해요.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 56),
            child: Text(
              title,
              style: SettingsStyle.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
