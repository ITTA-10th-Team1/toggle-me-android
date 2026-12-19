import 'package:toggle_me/features/auth/data/consent_service.dart';
import 'package:toggle_me/features/auth/data/consent_store.dart';

/// 서버 대신 쓰는 가짜 동의 서비스. 불린 기능을 기록해요.
class FakeConsentService implements ConsentService {
  FakeConsentService({this.status});

  /// [load]가 돌려줄 동의 상태 (null이면 동의 기능이 없는 서버)
  ConsentStatus? status;

  /// 넣으면 [agree]·[setAiPhoto]가 이 오류를 던져요.
  Object? error;

  /// [agree]에 넘어온 AI 사진 분석 동의 여부
  final agreeCalls = <bool>[];
  final aiPhotoChanges = <bool>[];

  @override
  ConsentStore get store => const ConsentStore();

  @override
  Future<ConsentStatus?> load() async => status;

  @override
  Future<void> agree({required bool aiPhoto}) async {
    agreeCalls.add(aiPhoto);
    final error = this.error;
    if (error != null) throw error;
  }

  @override
  Future<void> setAiPhoto(bool agreed) async {
    aiPhotoChanges.add(agreed);
    final error = this.error;
    if (error != null) throw error;
  }

  @override
  Future<String?> redirectUnlessAgreed(String termsRoute) async =>
      status?.hasMissing == false ? null : termsRoute;
}
