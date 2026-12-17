import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:toggle_me/core/network/image_upload_service.dart';

/// 실제 GPS 및 일반 EXIF 태그가 포함된 JPEG 생성
Uint8List createExifJpeg({int orientation = 1}) {
  final source = img.Image(width: 40, height: 20);

  // 카메라 정보
  source.exif.imageIfd.make = 'Test Camera';
  source.exif.imageIfd.model = 'Test Model';

  // 촬영 날짜
  source.exif.exifIfd['DateTimeOriginal'] = '2026:12:16 12:00:00';

  // Orientation
  source.exif.imageIfd.orientation = orientation;

  // 실제 GPS 좌표
  source.exif.gpsIfd.setGpsLocation(latitude: 37.5665, longitude: 126.9780);

  return Uint8List.fromList(img.encodeJpg(source, quality: 100));
}

/// 테스트용 일반 PNG 생성
Uint8List createPng() {
  final source = img.Image(width: 100, height: 60);

  for (final pixel in source) {
    pixel
      ..r = 120
      ..g = 80
      ..b = 200;
  }

  return Uint8List.fromList(img.encodePng(source));
}

void main() {
  group('convertImageBytesToJpeg', () {
    test('GPS 정보와 일반 EXIF가 포함된 JPEG에서 EXIF 전체를 제거한다', () {
      final original = createExifJpeg();

      // 테스트 원본에 실제 EXIF와 GPS가 들어 있는지 먼저 확인
      final originalExif = img.decodeJpgExif(original);

      expect(originalExif, isNotNull);
      expect(originalExif!.imageIfd.make, 'Test Camera');
      expect(originalExif.imageIfd.model, 'Test Model');
      expect(
        originalExif.exifIfd['DateTimeOriginal']?.toString(),
        '2026:12:16 12:00:00',
      );
      expect(originalExif.imageIfd.sub.directories.containsKey('gps'), isTrue);

      final converted = convertImageBytesToJpeg(original);

      final outputImage = img.decodeJpg(converted);
      expect(outputImage, isNotNull);

      final outputExif = img.decodeJpgExif(converted);

      // EXIF가 완전히 없어졌거나 빈 EXIF여야 함
      expect(outputExif == null || outputExif.isEmpty, isTrue);
    });

    test('PNG도 정상적인 JPEG로 변환한다', () {
      final original = createPng();

      final converted = convertImageBytesToJpeg(original);

      final decoded = img.decodeJpg(converted);

      expect(decoded, isNotNull);
      expect(decoded!.width, 100);
      expect(decoded.height, 60);
    });

    test('Orientation 6이 적용된 JPEG의 방향을 유지한다', () {
      final original = createExifJpeg(orientation: 6);

      final decodedOriginal = img.decodeJpg(original);

      expect(decodedOriginal, isNotNull);
      expect(decodedOriginal!.width, 20);
      expect(decodedOriginal.height, 40);

      final converted = convertImageBytesToJpeg(original);

      final decodedConverted = img.decodeJpg(converted);

      expect(decodedConverted, isNotNull);
      expect(decodedConverted!.width, 20);
      expect(decodedConverted.height, 40);
      expect(img.decodeJpgExif(converted), isNull);
    });

    test('Orientation 8이 적용된 JPEG의 방향을 유지한다', () {
      final original = createExifJpeg(orientation: 8);

      final converted = convertImageBytesToJpeg(original);

      final decoded = img.decodeJpg(converted);

      expect(decoded, isNotNull);
      expect(decoded!.width, 20);
      expect(decoded.height, 40);
      expect(img.decodeJpgExif(converted), isNull);
    });

    test('1600px를 초과하는 이미지를 비율에 맞게 축소한다', () {
      final source = img.Image(width: 2400, height: 1200);
      final original = Uint8List.fromList(img.encodeJpg(source));

      final converted = convertImageBytesToJpeg(original);

      final decoded = img.decodeJpg(converted);

      expect(decoded, isNotNull);
      expect(decoded!.width, 1600);
      expect(decoded.height, 800);
    });

    test('세로 이미지도 최대 크기 제한을 지킨다', () {
      final source = img.Image(width: 1200, height: 2400);
      final original = Uint8List.fromList(img.encodeJpg(source));

      final converted = convertImageBytesToJpeg(original);

      final decoded = img.decodeJpg(converted);

      expect(decoded, isNotNull);
      expect(decoded!.width, 800);
      expect(decoded.height, 1600);
    });

    test('1600px 이하 이미지는 원래 크기를 유지한다', () {
      final source = img.Image(width: 800, height: 600);
      final original = Uint8List.fromList(img.encodeJpg(source));

      final converted = convertImageBytesToJpeg(original);

      final decoded = img.decodeJpg(converted);

      expect(decoded, isNotNull);
      expect(decoded!.width, 800);
      expect(decoded.height, 600);
    });

    test('빈 이미지 바이트는 FormatException을 발생시킨다', () {
      expect(
        () => convertImageBytesToJpeg(Uint8List(0)),
        throwsA(isA<FormatException>()),
      );
    });

    test('손상된 이미지 바이트는 변환되지 않는다', () {
      expect(
        () => convertImageBytesToJpeg(Uint8List.fromList([1, 2, 3, 4, 5, 6])),
        throwsA(anything),
      );
    });

    test('잘못된 JPEG 품질은 ArgumentError를 발생시킨다', () {
      final original = createPng();

      expect(
        () => convertImageBytesToJpeg(original, jpegQuality: 0),
        throwsArgumentError,
      );

      expect(
        () => convertImageBytesToJpeg(original, jpegQuality: 101),
        throwsArgumentError,
      );
    });

    test('잘못된 최대 이미지 크기는 ArgumentError를 발생시킨다', () {
      final original = createPng();

      expect(
        () => convertImageBytesToJpeg(original, maxImageDimension: 0),
        throwsArgumentError,
      );
    });
  });
}
