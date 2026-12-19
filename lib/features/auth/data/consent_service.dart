import '../../../core/network/member_api.dart';
import 'consent_store.dart';

/// 서버의 동의 종류
/// (GET /members/me의 missingConsents, POST /members/me/consents의 types)
abstract final class ConsentType {
  static const terms = 'TERMS';
  static const privacy = 'PRIVACY';
  static const age18 = 'AGE_18';

  /// AI 사진 분석 (선택). 동의하지 않으면 사진 분석만 못 써요.
  static const aiPhoto = 'AI_PHOTO';

  /// 서비스를 쓰려면 꼭 필요한 동의. 없으면 온보딩·사진 올리기·기록 저장이 막혀요. (403)
  static const required = [terms, privacy, age18];
}

/// 서버에 저장된 내 동의 상태
class ConsentStatus {
  const ConsentStatus({required this.missing, required this.aiPhotoConsented});

  /// GET /members/me 응답에서 읽어요.
  /// 동의 기능이 배포되기 전 서버라서 missingConsents가 없으면 null이에요.
  static ConsentStatus? fromMe(Object? me) {
    if (me is! Map) return null;
    final missing = me['missingConsents'];
    if (missing is! List) return null;
    return ConsentStatus(
      missing: [
        for (final type in missing)
          if (type is String) type,
      ],
      aiPhotoConsented: me['aiPhotoConsented'] == true,
    );
  }

  /// 아직 하지 않은 필수 동의. 비어 있으면 서비스를 쓸 수 있어요.
  final List<String> missing;

  /// AI 사진 분석에 동의했는지
  final bool aiPhotoConsented;

  bool get hasMissing => missing.isNotEmpty;
}

/// 약관·AI 사진 분석 동의를 서버에 저장하고 확인해요.
///
/// - 동의 저장: POST /api/v1/members/me/consents {types}
/// - AI 사진 분석 동의 철회: DELETE /api/v1/members/me/consents/AI_PHOTO
/// - 동의 상태: GET /api/v1/members/me의 missingConsents, aiPhotoConsented
///
/// 서버에 동의 기능이 배포되기 전에도 앱이 멈추지 않게, 그때는 예전처럼
/// 기기의 동의 표시([ConsentStore])로 확인해요.
// TODO(api): 백엔드 릴리스(toggle-me-backend PR 128)가 배포되면 기기 표시로 확인하는 부분 지우기
class ConsentService {
  ConsentService({MemberApi? api, this.store = const ConsentStore()})
    : _api = api ?? memberApi;

  static const mePath = '/api/v1/members/me';
  static const consentsPath = '/api/v1/members/me/consents';

  /// 동의 기능이 없는 서버가 주는 오류 (없는 주소, 404)
  static const notDeployedCode = 'RESOURCE_NOT_FOUND';

  final MemberApi _api;

  /// 서버 값을 못 받을 때 쓰는 기기의 동의 표시
  final ConsentStore store;

  /// 내 동의 상태. 동의 기능이 없는 서버면 null
  Future<ConsentStatus?> load() async =>
      ConsentStatus.fromMe(await _api.request('GET', mePath));

  /// 약관 화면의 [동의하고 시작하기]: 필수 동의(+ 고른 경우 AI 사진 분석)를 저장해요.
  /// 실패하면 [MemberApiException] (서버 문장) 또는 [ConsentStoreException]
  Future<void> agree({required bool aiPhoto}) async {
    var savedOnServer = true;
    try {
      await _api.request(
        'POST',
        consentsPath,
        data: {
          'types': [...ConsentType.required, if (aiPhoto) ConsentType.aiPhoto],
        },
      );
    } on MemberApiException catch (e) {
      if (e.code != notDeployedCode) rethrow;
      savedOnServer = false;
    }
    // 동의 기능이 없는 서버에서는 기기 표시가 유일한 기록이라 꼭 남겨야 해요.
    try {
      await store.markAgreed();
    } catch (_) {
      if (!savedOnServer) rethrow;
    }
  }

  /// 설정의 AI 사진 분석 동의 켜고 끄기. 실패하면 [MemberApiException]
  Future<void> setAiPhoto(bool agreed) async {
    if (agreed) {
      await _api.request(
        'POST',
        consentsPath,
        data: {
          'types': [ConsentType.aiPhoto],
        },
      );
    } else {
      await _api.request('DELETE', '$consentsPath/${ConsentType.aiPhoto}');
    }
  }

  /// 회원 설정 경로에 들어가기 전 확인: 필수 동의를 다 했으면 null(그대로), 아니면 [termsRoute]
  /// 서버 값을 못 받으면(동의 기능 없는 서버, 연결 오류) 기기 표시로 확인해요.
  Future<String?> redirectUnlessAgreed(String termsRoute) async {
    ConsentStatus? status;
    try {
      status = await load();
    } catch (_) {}
    if (status == null) return store.redirectUnlessAgreed(termsRoute);
    return status.hasMissing ? termsRoute : null;
  }
}

final consentService = ConsentService();
