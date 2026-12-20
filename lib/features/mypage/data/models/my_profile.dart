/// 내 프로필: GET /api/v1/members/me 응답 중 화면에 보여주는 값
/// (마이페이지 → 프로필 편집으로 넘겨줄 때도 써요)
class MyProfile {
  const MyProfile({required this.nickname, this.profileImageUrl});

  /// 서버 응답(GET /members/me, PUT /members/me/profile-image)에서 만들어요.
  factory MyProfile.fromJson(Map<dynamic, dynamic> json) => MyProfile(
    nickname: json['nickname'] as String? ?? '',
    profileImageUrl: profileImageUrlOf(json),
  );

  final String nickname;

  /// 프로필 사진 주소. 사진이 없으면(기본 이미지) null이에요.
  final String? profileImageUrl;

  /// 응답에서 사진 주소만 꺼내요. 없거나 빈 값이면 null (기본 이미지)
  static String? profileImageUrlOf(Object? json) {
    if (json is! Map) return null;
    final url = json['profileImageUrl'];
    return url is String && url.isNotEmpty ? url : null;
  }
}
