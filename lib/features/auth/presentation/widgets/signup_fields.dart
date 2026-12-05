import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../app/theme/app_colors.dart';
import 'signup_style.dart';

/// 회원가입 화면에서 쓰는 작은 부품들 (이슈 #44)
/// 제목, 설명 문구, 입력칸, 입력칸 안 버튼, 성별 선택 버튼

/// 제목 + 필수 표시(*). 입력칸 글자와 같은 위치에서 시작해요.
class SignupLabel extends StatelessWidget {
  const SignupLabel(this.text, {super.key, this.isRequired = true});

  final String text;
  final bool isRequired;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: SignupStyle.textInset),
      child: Text.rich(
        TextSpan(
          text: text,
          children: [
            if (isRequired)
              const TextSpan(
                text: ' *',
                style: TextStyle(color: SignupStyle.required),
              ),
          ],
        ),
        style: SignupStyle.label,
      ),
    );
  }
}

/// 입력칸 아래 설명 문구. 잘못 입력하면 색만 바꿔서 같은 자리에 보여줘요.
class SignupHelper extends StatelessWidget {
  const SignupHelper(this.text, {super.key, this.color});

  final String text;

  /// null이면 기본 회색
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: SignupStyle.textInset),
      child: Text(text, style: SignupStyle.helper.copyWith(color: color)),
    );
  }
}

/// 회원가입 입력칸: 높이 53, 양옆이 둥근 회색 칸
/// - [isPassword]: 글자를 가리고 오른쪽에 보이기/숨기기 눈 아이콘
/// - [trailing]: 오른쪽 끝에 붙는 버튼 (중복확인, 인증요청, 타이머+확인)
class SignupTextField extends StatefulWidget {
  const SignupTextField({
    super.key,
    required this.controller,
    required this.hintText,
    this.isPassword = false,
    this.enabled = true,
    this.keyboardType,
    this.textInputAction,
    this.inputFormatters,
    this.trailing,
    this.focusNode,
    this.onSubmitted,
    this.autofillHints,
  });

  final TextEditingController controller;
  final String hintText;
  final bool isPassword;
  final bool enabled;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final List<TextInputFormatter>? inputFormatters;
  final Widget? trailing;
  final FocusNode? focusNode;

  /// 키보드의 엔터(다음·완료)를 눌렀을 때 할 일.
  /// 있으면 기본 동작(다음 칸 자동 이동) 대신 이것만 해요.
  /// 기본 동작은 눈 아이콘·중복확인 같은 버튼으로도 넘어가서, 칸을 직접 지정해요.
  final ValueChanged<String>? onSubmitted;

  /// 휴대폰 자동 채우기 힌트 (예: 인증번호 자동 입력)
  final Iterable<String>? autofillHints;

  @override
  State<SignupTextField> createState() => _SignupTextFieldState();
}

class _SignupTextFieldState extends State<SignupTextField> {
  bool _obscure = true; // 처음에는 비밀번호를 가려요.

  static const _iconSize = 20.0;

  @override
  Widget build(BuildContext context) {
    final hasEnd = widget.isPassword || widget.trailing != null;

    return Container(
      height: SignupStyle.controlHeight,
      decoration: BoxDecoration(
        color: SignupStyle.fieldBackground,
        borderRadius: BorderRadius.circular(SignupStyle.controlHeight / 2),
      ),
      child: Row(
        children: [
          const SizedBox(width: SignupStyle.textInset),
          Expanded(
            child: TextField(
              controller: widget.controller,
              focusNode: widget.focusNode,
              enabled: widget.enabled,
              onSubmitted: widget.onSubmitted,
              // onSubmitted가 있으면 기본 동작(다음 포커스로 이동)을 끄고 그것만 실행해요.
              onEditingComplete: widget.onSubmitted == null ? null : () {},
              autofillHints: widget.autofillHints,
              obscureText: widget.isPassword && _obscure,
              keyboardType: widget.keyboardType,
              textInputAction: widget.textInputAction,
              inputFormatters: widget.inputFormatters,
              autocorrect: false,
              enableSuggestions: false,
              // 줄 높이를 고정해서 글꼴이 달라도 칸 높이가 53으로 같아요.
              strutStyle: const StrutStyle(
                fontSize: 18,
                height: 22 / 18,
                forceStrutHeight: true,
              ),
              style: SignupStyle.fieldText.copyWith(
                color: widget.enabled ? null : SignupStyle.grayText,
              ),
              decoration: InputDecoration.collapsed(
                hintText: widget.hintText,
                hintStyle: SignupStyle.fieldHint,
              ),
            ),
          ),
          if (widget.isPassword)
            // 눈 아이콘 오른쪽 끝이 칸 끝에서 24가 되게 맞춰요.
            // (버튼 누르는 영역은 48이라 아이콘 바깥 14만큼 여유가 있어요.)
            Padding(
              padding: EdgeInsets.only(
                right: widget.trailing == null ? SignupStyle.textInset - 14 : 0,
              ),
              child: IconButton(
                tooltip: _obscure ? '비밀번호 보기' : '비밀번호 숨기기',
                icon: Icon(
                  _obscure
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  color: SignupStyle.grayText,
                  size: _iconSize,
                ),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
          if (widget.trailing != null) widget.trailing!,
          if (!hasEnd) const SizedBox(width: SignupStyle.textInset),
        ],
      ),
    );
  }
}

/// 입력칸 오른쪽 끝에 붙는 버튼 (중복확인, 인증요청, 확인)
/// - 기본: 흰 바탕 + 검정 테두리
/// - [filled]: 검정 바탕 + 흰 글자 (인증번호 확인)
class SignupInlineButton extends StatelessWidget {
  const SignupInlineButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.filled = false,
    this.isLoading = false,
  });

  final String label;

  /// null이면 비활성화 (흐리게, 안 눌림)
  final VoidCallback? onPressed;
  final bool filled;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !isLoading;
    final background = filled ? AppColors.authBlack : AppColors.white;
    final foreground = filled ? AppColors.white : AppColors.authBlack;

    return SizedBox(
      height: SignupStyle.controlHeight,
      child: OutlinedButton(
        onPressed: enabled ? onPressed : null,
        style: OutlinedButton.styleFrom(
          backgroundColor: background,
          foregroundColor: foreground,
          disabledBackgroundColor: background,
          disabledForegroundColor: foreground.withValues(alpha: 0.35),
          side: BorderSide(
            color: filled
                ? AppColors.authBlack
                : AppColors.authBlack.withValues(alpha: enabled ? 1 : 0.35),
          ),
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          minimumSize: const Size(0, SignupStyle.controlHeight),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          textStyle: SignupStyle.inlineButton,
        ),
        child: isLoading
            ? SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: foreground,
                ),
              )
            : Text(label),
      ),
    );
  }
}

/// 성별 같은 선택 버튼 (높이 53, 양옆 둥근 모양)
/// - 선택 안 함: 회색 바탕, 회색 글자
/// - 선택함: 흰 바탕, 검정 테두리, 검정 글자 (피그마 '선택했을 때')
class SignupChoiceButton extends StatelessWidget {
  const SignupChoiceButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? AppColors.white : SignupStyle.fieldBackground,
        shape: StadiumBorder(
          side: selected
              ? const BorderSide(color: AppColors.authBlack)
              : BorderSide.none,
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: SizedBox(
            height: SignupStyle.controlHeight,
            child: Center(
              child: Text(
                label,
                style: SignupStyle.choice.copyWith(
                  color: selected ? AppColors.textPrimary : null,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 입력 조건 체크리스트 (UT 피드백: 비밀번호 조건이 바로 안 보임)
/// 조건마다 ✓ 표시가 붙고, 입력할 때마다 하나씩 초록색으로 바뀌어요.
/// - 만족: 초록
/// - 입력했는데 아직 못 맞춤: 빨강 ([showUnmetAsError]가 true일 때)
/// - 아직 입력 전: 회색
class SignupChecklist extends StatelessWidget {
  const SignupChecklist({
    super.key,
    required this.items,
    this.showUnmetAsError = false,
  });

  /// (조건 이름, 만족했는지)
  final List<(String, bool)> items;
  final bool showUnmetAsError;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: SignupStyle.textInset),
      child: Wrap(
        spacing: 12,
        runSpacing: 4,
        children: [
          for (final (label, met) in items)
            Row(
              key: ValueKey('rule_$label'),
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.check, size: 14, color: _color(met)),
                const SizedBox(width: 2),
                Text(
                  label,
                  style: SignupStyle.helper.copyWith(color: _color(met)),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Color _color(bool met) => met
      ? SignupStyle.success
      : showUnmetAsError
      ? SignupStyle.error
      : SignupStyle.grayText;
}
