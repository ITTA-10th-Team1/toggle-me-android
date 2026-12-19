import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_notice.dart';
import '../../auth/data/password_rule.dart';
import '../data/settings_service.dart';
import 'widgets/settings_style.dart';
import 'widgets/settings_top_bar.dart';

/// 비밀번호 변경 (자체 로그인 계정만 들어와요)
/// - 새 비밀번호는 회원가입과 같은 규칙: 영문, 숫자, 특수문자 포함 8~16자
/// - 성공하면 다른 기기는 로그아웃되고, 이 기기는 새 토큰으로 바뀌어요. (서비스가 처리)
// TODO(design): 오류 상태(현재 비밀번호 틀림, 확인 불일치)는 시안이 없어서 기본 오류 문구 모양이에요.
class PasswordChangeScreen extends StatefulWidget {
  const PasswordChangeScreen({super.key, this.service});

  final SettingsService? service;

  @override
  State<PasswordChangeScreen> createState() => _PasswordChangeScreenState();
}

class _PasswordChangeScreenState extends State<PasswordChangeScreen> {
  late final SettingsService _service = widget.service ?? ApiSettingsService();

  final _currentController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();
  final _newFocus = FocusNode();

  /// 서버가 '현재 비밀번호가 틀렸다'고 하면 현재 비밀번호 칸 아래에 보여줘요.
  String? _currentError;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    for (final controller in [
      _currentController,
      _newController,
      _confirmController,
    ]) {
      controller.addListener(_refresh);
    }
    _newFocus.addListener(_refresh);
  }

  @override
  void dispose() {
    _currentController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    _newFocus.dispose();
    super.dispose();
  }

  void _refresh() => setState(() {});

  String get _current => _currentController.text;
  String get _new => _newController.text;
  String get _confirm => _confirmController.text;

  bool get _newValid => PasswordRule.isValid(_new);
  bool get _confirmMatches => _confirm == _new;

  bool get _canSubmit =>
      !_isSubmitting &&
      _current.isNotEmpty &&
      _newValid &&
      _confirm.isNotEmpty &&
      _confirmMatches;

  /// 새 비밀번호를 입력하다가 칸을 벗어났는데 규칙에 안 맞으면 안내해요.
  String? get _newError => _new.isNotEmpty && !_newValid && !_newFocus.hasFocus
      ? '${PasswordRule.guide}로 입력해 주세요.'
      : null;

  String? get _confirmError =>
      _confirm.isNotEmpty && !_confirmMatches ? '새 비밀번호가 일치하지 않아요.' : null;

  /// ←·휴대폰 뒤로가기. 요청 중에는 막아요.
  /// 기다리는 동안 나가서 로그아웃하거나 다른 계정으로 로그인하면,
  /// 늦게 온 응답이 예전 계정의 새 토큰을 저장해 버릴 수 있어서예요.
  void _goBack() {
    if (_isSubmitting) {
      showAppNotice(context, '요청을 처리하고 있어요. 잠시만 기다려 주세요.');
      return;
    }
    _leave();
  }

  void _leave() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.settings);
    }
  }

  Future<void> _submit() async {
    if (!_canSubmit) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _isSubmitting = true;
      _currentError = null;
    });
    try {
      await _service.changePassword(
        currentPassword: _current,
        newPassword: _new,
      );
      if (!mounted) return;
      showAppNotice(context, '비밀번호를 바꿨어요.');
      _leave();
    } on PasswordChangeException catch (e) {
      if (!mounted) return;
      if (e.isCurrentPasswordWrong) {
        setState(() => _currentError = e.message);
      } else {
        showAppNotice(context, e.message);
      }
    } catch (_) {
      if (mounted) showAppNotice(context, const SettingsException().message);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isSubmitting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goBack();
      },
      child: Scaffold(
        backgroundColor: SettingsStyle.background,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: SettingsStyle.sidePadding,
            ),
            child: Column(
              children: [
                SettingsTopBar(title: '비밀번호 변경', onBack: _goBack),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.only(top: 12, bottom: 24),
                    children: [
                      _PasswordField(
                        label: '현재 비밀번호',
                        hintText: '현재 비밀번호를 입력하세요',
                        controller: _currentController,
                        errorText: _currentError,
                        maxLength: 72,
                        onChanged: (_) {
                          // 다시 입력하면 지난 오류는 지워요.
                          if (_currentError != null) {
                            setState(() => _currentError = null);
                          }
                        },
                      ),
                      const SizedBox(height: 24),
                      _PasswordField(
                        label: '새 비밀번호',
                        hintText: PasswordRule.guide,
                        controller: _newController,
                        focusNode: _newFocus,
                        errorText: _newError,
                        maxLength: PasswordRule.maxLength,
                      ),
                      const SizedBox(height: 24),
                      _PasswordField(
                        label: '새 비밀번호 확인',
                        hintText: '한 번 더 입력하세요',
                        controller: _confirmController,
                        errorText: _confirmError,
                        maxLength: PasswordRule.maxLength,
                        onSubmitted: (_) => _submit(),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: FilledButton(
                      onPressed: _canSubmit ? _submit : null,
                      style: FilledButton.styleFrom(
                        backgroundColor: SettingsStyle.accent,
                        foregroundColor: AppColors.textPrimary,
                        disabledBackgroundColor: AppColors.disabled,
                        disabledForegroundColor: AppColors.textHint,
                        shape: const StadiumBorder(),
                      ),
                      child: _isSubmitting
                          ? const SizedBox.square(
                              dimension: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: AppColors.textPrimary,
                              ),
                            )
                          : const Text(
                              '변경하기',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 제목 + 흰 입력칸(가림 처리, 눈 아이콘) + 오류 문구
class _PasswordField extends StatefulWidget {
  const _PasswordField({
    required this.label,
    required this.hintText,
    required this.controller,
    required this.maxLength,
    this.focusNode,
    this.errorText,
    this.onChanged,
    this.onSubmitted,
  });

  final String label;
  final String hintText;
  final TextEditingController controller;
  final int maxLength;
  final FocusNode? focusNode;
  final String? errorText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  State<_PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<_PasswordField> {
  bool _obscure = true;

  OutlineInputBorder _border(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: BorderSide(color: color),
  );

  @override
  Widget build(BuildContext context) {
    final errorText = widget.errorText;
    final hasError = errorText != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.label, style: SettingsStyle.fieldLabel),
        const SizedBox(height: 10),
        TextField(
          controller: widget.controller,
          focusNode: widget.focusNode,
          obscureText: _obscure,
          style: SettingsStyle.fieldText,
          textInputAction: widget.onSubmitted == null
              ? TextInputAction.next
              : TextInputAction.done,
          inputFormatters: [
            FilteringTextInputFormatter.deny(RegExp(r'\s')),
            LengthLimitingTextInputFormatter(widget.maxLength),
          ],
          onChanged: widget.onChanged,
          onSubmitted: widget.onSubmitted,
          decoration: InputDecoration(
            hintText: widget.hintText,
            hintStyle: SettingsStyle.fieldHint,
            filled: true,
            fillColor: AppColors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 15,
            ),
            enabledBorder: _border(
              hasError ? SettingsStyle.error : SettingsStyle.divider,
            ),
            focusedBorder: _border(
              hasError ? SettingsStyle.error : SettingsStyle.accent,
            ),
            suffixIcon: IconButton(
              tooltip: _obscure ? '비밀번호 보기' : '비밀번호 숨기기',
              onPressed: () => setState(() => _obscure = !_obscure),
              icon: Icon(
                _obscure
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                size: 20,
                color: AppColors.textHint,
              ),
            ),
          ),
        ),
        if (hasError) ...[
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(left: 6),
            child: Text(errorText, style: SettingsStyle.errorText),
          ),
        ],
      ],
    );
  }
}
