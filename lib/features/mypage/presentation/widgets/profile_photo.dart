import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';

/// 동그란 프로필 사진 (마이페이지, 프로필 편집, 설정에서 같이 써요)
/// - [bytes]가 있으면: 방금 앨범에서 고른 사진 (아직 저장 전)
/// - 아니고 [imageUrl]이 있으면: 서버에 저장된 사진
/// - 둘 다 없거나, 불러오는 중이거나, 불러오지 못하면: [placeholder] (기본 이미지)
class ProfilePhoto extends StatelessWidget {
  const ProfilePhoto({
    super.key,
    required this.size,
    required this.placeholder,
    this.imageUrl,
    this.bytes,
  });

  final double size;
  final Widget placeholder;
  final String? imageUrl;
  final Uint8List? bytes;

  @override
  Widget build(BuildContext context) {
    final bytes = this.bytes;
    final url = imageUrl;

    final Widget image;
    if (bytes != null) {
      image = Image.memory(
        bytes,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => placeholder,
      );
    } else if (url != null) {
      image = Image.network(
        url,
        // 웹에서 다른 주소(S3)의 사진도 보이게 해요. (친구 목록 사진과 같은 방식)
        webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
        fit: BoxFit.cover,
        loadingBuilder: (_, child, progress) =>
            progress == null ? child : placeholder,
        errorBuilder: (_, _, _) => placeholder,
      );
    } else {
      image = placeholder;
    }

    return ClipOval(
      child: SizedBox.square(
        dimension: size,
        // 배경이 투명한 사진도 동그란 틀이 보이게 흰 바탕을 깔아요.
        child: ColoredBox(color: AppColors.white, child: image),
      ),
    );
  }
}
