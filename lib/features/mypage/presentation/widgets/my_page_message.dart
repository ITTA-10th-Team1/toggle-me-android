import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import 'my_page_style.dart';

/// 안내 문구 + 버튼 하나 (불러오기 실패, 로그인 필요)
/// 마이페이지와 해시태그 전체보기가 같이 써요.
class MyPageMessage extends StatelessWidget {
  const MyPageMessage({
    super.key,
    required this.text,
    required this.buttonText,
    required this.onPressed,
  });

  final String text;
  final String buttonText;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(text, style: MyPageStyle.message, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.textPrimary,
              side: const BorderSide(color: AppColors.textPrimary),
              shape: const StadiumBorder(),
            ),
            child: Text(buttonText),
          ),
        ],
      ),
    );
  }
}
