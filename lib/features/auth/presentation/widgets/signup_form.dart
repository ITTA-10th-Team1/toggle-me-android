import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/widgets/app_notice.dart';
import '../../data/email_format.dart';
import '../../data/models/auth_error_code.dart';
import '../../data/models/signup_request.dart';
import '../../data/signup_service.dart';
import 'primary_button.dart';
import 'signup_fields.dart';
import 'signup_style.dart';

/// 회원가입 입력 화면: 닉네임, 아이디, 비밀번호, 이메일 인증 (피그마 '회원가입 (한 화면)')
/// - 닉네임, 아이디 중복확인, 비밀번호 일치, 이메일 인증을 모두 마치면 [가입 완료하기]가 켜져요.
/// - 누르면 [onSubmit]으로 입력값을 넘기고, 끝날 때까지 로딩을 보여줘요.
class SignupForm extends StatefulWidget {
  const SignupForm({super.key, required this.service, required this.onSubmit});

  final SignupService service;
  final Future<void> Function(SignupRequest request) onSubmit;

  /// 인증번호 입력 제한 시간 (서버 유효시간과 같은 10분. 시안의 03:00은 예시로 봐요)
  static const codeTimeLimit = Duration(minutes: 10);

  @override
  State<SignupForm> createState() => _SignupFormState();
}

class _SignupFormState extends State<SignupForm> {
  /// 닉네임: 한글, 영문, 숫자 2~10자
  static final _nicknamePattern = RegExp(r'^[가-힣a-zA-Z0-9]{2,10}$');

  /// 입력 중에는 한글 자음·모음(ㄱ, ㅏ)도 잠깐 생겨서 함께 허용해요.
  static final _nicknameChars = RegExp(r'[가-힣ㄱ-ㅎㅏ-ㅣa-zA-Z0-9]');

  /// 아이디: 영문 소문자, 숫자 4~12자
  static final _idPattern = RegExp(r'^[a-z0-9]{4,12}$');

  /// 비밀번호: 영문·숫자·특수문자를 모두 포함한 8~16자 (공백 불가)
  static final _passwordPattern = RegExp(
    r'^(?=.*[A-Za-z])(?=.*\d)(?=.*[^A-Za-z0-9])\S{8,16}$',
  );

  static const emailFormatError = '알맞은 이메일 형식이 아니에요.';

  final _nicknameController = TextEditingController();
  final _idController = TextEditingController();
  final _passwordController = TextEditingController();
  final _passwordConfirmController = TextEditingController();
  final _emailController = TextEditingController();
  final _codeController = TextEditingController();

  // 엔터를 누르면 다음 칸으로 옮겨 가려고 칸마다 포커스를 따로 둬요.
  final _idFocus = FocusNode();
  final _passwordFocus = FocusNode();
  final _passwordConfirmFocus = FocusNode();
  final _emailFocus = FocusNode();
  final _codeFocus = FocusNode();

  /// 이메일 칸을 한 번 벗어났거나 엔터를 눌렀는지. 그 뒤부터 형식 오류를 보여줘요.
  bool _emailTouched = false;

  /// 직전 인증번호 (6자리가 막 채워졌는지 알아보려고)
  String _lastCode = '';

  // 아이디 중복확인
  bool _checkingId = false;

  /// 중복확인한 아이디. 아이디를 고치면 다시 확인해야 해요.
  String? _checkedId;
  LoginIdCheck? _idCheck; // null = 아직 확인 안 함

  // 이메일 인증
  bool _sendingCode = false;
  bool _verifying = false;

  /// 인증에 성공하면 받는 가입용 토큰. 있으면 인증 완료예요.
  String? _verificationToken;

  /// 인증번호를 보낸 이메일. 이메일을 고치면 인증을 처음부터 다시 해요.
  String? _sentEmail;
  Timer? _timer;
  Duration _remaining = Duration.zero;

  /// 인증 결과 안내 (null이면 기본 안내 문구)
  String? _emailMessage;
  Color? _emailMessageColor;

  bool _submitting = false;

  String get _nickname => _nicknameController.text;
  String get _id => _idController.text;
  String get _password => _passwordController.text;
  String get _email => _emailController.text.trim();

  bool get _nicknameValid => _nicknamePattern.hasMatch(_nickname);
  bool get _idValid => _idPattern.hasMatch(_id);
  bool get _passwordValid => _passwordPattern.hasMatch(_password);
  bool get _passwordMatches => _passwordConfirmController.text == _password;
  bool get _emailValid => EmailFormat.isValid(_email);

  /// 이메일 형식 오류를 보여줄지.
  /// `me@gmail.con`처럼 모양은 다 갖췄는데 틀리면 바로, 아직 입력 중이면 칸을 벗어난 뒤에 보여줘요.
  bool get _showEmailFormatError =>
      _email.isNotEmpty &&
      !_emailValid &&
      !_emailVerified &&
      (EmailFormat.hasShape(_email) || _emailTouched);
  bool get _codeSent => _sentEmail != null;
  bool get _timeLeft => _remaining > Duration.zero;
  bool get _emailVerified => _verificationToken != null;

  /// 이메일 인증 요청·확인 응답을 기다리는 중
  bool get _waitingEmail => _sendingCode || _verifying;

  /// 중복확인을 통과했는지
  bool get _idChecked => _idCheck == LoginIdCheck.available;

  bool get _canRequestCode => _emailValid && !_emailVerified && !_waitingEmail;

  bool get _canVerify =>
      _codeSent &&
      !_emailVerified &&
      !_verifying &&
      _timeLeft &&
      _codeController.text.length == 6;

  bool get _canSubmit =>
      _nicknameValid &&
      _idChecked &&
      _passwordValid &&
      _passwordMatches &&
      _emailVerified &&
      !_submitting;

  @override
  void initState() {
    super.initState();
    _idController.addListener(_onIdChanged);
    _emailController.addListener(_onEmailChanged);
    _codeController.addListener(_onCodeChanged);
    // 나머지 칸은 입력할 때마다 다시 그려서 버튼·안내 색을 갱신해요.
    for (final c in [
      _nicknameController,
      _passwordController,
      _passwordConfirmController,
    ]) {
      c.addListener(_refresh);
    }
    // 비밀번호 칸을 벗어나면 못 맞춘 조건을 빨간색으로 바꿔요.
    _passwordFocus.addListener(_refresh);
    _emailFocus.addListener(() {
      if (!_emailFocus.hasFocus && _email.isNotEmpty) {
        setState(() => _emailTouched = true);
      }
    });
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    _timer?.cancel();
    for (final c in [
      _nicknameController,
      _idController,
      _passwordController,
      _passwordConfirmController,
      _emailController,
      _codeController,
    ]) {
      c.dispose();
    }
    for (final f in [
      _idFocus,
      _passwordFocus,
      _passwordConfirmFocus,
      _emailFocus,
      _codeFocus,
    ]) {
      f.dispose();
    }
    super.dispose();
  }

  // ───────── 아이디 ─────────

  void _onIdChanged() {
    setState(() {
      if (_id != _checkedId) {
        _checkedId = null;
        _idCheck = null;
      }
    });
  }

  Future<void> _checkId() async {
    final id = _id;
    setState(() => _checkingId = true);
    try {
      final result = await widget.service.checkLoginId(id);
      if (!mounted || id != _id) return; // 기다리는 동안 아이디를 고쳤으면 무시
      setState(() {
        _checkedId = id;
        _idCheck = result;
      });
    } catch (e) {
      _showError(e);
    } finally {
      if (mounted) setState(() => _checkingId = false);
    }
  }

  // ───────── 이메일 인증 ─────────

  void _onEmailChanged() {
    setState(() {
      if (_codeSent && _email != _sentEmail) _resetEmailVerification();
    });
  }

  void _resetEmailVerification() {
    _timer?.cancel();
    _sentEmail = null;
    _verificationToken = null;
    _remaining = Duration.zero;
    _emailMessage = null;
    _codeController.clear();
  }

  Future<void> _requestCode() async {
    final email = _email;
    setState(() => _sendingCode = true);
    try {
      await widget.service.requestEmailCode(email);
      // 아래 _isStale과 같은 확인이지만, 바로 아래에서 context를 쓰려면
      // mounted를 여기서 직접 확인해야 분석기가 안전하다고 알아봐요.
      if (!mounted || _isStale(email)) return;
      setState(() {
        _sentEmail = email;
        _emailMessage = null;
        _codeController.clear();
        _startTimer();
      });
      showAppNotice(context, '인증번호를 보냈어요.');
      // 인증번호 칸은 다시 그려진 뒤에 켜져서, 그다음에 옮겨 가요.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _codeFocus.requestFocus();
      });
    } on AuthException catch (e) {
      if (_isStale(email)) return;
      // 이미 가입된 이메일, 너무 자주 요청함 등은 이메일 칸 아래에 서버 문장을 보여줘요.
      if (_isServerError(e)) {
        setState(() => _setEmailMessage(e.message, SignupStyle.error));
      } else {
        _showError(e);
      }
    } catch (e) {
      if (_isStale(email)) return;
      _showError(e);
    } finally {
      if (mounted) setState(() => _sendingCode = false);
    }
  }

  /// 응답을 기다리는 동안 화면을 나갔거나 이메일을 고쳤으면 true.
  /// 그때 온 응답은 지금 화면과 맞지 않아서 무시해요. (PR #46 리뷰)
  bool _isStale(String requestedEmail) => !mounted || _email != requestedEmail;

  void _startTimer() {
    _timer?.cancel();
    _remaining = SignupForm.codeTimeLimit;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        _remaining -= const Duration(seconds: 1);
        if (!_timeLeft) {
          timer.cancel();
          _emailMessage = '인증 시간이 지났어요. 다시 요청해 주세요.';
          _emailMessageColor = SignupStyle.error;
        }
      });
    });
  }

  /// 인증번호가 새 6자리로 바뀌면(입력·붙여넣기) [확인]을 누르지 않아도 바로 확인해요.
  /// 틀린 6자리 위에 다른 6자리를 붙여넣어도 한 번 확인해요. (PR #14 리뷰)
  /// 글자는 그대로고 커서만 움직였을 때는 다시 확인하지 않아요.
  void _onCodeChanged() {
    final code = _codeController.text;
    final newFullCode = code.length == 6 && code != _lastCode;
    _lastCode = code;
    setState(() {});
    if (newFullCode && _canVerify) _verifyCode();
  }

  /// [붙여넣기] 버튼: 복사해 둔 글에서 인증번호 6자리를 찾아 넣어요.
  /// (UT 피드백: 인증번호 붙여넣기가 안 됨, 아이폰·안드로이드 모두)
  Future<void> _pasteCode() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final code = VerificationCodeFormatter.extractCode(data?.text ?? '');
    if (code == null) {
      showAppNotice(context, '복사한 내용에 인증번호 6자리가 없어요.');
      return;
    }
    _codeController.text = code; // 6자리가 채워져서 바로 확인해요.
  }

  Future<void> _verifyCode() async {
    FocusScope.of(context).unfocus();
    final email = _sentEmail!;
    setState(() => _verifying = true);
    try {
      final token = await widget.service.verifyEmailCode(
        email: email,
        code: _codeController.text,
      );
      if (_isStale(email)) return;
      setState(() {
        _verificationToken = token;
        _timer?.cancel();
        _setEmailMessage('이메일 인증이 완료됐어요.', SignupStyle.success);
      });
    } on AuthException catch (e) {
      if (_isStale(email)) return;
      // 번호 틀림, 만료, 5번 틀림 등은 서버 문장을 그대로 보여줘요.
      if (_isServerError(e)) {
        setState(() => _setEmailMessage(e.message, SignupStyle.error));
      } else {
        _showError(e);
      }
    } catch (e) {
      if (_isStale(email)) return;
      _showError(e);
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  // ───────── 가입 ─────────

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _submitting = true);
    try {
      await widget.onSubmit(
        SignupRequest(
          nickname: _nickname,
          loginId: _id,
          password: _password,
          email: _sentEmail!,
          emailVerificationToken: _verificationToken!,
        ),
      );
    } on AuthException catch (e) {
      _onSignupFailed(e);
    } catch (e) {
      _showError(e);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  /// 가입 실패: 어느 칸 문제인지에 따라 그 칸 아래에 안내해요.
  void _onSignupFailed(AuthException e) {
    if (!mounted) return;
    switch (e.code) {
      case AuthErrorCode.loginIdAlreadyExists:
        // 중복확인한 뒤에 다른 사람이 먼저 그 아이디로 가입한 경우예요.
        setState(() {
          _checkedId = _id;
          _idCheck = LoginIdCheck.taken;
        });
      case AuthErrorCode.emailAlreadyExists:
        setState(() {
          _resetEmailVerification();
          _setEmailMessage(e.message, SignupStyle.error);
        });
      case AuthErrorCode.emailVerificationRequired:
        // 토큰 만료(30분) 등: 이메일 인증을 처음부터 다시 해요.
        setState(() {
          _resetEmailVerification();
          _setEmailMessage('이메일 인증을 다시 진행해 주세요.', SignupStyle.error);
        });
      default:
        _showError(e);
    }
  }

  void _setEmailMessage(String message, Color color) {
    _emailMessage = message;
    _emailMessageColor = color;
  }

  /// 서버가 이유를 알려준 오류인지 (네트워크 끊김·알 수 없는 오류가 아님)
  bool _isServerError(AuthException e) => !const {
    AuthErrorCode.networkError,
    AuthErrorCode.apiBaseUrlMissing,
    AuthErrorCode.unknown,
  }.contains(e.code);

  /// 화면 아래 안내(스낵바)로 오류를 보여줘요.
  void _showError(Object error) {
    if (!mounted) return;
    final message =
        error is AuthException && error.code != AuthErrorCode.unknown
        ? error
              .message // 서버 문장, '네트워크 연결을 확인해 주세요.' 등
        : '잠시 후 다시 시도해 주세요.';
    showAppNotice(context, message);
  }

  // ───────── 화면 ─────────

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              SignupStyle.screenPadding,
              SignupStyle.barToLabel,
              SignupStyle.screenPadding,
              24,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ..._buildNicknameSection(),
                const SizedBox(height: SignupStyle.sectionGap),
                ..._buildIdSection(),
                const SizedBox(height: SignupStyle.sectionGap),
                ..._buildPasswordSection(),
                const SizedBox(height: SignupStyle.sectionGap),
                ..._buildEmailSection(),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            SignupStyle.screenPadding,
            0,
            SignupStyle.screenPadding,
            16,
          ),
          child: PrimaryButton(
            text: '가입 완료하기',
            isLoading: _submitting,
            onPressed: _canSubmit ? _submit : null,
          ),
        ),
      ],
    );
  }

  List<Widget> _buildNicknameSection() {
    final showError = _nickname.isNotEmpty && !_nicknameValid;

    return [
      const SignupLabel('닉네임'),
      const SizedBox(height: SignupStyle.labelToField),
      SignupTextField(
        controller: _nicknameController,
        hintText: '닉네임을 입력해주세요',
        textInputAction: TextInputAction.next,
        onSubmitted: (_) => _idFocus.requestFocus(),
        inputFormatters: [
          FilteringTextInputFormatter.allow(_nicknameChars),
          LengthLimitingTextInputFormatter(10),
        ],
      ),
      const SizedBox(height: SignupStyle.fieldToHelper),
      SignupHelper(
        '한글, 영문, 숫자 2~10자',
        color: showError ? SignupStyle.error : null,
      ),
    ];
  }

  List<Widget> _buildIdSection() {
    final (String text, Color? color) = switch (_idCheck) {
      LoginIdCheck.available => ('사용할 수 있는 아이디예요.', SignupStyle.success),
      LoginIdCheck.taken => ('이미 사용 중인 아이디예요.', SignupStyle.error),
      null => (
        '영문 소문자, 숫자 조합 4~12자',
        _id.isNotEmpty && !_idValid ? SignupStyle.error : null,
      ),
    };

    return [
      const SignupLabel('아이디'),
      const SizedBox(height: SignupStyle.labelToField),
      SignupTextField(
        controller: _idController,
        focusNode: _idFocus,
        hintText: '아이디 입력',
        textInputAction: TextInputAction.next,
        onSubmitted: (_) {
          // 엔터를 누르면 중복확인도 해 주고 비밀번호 칸으로 넘어가요.
          if (_idValid && _idCheck == null && !_checkingId) _checkId();
          _passwordFocus.requestFocus();
        },
        // 영문 소문자, 숫자만 입력돼요. (로그인 화면과 같은 규칙)
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[a-z0-9]')),
          LengthLimitingTextInputFormatter(12),
        ],
        trailing: SignupInlineButton(
          label: '중복확인',
          isLoading: _checkingId,
          onPressed: _idValid && _idCheck == null ? _checkId : null,
        ),
      ),
      const SizedBox(height: SignupStyle.fieldToHelper),
      SignupHelper(text, color: color),
    ];
  }

  List<Widget> _buildPasswordSection() {
    final confirm = _passwordConfirmController.text;
    final showMismatch = confirm.isNotEmpty && !_passwordMatches;

    return [
      const SignupLabel('비밀번호'),
      const SizedBox(height: SignupStyle.labelToField),
      SignupTextField(
        controller: _passwordController,
        focusNode: _passwordFocus,
        hintText: '비밀번호 입력',
        isPassword: true,
        textInputAction: TextInputAction.next,
        onSubmitted: (_) => _passwordConfirmFocus.requestFocus(),
        inputFormatters: [
          FilteringTextInputFormatter.deny(RegExp(r'\s')),
          LengthLimitingTextInputFormatter(16),
        ],
      ),
      const SizedBox(height: SignupStyle.fieldToHelper),
      // 처음에는 시안의 안내 문구, 입력을 시작하면 조건 체크 표시 (UT 피드백)
      if (_password.isEmpty)
        const SignupHelper('영문, 숫자, 특수문자 포함 8~16자')
      else
        SignupChecklist(
          items: [
            ('영문', RegExp(r'[A-Za-z]').hasMatch(_password)),
            ('숫자', RegExp(r'\d').hasMatch(_password)),
            ('특수문자', RegExp(r'[^A-Za-z0-9\s]').hasMatch(_password)),
            ('8~16자', _password.length >= 8 && _password.length <= 16),
          ],
          // 입력하는 동안은 회색, 칸을 벗어났는데 못 맞춘 조건은 빨간색
          showUnmetAsError: !_passwordFocus.hasFocus,
        ),
      const SizedBox(height: SignupStyle.helperToField),
      SignupTextField(
        controller: _passwordConfirmController,
        focusNode: _passwordConfirmFocus,
        hintText: '비밀번호 확인',
        isPassword: true,
        textInputAction: TextInputAction.next,
        onSubmitted: (_) => _emailFocus.requestFocus(),
        inputFormatters: [
          FilteringTextInputFormatter.deny(RegExp(r'\s')),
          LengthLimitingTextInputFormatter(16),
        ],
      ),
      if (showMismatch) ...[
        const SizedBox(height: SignupStyle.fieldToHelper),
        const SignupHelper('비밀번호가 일치하지 않아요.', color: SignupStyle.error),
      ],
    ];
  }

  List<Widget> _buildEmailSection() {
    final canPaste = _codeSent && !_emailVerified && !_verifying;

    return [
      const SignupLabel('이메일 인증'),
      const SizedBox(height: SignupStyle.labelToField),
      SignupTextField(
        controller: _emailController,
        focusNode: _emailFocus,
        hintText: '이메일 주소 입력',
        // 인증요청·확인을 기다리는 동안에는 주소를 못 바꾸게 잠가요.
        enabled: !_emailVerified && !_waitingEmail,
        keyboardType: TextInputType.emailAddress,
        textInputAction: TextInputAction.done,
        inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'\s'))],
        // 엔터를 누르면 인증요청까지 해요. 형식이 틀리면 안내만 보여줘요.
        onSubmitted: (_) {
          setState(() => _emailTouched = true);
          if (_canRequestCode && !_codeSent) _requestCode();
        },
        trailing: SignupInlineButton(
          label: _codeSent && !_emailVerified ? '재요청' : '인증요청',
          isLoading: _sendingCode,
          onPressed: _canRequestCode ? _requestCode : null,
        ),
      ),
      if (_showEmailFormatError) ...[
        const SizedBox(height: SignupStyle.fieldToHelper),
        const SignupHelper(emailFormatError, color: SignupStyle.error),
      ],
      const SizedBox(height: SignupStyle.fieldToField),
      SignupTextField(
        controller: _codeController,
        focusNode: _codeFocus,
        hintText: '인증번호 6자리',
        enabled: _codeSent && !_emailVerified && !_verifying,
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) {
          if (_canVerify) _verifyCode();
        },
        // 휴대폰이 메일·문자의 인증번호를 키보드 위에 추천해 줘요.
        autofillHints: const [AutofillHints.oneTimeCode],
        inputFormatters: [VerificationCodeFormatter()],
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_codeSent && !_emailVerified) ...[
              Text(_formatRemaining(), style: SignupStyle.timerText),
              const SizedBox(width: 18),
            ],
            SignupInlineButton(
              label: '확인',
              filled: true,
              isLoading: _verifying,
              onPressed: _canVerify ? _verifyCode : null,
            ),
          ],
        ),
      ),
      const SizedBox(height: SignupStyle.fieldToHelper),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: SignupHelper(
              _emailMessage ?? '이메일로 발송된 인증번호를 입력해주세요.',
              color: _emailMessage == null ? null : _emailMessageColor,
            ),
          ),
          if (canPaste)
            TextButton.icon(
              onPressed: _pasteCode,
              icon: const Icon(Icons.content_paste, size: 16),
              label: const Text('붙여넣기'),
              style: TextButton.styleFrom(
                foregroundColor: SignupStyle.grayText,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                textStyle: SignupStyle.helper,
              ),
            ),
        ],
      ),
    ];
  }

  /// 남은 시간 '02:59' 형식
  String _formatRemaining() {
    final minutes = _remaining.inMinutes.toString().padLeft(2, '0');
    final seconds = (_remaining.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}

/// 인증번호 칸 입력 규칙: 숫자만, 6자리까지.
/// 메일 문장을 통째로 붙여넣어도("인증번호 [123456] 10분 안에 입력")
/// 그 안의 6자리 숫자만 골라 넣어요.
class VerificationCodeFormatter extends TextInputFormatter {
  /// 앞뒤에 다른 숫자가 붙지 않은 6자리 숫자
  static final _sixDigits = RegExp(r'(?<!\d)\d{6}(?!\d)');

  /// 글에서 인증번호 6자리를 찾아요. 못 찾으면 null.
  /// "123 456"처럼 띄어 쓴 번호도 숫자만 모아서 6자리면 인정해요.
  static String? extractCode(String text) {
    final match = _sixDigits.firstMatch(text);
    if (match != null) return match.group(0);
    final digits = text.replaceAll(RegExp(r'\D'), '');
    return digits.length == 6 ? digits : null;
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final raw = newValue.text;
    // 한 번에 두 글자 넘게 들어오면 붙여넣기로 봐요.
    final pasted = raw.length - oldValue.text.length > 1;
    var code = pasted ? extractCode(raw) : null;
    code ??= raw.replaceAll(RegExp(r'\D'), '');
    if (code.length > 6) code = code.substring(0, 6);
    if (code == raw) return newValue; // 바뀐 게 없으면 커서도 그대로
    return TextEditingValue(
      text: code,
      selection: TextSelection.collapsed(offset: code.length),
    );
  }
}
