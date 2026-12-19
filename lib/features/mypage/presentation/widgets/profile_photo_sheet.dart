import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import 'my_page_style.dart';

/// 프로필 사진 바텀시트에서 고른 것
enum ProfilePhotoAction { album, reset }

/// 카메라 버튼을 누르면 뜨는 바텀시트: [앨범에서 선택] / [기본 이미지로 변경]
/// 바깥을 누르거나 내리면 null을 돌려줘요.
Future<ProfilePhotoAction?> showProfilePhotoSheet(BuildContext context) {
  return showModalBottomSheet<ProfilePhotoAction>(
    context: context,
    backgroundColor: MyPageStyle.background,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(6, 0, 6, 12),
              child: Text('프로필 사진', style: MyPageStyle.sectionTitle),
            ),
            DecoratedBox(
              decoration: MyPageStyle.card(),
              child: Column(
                children: [
                  _SheetRow(
                    text: '앨범에서 선택',
                    onTap: () =>
                        Navigator.pop(context, ProfilePhotoAction.album),
                  ),
                  const Divider(
                    height: 1,
                    indent: 16,
                    endIndent: 16,
                    color: MyPageStyle.cardBorder,
                  ),
                  _SheetRow(
                    text: '기본 이미지로 변경',
                    onTap: () =>
                        Navigator.pop(context, ProfilePhotoAction.reset),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _SheetRow extends StatelessWidget {
  const _SheetRow({required this.text, required this.onTap});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        width: double.infinity,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Text(
            text,
            style: const TextStyle(fontSize: 15, color: AppColors.textPrimary),
          ),
        ),
      ),
    );
  }
}
