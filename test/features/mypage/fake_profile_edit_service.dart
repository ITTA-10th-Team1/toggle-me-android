import 'dart:async';
import 'dart:typed_data';

import 'package:toggle_me/features/mypage/data/profile_edit_service.dart';

/// 서버 대신 쓰는 가짜 프로필 편집 서비스. 불린 기능을 기록해요.
class FakeProfileEditService implements ProfileEditService {
  FakeProfileEditService({this.nickname = '토글이'});

  String nickname;
  Object? loadError;
  Object? nicknameError;
  Object? photoError;

  /// 넣으면 닉네임 저장이 이 문이 열릴 때까지 기다려요. (저장 중 상태 확인용)
  Completer<void>? gate;

  final savedNicknames = <String>[];
  final savedPhotos = <Uint8List?>[];

  @override
  Future<String> loadNickname() async {
    final error = loadError;
    if (error != null) throw error;
    return nickname;
  }

  @override
  Future<void> saveNickname(String nickname) async {
    savedNicknames.add(nickname);
    await gate?.future;
    final error = nicknameError;
    if (error != null) throw error;
    this.nickname = nickname;
  }

  @override
  Future<void> savePhoto(Uint8List? photo) async {
    savedPhotos.add(photo);
    final error = photoError;
    if (error != null) throw error;
  }
}
