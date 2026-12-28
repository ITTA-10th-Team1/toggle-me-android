import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kakao_flutter_sdk_share/kakao_flutter_sdk_share.dart';
import 'package:toggle_me/features/social/data/taste_share_service.dart';

const _content = TasteShareContent(
  title: '토글이님의 취향',
  tags: ['데님', '빵', '빈티지', '캠핑', '재즈', '커피'],
);

final _png = Uint8List.fromList([1, 2, 3]);

Future<UploadedCard> _uploaded(Uint8List _) async =>
    (url: Uri.parse('https://example.test/card.png'), width: 1116, height: 948);

void main() {
  late List<DefaultTemplate> sent;
  Future<void> send(DefaultTemplate template) async => sent.add(template);

  setUp(() => sent = []);

  test('카드 이미지를 올리고 이미지 + 제목 + 태그 5개 + 버튼으로 보낸다', () async {
    final service = KakaoTasteShareService(uploadCard: _uploaded, send: send);
    await service.shareToKakaoTalk(_content, cardImage: _png);

    final template = sent.single as FeedTemplate;
    expect(template.content.title, '토글이님의 취향');
    expect(template.content.description, '#데님 #빵 #빈티지 #캠핑 #재즈');
    expect(
      template.content.imageUrl,
      Uri.parse('https://example.test/card.png'),
    );
    expect(template.content.imageWidth, 1116);
    expect(template.content.imageHeight, 948);
    expect(template.buttons!.single.title, '토글미 구경하기');
    expect(
      template.buttons!.single.link.mobileWebUrl,
      Uri.parse('https://www.toggleme.site'),
    );
  });

  test('이미지를 올리지 못하면 글자만 보낸다', () async {
    final service = KakaoTasteShareService(
      uploadCard: (_) async => throw Exception('fail'),
      send: send,
    );
    await service.shareToKakaoTalk(_content, cardImage: _png);

    expect((sent.single as TextTemplate).text, _content.text);
  });

  test('이미지 올리기가 너무 오래 걸리면 글자만 보낸다', () async {
    final service = KakaoTasteShareService(
      uploadCard: (_) => Completer<UploadedCard>().future,
      send: send,
      uploadTimeout: const Duration(milliseconds: 10),
    );
    await service.shareToKakaoTalk(_content, cardImage: _png);

    expect(sent.single, isA<TextTemplate>());
  });

  test('카드 이미지가 없으면 올리지 않고 글자만 보낸다', () async {
    var uploads = 0;
    final service = KakaoTasteShareService(
      uploadCard: (image) {
        uploads++;
        return _uploaded(image);
      },
      send: send,
    );
    await service.shareToKakaoTalk(_content);

    expect(uploads, 0);
    expect(sent.single, isA<TextTemplate>());
  });

  test('올리는 동안 팝업을 닫았으면 카카오톡을 열지 않는다', () async {
    final service = KakaoTasteShareService(uploadCard: _uploaded, send: send);
    await service.shareToKakaoTalk(
      _content,
      cardImage: _png,
      isCanceled: () => true,
    );

    expect(sent, isEmpty);
  });

  test('카카오 키가 없으면 키가 없다고 알려준다', () async {
    await expectLater(
      KakaoTasteShareService().shareToKakaoTalk(_content, cardImage: _png),
      throwsA(isA<KakaoShareKeyMissingException>()),
    );
  });
}
