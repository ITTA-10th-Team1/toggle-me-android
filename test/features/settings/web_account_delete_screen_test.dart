import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toggle_me/features/auth/data/models/auth_error_code.dart';
import 'package:toggle_me/features/auth/presentation/widgets/primary_button.dart';
import 'package:toggle_me/features/settings/data/google_id_token_source.dart';
import 'package:toggle_me/features/settings/data/web_account_delete_service.dart';
import 'package:toggle_me/features/settings/presentation/web_account_delete_screen.dart';

void main() {
  late _FakeService service;
  late _FakeGoogle google;

  setUp(() {
    service = _FakeService();
    google = _FakeGoogle();
  });

  Future<void> pumpScreen(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: WebAccountDeleteScreen(service: service, google: google),
      ),
    );
    await tester.pump();
  }

  Finder deleteButton() => find.byType(PrimaryButton);

  Future<void> fillAndSubmit(
    WidgetTester tester, {
    String pw = 'pw1234!',
  }) async {
    await tester.enterText(find.byType(TextField).at(0), 'toggle01');
    await tester.enterText(find.byType(TextField).at(1), pw);
    await tester.pump();
    await tester.tap(deleteButton());
    await tester.pumpAndSettle();
  }

  /// 확인 팝업의 [탈퇴하기]: 화면 버튼과 이름이 같아서 팝업 안에서 찾아요.
  Finder dialogConfirm() =>
      find.descendant(of: find.byType(Dialog), matching: find.text('탈퇴하기'));

  testWidgets('아이디·비밀번호를 모두 입력해야 탈퇴하기가 켜져요', (tester) async {
    await pumpScreen(tester);
    expect(tester.widget<PrimaryButton>(deleteButton()).onPressed, isNull);

    await tester.enterText(find.byType(TextField).at(0), 'toggle 01!');
    await tester.enterText(find.byType(TextField).at(1), 'pw');
    await tester.pump();

    expect(find.text('toggle01'), findsOneWidget); // 소문자·숫자만 남아요
    expect(tester.widget<PrimaryButton>(deleteButton()).onPressed, isNotNull);
  });

  testWidgets('확인 팝업에서 취소하면 탈퇴하지 않아요', (tester) async {
    await pumpScreen(tester);
    await fillAndSubmit(tester);

    expect(find.text('정말 탈퇴할까요?'), findsOneWidget);
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();

    expect(service.calls, isEmpty);
    expect(find.text('정말 탈퇴할까요?'), findsNothing);
  });

  testWidgets('확인하면 탈퇴하고 완료 문구를 보여줘요', (tester) async {
    await pumpScreen(tester);
    await fillAndSubmit(tester);
    await tester.tap(dialogConfirm());
    await tester.pumpAndSettle();

    expect(service.calls, ['password toggle01 pw1234!']);
    expect(find.textContaining('탈퇴했어요.'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('비밀번호가 틀리면 아이디는 남기고 비밀번호만 지워요', (tester) async {
    service.error = const AuthException(
      AuthErrorCode.credentialsInvalid,
      '아이디 또는 비밀번호가 올바르지 않습니다.',
    );
    await pumpScreen(tester);
    await fillAndSubmit(tester);
    await tester.tap(dialogConfirm());
    await tester.pumpAndSettle();

    expect(find.text('아이디 또는 비밀번호가 올바르지 않습니다.'), findsOneWidget);
    expect(find.text('toggle01'), findsOneWidget);
    expect(find.text('pw1234!'), findsNothing);
    expect(find.textContaining('탈퇴했어요.'), findsNothing);
  });

  testWidgets('카카오 버튼은 앱에서 탈퇴하도록 안내해요', (tester) async {
    await pumpScreen(tester);
    await tester.tap(find.bySemanticsLabel('카카오 로그인'));
    await tester.pump();

    expect(find.textContaining('카카오 계정은 토글미 앱의'), findsOneWidget);
  });

  testWidgets('구글 설정이 없으면 일반 버튼과 앱 탈퇴 안내를 보여줘요', (tester) async {
    await pumpScreen(tester);
    await tester.tap(find.bySemanticsLabel('구글 로그인'));
    await tester.pump();

    expect(find.textContaining('구글 계정은 토글미 앱의'), findsOneWidget);
  });

  testWidgets('구글 본인 확인을 하면 확인 팝업 뒤 그 토큰으로 탈퇴해요', (tester) async {
    google.available = true;
    await pumpScreen(tester);
    expect(find.byKey(_FakeGoogle.buttonKey), findsOneWidget);

    google.tokens.add('google-id-token');
    await tester.pumpAndSettle();
    await tester.tap(dialogConfirm());
    await tester.pumpAndSettle();

    expect(service.calls, ['google google-id-token']);
    expect(find.textContaining('탈퇴했어요.'), findsOneWidget);
  });
}

class _FakeService implements WebAccountDeleteService {
  final calls = <String>[];
  Object? error;

  @override
  Future<void> deleteWithPassword({
    required String loginId,
    required String password,
  }) async {
    if (error case final e?) throw e;
    calls.add('password $loginId $password');
  }

  @override
  Future<void> deleteWithGoogle(String idToken) async {
    if (error case final e?) throw e;
    calls.add('google $idToken');
  }
}

class _FakeGoogle implements GoogleIdTokenSource {
  static const buttonKey = Key('google-web-button');

  bool available = false;
  final tokens = StreamController<String>.broadcast();

  @override
  bool get isAvailable => available;

  @override
  Future<void> initialize() async {}

  @override
  Stream<String> get idTokens => tokens.stream;

  @override
  Widget buildButton() => const SizedBox(key: buttonKey, width: 40, height: 40);
}
