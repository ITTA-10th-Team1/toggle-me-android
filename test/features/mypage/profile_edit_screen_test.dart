import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:toggle_me/app/router/app_routes.dart';
import 'package:toggle_me/features/mypage/data/models/my_profile.dart';
import 'package:toggle_me/features/mypage/data/profile_edit_service.dart';
import 'package:toggle_me/features/mypage/presentation/profile_edit_screen.dart';

import 'fake_profile_edit_service.dart';

/// 1x1 투명 PNG (앨범에서 고른 사진 대신)
final _photo = Uint8List.fromList(
  base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
  ),
);

/// 서버에 저장돼 있는 프로필 사진 주소 (테스트용)
const _savedUrl = 'https://example.test/profile/saved.jpg';

/// 화면에 [url] 사진이 보이는지 찾아요.
Finder _networkPhoto(String url) => find.byWidgetPredicate(
  (w) =>
      w is Image &&
      w.image is NetworkImage &&
      (w.image as NetworkImage).url == url,
);

void main() {
  /// 마이페이지에서 프로필 편집으로 들어온 상태. 돌아갈 때 받은 값을 화면에 보여줘요.
  Future<FakeProfileEditService> openScreen(
    WidgetTester tester, {
    FakeProfileEditService? service,
    MyProfile? initialProfile = const MyProfile(nickname: '토글이'),
    ProfilePhotoPicker? pickPhoto,
  }) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final fake = service ?? FakeProfileEditService();
    Object? result = 'none';
    final router = GoRouter(
      initialLocation: AppRoutes.mypage,
      routes: [
        GoRoute(
          path: AppRoutes.mypage,
          builder: (context, state) => Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => Column(
                children: [
                  Text('MYPAGE $result'),
                  TextButton(
                    onPressed: () async {
                      final value = await context.push<bool>(
                        AppRoutes.mypageProfile,
                      );
                      setState(() => result = value);
                    },
                    child: const Text('OPEN'),
                  ),
                ],
              ),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.mypageProfile,
          builder: (context, state) => ProfileEditScreen(
            initialProfile: initialProfile,
            service: fake,
            pickPhoto: pickPhoto,
          ),
        ),
      ],
    );
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.tap(find.text('OPEN'));
    await tester.pumpAndSettle();
    return fake;
  }

  Finder field() => find.byType(TextField);

  FilledButton saveButton(WidgetTester tester) =>
      tester.widget<FilledButton>(find.byType(FilledButton));

  Future<void> tapSave(WidgetTester tester) async {
    await tester.pump();
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
  }

  group('닉네임', () {
    testWidgets('처음에는 지금 닉네임과 글자 수를 보여주고 저장은 꺼져 있다', (tester) async {
      await openScreen(tester);

      expect(find.text('프로필 편집'), findsOneWidget);
      expect(find.text('토글이'), findsOneWidget);
      expect(find.text('3/10'), findsOneWidget);
      expect(find.text('한글, 영문, 숫자 2~10자'), findsOneWidget);
      expect(saveButton(tester).onPressed, isNull);
    });

    testWidgets('바꾸면 저장이 켜지고, 저장하면 마이페이지로 돌아간다', (tester) async {
      final service = await openScreen(tester);

      await tester.enterText(field(), '토글이네방');
      await tester.pump();
      expect(find.text('5/10'), findsOneWidget);
      expect(saveButton(tester).onPressed, isNotNull);

      await tapSave(tester);

      expect(service.savedNicknames, ['토글이네방']);
      expect(service.savedPhotos, isEmpty);
      // 저장했다고(true) 알려줘서 마이페이지가 다시 불러와요.
      expect(find.text('MYPAGE true'), findsOneWidget);
    });

    testWidgets('원래 닉네임으로 되돌리면 저장이 다시 꺼진다', (tester) async {
      await openScreen(tester);

      await tester.enterText(field(), '토글');
      await tester.pump();
      expect(saveButton(tester).onPressed, isNotNull);

      await tester.enterText(field(), '토글이');
      await tester.pump();
      expect(saveButton(tester).onPressed, isNull);
    });

    testWidgets('규칙에 안 맞으면 저장이 꺼지고, 칸을 벗어나면 안내한다', (tester) async {
      await openScreen(tester);

      await tester.enterText(field(), '토');
      await tester.pump();
      expect(saveButton(tester).onPressed, isNull);
      expect(find.text('한글, 영문, 숫자 2~10자로 입력해 주세요.'), findsNothing);

      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      expect(find.text('한글, 영문, 숫자 2~10자로 입력해 주세요.'), findsOneWidget);
    });

    testWidgets('공백·특수문자는 입력되지 않고 10자까지만 들어간다', (tester) async {
      await openScreen(tester);

      await tester.enterText(field(), '토글 이!');
      await tester.pump();
      expect(find.text('토글이'), findsOneWidget);

      await tester.enterText(field(), 'abcdefghijkl');
      await tester.pump();
      expect(find.text('abcdefghij'), findsOneWidget);
      expect(find.text('10/10'), findsOneWidget);
    });

    testWidgets('서버가 거절하면 그 문구를 보여주고 화면에 남는다', (tester) async {
      final service = FakeProfileEditService()
        ..nicknameError = const ProfileEditException('사용할 수 없는 닉네임이에요.');
      await openScreen(tester, service: service);

      await tester.enterText(field(), '토글러');
      await tapSave(tester);

      expect(find.text('사용할 수 없는 닉네임이에요.'), findsOneWidget);
      expect(find.text('프로필 편집'), findsOneWidget);
      expect(saveButton(tester).onPressed, isNotNull);
    });

    testWidgets('넘겨받은 프로필이 없으면 서버에서 닉네임과 사진을 불러온다', (tester) async {
      await openScreen(
        tester,
        service: FakeProfileEditService(nickname: '서버닉', photoUrl: _savedUrl),
        initialProfile: null,
      );

      expect(find.text('서버닉'), findsOneWidget);
      expect(_networkPhoto(_savedUrl), findsOneWidget);
    });

    testWidgets('불러오지 못하면 다시 시도할 수 있다', (tester) async {
      final service = FakeProfileEditService()
        ..loadError = const ProfileEditException('정보를 불러오지 못했어요.');
      await openScreen(tester, service: service, initialProfile: null);
      expect(find.text('정보를 불러오지 못했어요.'), findsOneWidget);

      service.loadError = null;
      await tester.tap(find.text('다시 시도'));
      await tester.pumpAndSettle();
      expect(find.text('토글이'), findsOneWidget);
    });
  });

  group('프로필 사진', () {
    Future<void> choose(WidgetTester tester, String action) async {
      await tester.tap(find.byTooltip('프로필 사진 변경'));
      await tester.pumpAndSettle();
      expect(find.text('프로필 사진'), findsOneWidget);
      await tester.tap(find.text(action));
      await tester.pumpAndSettle();
    }

    testWidgets('카메라 버튼을 누르면 앨범·기본 이미지 바텀시트가 뜬다', (tester) async {
      await openScreen(tester);

      await tester.tap(find.byTooltip('프로필 사진 변경'));
      await tester.pumpAndSettle();

      expect(find.text('앨범에서 선택'), findsOneWidget);
      expect(find.text('기본 이미지로 변경'), findsOneWidget);
    });

    testWidgets('앨범에서 고르면 사진을 보여주고 저장이 켜진다', (tester) async {
      await openScreen(tester, pickPhoto: () async => _photo);

      await choose(tester, '앨범에서 선택');

      expect(find.byType(Image), findsOneWidget);
      expect(saveButton(tester).onPressed, isNotNull);
    });

    testWidgets('앨범에서 취소하면 아무것도 바뀌지 않는다', (tester) async {
      await openScreen(tester, pickPhoto: () async => null);

      await choose(tester, '앨범에서 선택');

      expect(find.byType(Image), findsNothing);
      expect(saveButton(tester).onPressed, isNull);
    });

    testWidgets('기본 이미지로 바꾸면 고른 사진이 사라진다', (tester) async {
      await openScreen(tester, pickPhoto: () async => _photo);

      await choose(tester, '앨범에서 선택');
      await choose(tester, '기본 이미지로 변경');

      expect(find.byType(Image), findsNothing);
      expect(saveButton(tester).onPressed, isNull);
    });

    testWidgets('앨범에서 고르고 저장하면 사진을 저장하고 마이페이지로 돌아간다', (tester) async {
      final service = await openScreen(tester, pickPhoto: () async => _photo);

      await choose(tester, '앨범에서 선택');
      await tapSave(tester);

      expect(service.savedPhotos, [_photo]);
      expect(service.deleteCount, 0);
      expect(service.savedNicknames, isEmpty);
      expect(find.text('MYPAGE true'), findsOneWidget);
    });

    testWidgets('지금 닉네임이 규칙에 안 맞아도 사진만 바꿔 저장할 수 있다', (tester) async {
      // 지금 규칙(2~10자)보다 긴 닉네임. 서버는 30자까지 받아요.
      const longNickname = '열글자보다훨씬긴예전닉네임';
      final service = await openScreen(
        tester,
        initialProfile: const MyProfile(nickname: longNickname),
        pickPhoto: () async => _photo,
      );
      await tester.pump();

      // 닉네임을 바꾸지 않았으니 오류 안내도 없어요.
      expect(find.textContaining('로 입력해 주세요.'), findsNothing);
      expect(saveButton(tester).onPressed, isNull);

      await choose(tester, '앨범에서 선택');
      expect(saveButton(tester).onPressed, isNotNull);

      await tapSave(tester);

      expect(service.savedPhotos, [_photo]);
      expect(service.savedNicknames, isEmpty);
      expect(find.text('MYPAGE true'), findsOneWidget);
    });

    testWidgets('저장된 사진을 처음에 보여준다', (tester) async {
      await openScreen(
        tester,
        initialProfile: const MyProfile(
          nickname: '토글이',
          profileImageUrl: _savedUrl,
        ),
      );

      expect(_networkPhoto(_savedUrl), findsOneWidget);
      expect(saveButton(tester).onPressed, isNull);
    });

    testWidgets('저장된 사진을 기본 이미지로 바꾸고 저장하면 사진을 지운다', (tester) async {
      final service = await openScreen(
        tester,
        service: FakeProfileEditService(photoUrl: _savedUrl),
        initialProfile: const MyProfile(
          nickname: '토글이',
          profileImageUrl: _savedUrl,
        ),
      );

      await choose(tester, '기본 이미지로 변경');
      // 저장 전에도 기본 이미지로 보여주고, 저장이 켜져요.
      expect(_networkPhoto(_savedUrl), findsNothing);
      expect(saveButton(tester).onPressed, isNotNull);

      await tapSave(tester);

      expect(service.deleteCount, 1);
      expect(service.savedPhotos, isEmpty);
      expect(find.text('MYPAGE true'), findsOneWidget);
    });

    testWidgets('저장된 사진이 있을 때 새로 고른 뒤 기본 이미지로 바꾸면 지우기로 저장한다', (tester) async {
      final service = await openScreen(
        tester,
        service: FakeProfileEditService(photoUrl: _savedUrl),
        initialProfile: const MyProfile(
          nickname: '토글이',
          profileImageUrl: _savedUrl,
        ),
        pickPhoto: () async => _photo,
      );

      await choose(tester, '앨범에서 선택');
      await choose(tester, '기본 이미지로 변경');
      await tapSave(tester);

      expect(service.savedPhotos, isEmpty);
      expect(service.deleteCount, 1);
    });

    testWidgets('사진 저장이 안 되면 안내하고, 같이 바꾼 닉네임은 저장된다', (tester) async {
      final service = FakeProfileEditService()
        ..photoError = const ProfileEditException('사진을 저장하지 못했어요.');
      await openScreen(tester, service: service, pickPhoto: () async => _photo);

      await tester.enterText(field(), '새닉네임');
      await choose(tester, '앨범에서 선택');
      await tapSave(tester);

      expect(service.savedNicknames, ['새닉네임']);
      expect(find.text('사진을 저장하지 못했어요.'), findsOneWidget);
      expect(find.text('프로필 편집'), findsOneWidget);

      // 닉네임은 이미 저장됐으니, 나가면 마이페이지에 저장했다고 알려줘요.
      await tester.tap(find.byTooltip('뒤로가기'));
      await tester.pumpAndSettle();
      expect(find.text('MYPAGE true'), findsOneWidget);
    });
  });

  group('뒤로가기', () {
    testWidgets('바꾸지 않고 나가면 저장하지 않았다고(false) 알려준다', (tester) async {
      await openScreen(tester);

      await tester.tap(find.byTooltip('뒤로가기'));
      await tester.pumpAndSettle();
      expect(find.text('MYPAGE false'), findsOneWidget);
    });

    testWidgets('저장 중에는 ←와 휴대폰 뒤로가기를 막고, 끝나면 돌아간다', (tester) async {
      final service = FakeProfileEditService()..gate = Completer<void>();
      await openScreen(tester, service: service);

      await tester.enterText(field(), '토글러');
      await tester.pump();
      await tester.tap(find.text('저장'));
      await tester.pump();

      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.tap(find.byTooltip('뒤로가기'));
      await tester.pump();
      expect(find.text('프로필 편집'), findsOneWidget);
      expect(find.text('저장하고 있어요. 잠시만 기다려 주세요.'), findsWidgets);

      service.gate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('MYPAGE true'), findsOneWidget);
    });
  });
}
