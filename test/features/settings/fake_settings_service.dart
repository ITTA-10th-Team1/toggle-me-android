import 'dart:async';

import 'package:toggle_me/features/room/data/weather_region_store.dart';
import 'package:toggle_me/features/settings/data/models/settings_account.dart';
import 'package:toggle_me/features/settings/data/settings_service.dart';

/// 서버 대신 정해진 값을 돌려주는 가짜 설정 서비스. 불린 기능을 기록해요.
class FakeSettingsService implements SettingsService {
  FakeSettingsService(this.account);

  SettingsAccount account;
  Object? loadError;
  Object? logoutError;
  Object? passwordError;
  Object? withdrawError;

  /// 넣으면 로그아웃·비밀번호 변경·탈퇴가 이 문이 열릴 때까지 기다려요. (요청 중 상태 확인용)
  Completer<void>? gate;

  /// false면 카카오·구글 재로그인을 취소한 상황이에요.
  bool withdrawCompletes = true;

  /// 저장된 날씨 지역 (null이면 꺼짐)
  WeatherRegion? weatherRegion;
  Object? weatherSaveError;
  final weatherSaves = <WeatherRegion?>[];

  /// AI 사진 분석 동의 켜고 끈 기록
  final aiPhotoChanges = <bool>[];
  Object? aiPhotoError;

  int logoutCount = 0;
  final passwordChanges = <({String current, String next})>[];
  final withdrawals = <({SettingsAccount account, String? password})>[];

  @override
  Future<SettingsAccount> load() async {
    final error = loadError;
    if (error != null) throw error;
    return account;
  }

  @override
  Future<String> appVersion() async => '1.0.0';

  @override
  Future<void> setAiPhotoConsent(bool agreed) async {
    aiPhotoChanges.add(agreed);
    final error = aiPhotoError;
    if (error != null) throw error;
  }

  @override
  Future<void> logout() async {
    logoutCount++;
    await gate?.future;
    final error = logoutError;
    if (error != null) throw error;
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    passwordChanges.add((current: currentPassword, next: newPassword));
    await gate?.future;
    final error = passwordError;
    if (error != null) throw error;
  }

  @override
  Future<bool> withdraw(SettingsAccount account, {String? password}) async {
    withdrawals.add((account: account, password: password));
    await gate?.future;
    final error = withdrawError;
    if (error != null) throw error;
    return withdrawCompletes;
  }

  @override
  Future<WeatherRegion?> readWeatherRegion(SettingsAccount account) async =>
      weatherRegion;

  @override
  Future<void> saveWeatherRegion(
    SettingsAccount account,
    WeatherRegion? region,
  ) async {
    weatherSaves.add(region);
    final error = weatherSaveError;
    if (error != null) throw error;
    weatherRegion = region;
  }
}
