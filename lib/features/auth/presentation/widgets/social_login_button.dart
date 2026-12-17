import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../app/theme/app_colors.dart';
import 'login_style.dart';

/// 카카오 / 구글 / 네이버 동그라미 버튼. 크기는 모두 54x54.
/// 네이버는 아직 화면에 안 보여서(이미지도 없음) 임시로 글자를 넣었어요.
enum SocialType {
  kakao('카카오 로그인'),
  google('구글 로그인'),
  naver('네이버 로그인');

  const SocialType(this.label);

  /// 화면 읽기 프로그램이 읽어주는 이름
  final String label;
}

class SocialLoginButton extends StatelessWidget {
  const SocialLoginButton({
    super.key,
    required this.type,
    required this.onPressed,
  });

  final SocialType type;
  final VoidCallback onPressed;

  static const _size = LoginStyle.socialButtonSize;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPressed,
      customBorder: const CircleBorder(),
      child: switch (type) {
        // 카카오는 디자인 이미지에 배경과 아이콘이 모두 들어 있어요.
        SocialType.kakao => Image.asset(
          'assets/images/img_login_kakao.png',
          width: _size,
          height: _size,
          semanticLabel: type.label,
        ),
        SocialType.google => _circle(
          color: AppColors.fieldBackground,
          child: SvgPicture.asset(
            'assets/images/img_login_google.svg',
            width: 28,
            height: 28,
            semanticsLabel: type.label,
          ),
        ),
        SocialType.naver => _circle(
          color: AppColors.naver,
          child: Text(
            'N',
            semanticsLabel: type.label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      },
    );
  }

  Widget _circle({required Color color, required Widget child}) => Container(
    width: _size,
    height: _size,
    decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    alignment: Alignment.center,
    child: child,
  );
}
