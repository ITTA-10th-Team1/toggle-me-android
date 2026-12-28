import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:kakao_flutter_sdk_share/kakao_flutter_sdk_share.dart';

/// 공유할 내용: 'OO님의 취향' + 해시태그 (+ 링크)
class TasteShareContent {
  const TasteShareContent({required this.title, required this.tags});

  final String title;
  final List<String> tags;

  /// 공유 링크. 실행할 때 --dart-define으로 넣어요. 없으면 빈 값.
  // TODO(share): 링크를 누르면 어디로 갈지(웹 페이지, 앱 화면) 팀·백엔드와 정하기.
  //   카카오톡 메시지에 링크를 넣으려면 카카오 개발자 콘솔에 그 사이트 도메인을 등록해야 해요.
  static const link = String.fromEnvironment('SHARE_LINK_URL');

  static bool get hasLink => link.isNotEmpty;

  /// 취향 카드에 보여주는 태그 수 (공유하기 팝업도 같은 수를 써요)
  static const cardTagCount = 5;

  /// 해시태그 한 줄. 예: '#데님 #빵'
  String get hashtagLine => _hashtags(tags);

  /// 카드에 보이는 태그만 담은 한 줄 (카드 이미지 아래에 붙는 글)
  String get cardHashtagLine => _hashtags(tags.take(cardTagCount));

  static String _hashtags(Iterable<String> tags) =>
      tags.map((tag) => '#$tag').join(' ');

  /// 링크 복사·카카오톡 메시지에 쓰는 글
  String get text {
    final lines = [title, hashtagLine, if (link.isNotEmpty) link];
    return lines.join('\n');
  }
}

/// 공유하기 담당: 카카오톡 공유, 링크 복사
/// 화면은 이 틀만 알아서, 테스트에서는 가짜로 바꿔 끼울 수 있어요.
abstract class TasteShareService {
  /// [cardImage]는 취향 카드 그림(PNG)이에요. 없으면 글자만 보내요.
  /// [isCanceled]가 true면(이미지를 올리는 동안 팝업을 닫음) 카카오톡을 열지 않아요.
  Future<void> shareToKakaoTalk(
    TasteShareContent content, {
    Uint8List? cardImage,
    bool Function()? isCanceled,
  });

  Future<void> copyLink(TasteShareContent content);
}

/// 카카오 서버에 올라간 카드 이미지
typedef UploadedCard = ({Uri url, int width, int height});

/// 실제 공유 서비스 (카카오 SDK + 클립보드)
class KakaoTasteShareService implements TasteShareService {
  /// [uploadCard], [send]는 테스트에서 카카오 SDK 대신 넣어요.
  KakaoTasteShareService({
    Future<UploadedCard> Function(Uint8List image)? uploadCard,
    Future<void> Function(DefaultTemplate template)? send,
    this.uploadTimeout = const Duration(seconds: 10),
  }) : _uploadCardOverride = uploadCard,
       _sendOverride = send;

  final Future<UploadedCard> Function(Uint8List image)? _uploadCardOverride;
  final Future<void> Function(DefaultTemplate template)? _sendOverride;

  /// 이미지 올리기를 기다리는 시간. 넘으면 글자만 보내요.
  final Duration uploadTimeout;

  /// 메시지 아래 버튼 문구
  // TODO(design): 버튼 문구 디자이너 확인
  static const buttonTitle = '토글미 구경하기';

  /// 카카오 키는 로그인과 같은 값을 써요. (dart_defines.json, git 제외)
  /// 앱(Android·iOS)은 네이티브 앱 키, 웹은 JavaScript 키를 써요.
  static const _nativeAppKey = String.fromEnvironment('KAKAO_NATIVE_APP_KEY');
  static const _javaScriptAppKey = String.fromEnvironment(
    'KAKAO_JAVASCRIPT_APP_KEY',
  );

  /// 지금 실행 중인 곳(웹/앱)에 필요한 키가 설정돼 있는지
  static bool get _hasAppKey =>
      kIsWeb ? _javaScriptAppKey.isNotEmpty : _nativeAppKey.isNotEmpty;

  static bool _initialized = false;

  @override
  Future<void> shareToKakaoTalk(
    TasteShareContent content, {
    Uint8List? cardImage,
    bool Function()? isCanceled,
  }) async {
    final card = cardImage == null ? null : await _tryUploadCard(cardImage);
    if (isCanceled?.call() ?? false) return;
    final template = card == null
        ? _textTemplate(content)
        : _cardTemplate(content, card);
    await (_sendOverride ?? _sendWithKakao)(template);
  }

  /// 카드 이미지를 올려요. 실패하면 null → 글자만 보내서 공유가 막히지 않게 해요.
  Future<UploadedCard?> _tryUploadCard(Uint8List image) async {
    try {
      return await (_uploadCardOverride ?? _uploadCardToKakao)(image)
          .timeout(uploadTimeout);
    } catch (e) {
      debugPrint('공유 카드 이미지를 올리지 못해 글자만 보내요: ${e.runtimeType}');
      return null;
    }
  }

  /// 카카오 서버에 이미지를 올려요. (우리 서버는 거치지 않아요)
  Future<UploadedCard> _uploadCardToKakao(Uint8List image) async {
    await _ensureInitialized();
    final result = await ShareClient.instance.uploadImage(byteData: image);
    final info = result.infos.original;
    return (url: Uri.parse(info.url), width: info.width, height: info.height);
  }

  Link get _link => Link(webUrl: _linkUri, mobileWebUrl: _linkUri);

  /// 글자만 있는 메시지
  TextTemplate _textTemplate(TasteShareContent content) =>
      TextTemplate(text: content.text, link: _link);

  /// 카드 이미지 + 제목 + 해시태그 + 버튼 메시지
  FeedTemplate _cardTemplate(TasteShareContent content, UploadedCard card) =>
      FeedTemplate(
        content: Content(
          title: content.title,
          description: content.cardHashtagLine,
          imageUrl: card.url,
          imageWidth: card.width,
          imageHeight: card.height,
          link: _link,
        ),
        buttons: [Button(title: buttonTitle, link: _link)],
      );

  Future<void> _sendWithKakao(DefaultTemplate template) async {
    await _ensureInitialized();

    // 카카오톡이 있으면 카카오톡으로, 없으면 브라우저의 카카오 공유 페이지로 열어요.
    if (await ShareClient.instance.isKakaoTalkSharingAvailable()) {
      await ShareClient.instance.shareDefault(template: template);
    } else {
      final url = await WebSharerClient.instance.makeDefaultUrl(
        template: template,
      );
      await launchBrowser(url);
    }
  }

  @override
  Future<void> copyLink(TasteShareContent content) {
    return Clipboard.setData(ClipboardData(text: content.text));
  }

  // This is a service homepage, not a personal room permalink.
  Uri get _linkUri => TasteShareContent.link.isEmpty
      ? Uri.parse('https://www.toggleme.site')
      : Uri.parse(TasteShareContent.link);

  /// SDK 초기화는 처음 공유할 때 한 번만 해요. (main.dart를 고치지 않으려고)
  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    if (!_hasAppKey) throw const KakaoShareKeyMissingException();
    // 두 키를 모두 넘기면 SDK가 웹/앱에 맞는 키를 골라 써요.
    // (로그인도 같은 SDK를 초기화해서, 두 곳 모두 같은 키를 넘겨야 해요.)
    await KakaoSdk.init(
      nativeAppKey: _nativeAppKey,
      javaScriptAppKey: _javaScriptAppKey,
    );
    _initialized = true;
  }
}

/// 카카오 앱 키(앱: 네이티브, 웹: JavaScript)가 설정되지 않았을 때 던지는 예외
class KakaoShareKeyMissingException implements Exception {
  const KakaoShareKeyMissingException();

  @override
  String toString() => '카카오 키가 설정되지 않았어요. dart_defines.json을 확인해 주세요.';
}
