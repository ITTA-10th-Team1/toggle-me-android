import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../app/theme/app_colors.dart';
import 'settings_style.dart';

/// 확인 팝업 (로그아웃할까요?, 정말 탈퇴할까요?)
/// [확인]을 누르면 true, [취소]나 바깥을 누르면 false를 돌려줘요.
Future<bool> showSettingsConfirmDialog(
  BuildContext context, {
  required String title,
  String? message,
  required String confirmText,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierColor: Colors.black38,
    builder: (dialogContext) => _SettingsDialog(
      title: title,
      body: message == null
          ? null
          : Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                height: 1.4,
                color: AppColors.textSecondary,
              ),
            ),
      confirmText: confirmText,
      onConfirm: () => Navigator.pop(dialogContext, true),
      onCancel: () => Navigator.pop(dialogContext, false),
    ),
  );
  return result ?? false;
}

/// 자체 계정 탈퇴 전 비밀번호 확인 팝업. 입력한 비밀번호를 돌려주고, 취소하면 null이에요.
// TODO(design): 시안에 없는 팝업이라 확인 팝업 모양을 따라 만들었어요. 디자이너 확인 필요
Future<String?> showPasswordConfirmDialog(BuildContext context) {
  return showDialog<String>(
    context: context,
    barrierColor: Colors.black38,
    builder: (_) => const _PasswordConfirmDialog(),
  );
}

class _PasswordConfirmDialog extends StatefulWidget {
  const _PasswordConfirmDialog();

  @override
  State<_PasswordConfirmDialog> createState() => _PasswordConfirmDialogState();
}

class _PasswordConfirmDialogState extends State<_PasswordConfirmDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (_controller.text.isEmpty) return;
    Navigator.pop(context, _controller.text);
  }

  @override
  Widget build(BuildContext context) {
    return _SettingsDialog(
      title: '비밀번호를 입력해 주세요',
      body: TextField(
        controller: _controller,
        autofocus: true,
        obscureText: true,
        style: SettingsStyle.fieldText,
        textInputAction: TextInputAction.done,
        inputFormatters: [LengthLimitingTextInputFormatter(72)],
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          hintText: '현재 비밀번호',
          hintStyle: SettingsStyle.fieldHint,
          filled: true,
          fillColor: AppColors.white,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: SettingsStyle.divider),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: SettingsStyle.divider),
          ),
        ),
      ),
      confirmText: '탈퇴하기',
      onConfirm: _controller.text.isEmpty ? null : _submit,
      onCancel: () => Navigator.pop(context),
    );
  }
}

/// 팝업 틀: 제목 + (내용) + [취소] [확인]
class _SettingsDialog extends StatelessWidget {
  const _SettingsDialog({
    required this.title,
    required this.confirmText,
    required this.onConfirm,
    required this.onCancel,
    this.body,
  });

  final String title;
  final Widget? body;
  final String confirmText;
  final VoidCallback? onConfirm;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final body = this.body;

    return Dialog(
      backgroundColor: SettingsStyle.dialogBackground,
      insetPadding: const EdgeInsets.symmetric(horizontal: 40),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            if (body != null) ...[const SizedBox(height: 10), body],
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: _DialogButton(
                    label: '취소',
                    onPressed: onCancel,
                    background: AppColors.buttonSecondary,
                    border: AppColors.border,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _DialogButton(
                    label: confirmText,
                    onPressed: onConfirm,
                    background: SettingsStyle.accent,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DialogButton extends StatelessWidget {
  const _DialogButton({
    required this.label,
    required this.onPressed,
    required this.background,
    this.border,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color background;
  final Color? border;

  @override
  Widget build(BuildContext context) {
    final border = this.border;

    return SizedBox(
      height: 46,
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          backgroundColor: background,
          foregroundColor: AppColors.textPrimary,
          disabledBackgroundColor: AppColors.disabled,
          disabledForegroundColor: AppColors.textHint,
          shape: StadiumBorder(
            side: border == null ? BorderSide.none : BorderSide(color: border),
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
