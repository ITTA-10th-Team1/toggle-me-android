import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../app/theme/app_colors.dart';
import 'login_style.dart';

/// 약관 동의·상세 화면 공용 모양
abstract final class TermsStyle {
  static const sidePadding = 24.0;
  static const topBarHeight = 52.0;

  /// '(필수)'와 아직 정해지지 않은 [빈칸] 글자색
  static const accent = AppColors.authAccent;
  static const gray = AppColors.textHint;
  static const line = Color(0xFFEDEDED);

  static const title = TextStyle(
    fontSize: 20,
    height: 1.4,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
  );
  static const item = TextStyle(fontSize: 14, color: AppColors.textPrimary);
  static const small = TextStyle(fontSize: 12, height: 1.5, color: gray);
}

/// 상단 바: 왼쪽 ←만 있어요. (시안에 제목 없음)
class TermsTopBar extends StatelessWidget {
  const TermsTopBar({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: TermsStyle.topBarHeight,
      child: Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.only(left: 4),
          child: IconButton(
            tooltip: '뒤로가기',
            padding: EdgeInsets.zero,
            icon: SvgPicture.asset(
              'assets/images/img_common_back.svg',
              width: LoginStyle.backIconSize,
              height: LoginStyle.backIconSize,
            ),
            onPressed: onBack,
          ),
        ),
      ),
    );
  }
}

/// 글 안의 [ ] 부분(아직 정해지지 않은 빈칸)을 주황색으로 보여줘요. (시안과 같은 표시)
TextSpan highlightBlanks(String text, TextStyle style) {
  final spans = <TextSpan>[];
  final blank = RegExp(r'\[[^\]]*\]');
  var start = 0;
  for (final match in blank.allMatches(text)) {
    if (match.start > start) {
      spans.add(TextSpan(text: text.substring(start, match.start)));
    }
    spans.add(
      TextSpan(
        text: match.group(0),
        style: const TextStyle(color: TermsStyle.accent),
      ),
    );
    start = match.end;
  }
  if (start < text.length) spans.add(TextSpan(text: text.substring(start)));
  return TextSpan(style: style, children: spans);
}
