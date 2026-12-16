import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import 'api_client.dart';

class ImageUploadResult {
  final String uploadUrl;
  final String imageKey;
  final Map<String, dynamic> headers;
  final DateTime expiresAt;

  ImageUploadResult({
    required this.uploadUrl,
    required this.imageKey,
    required this.headers,
    required this.expiresAt,
  });

  factory ImageUploadResult.fromJson(Map<String, dynamic> json) {
    return ImageUploadResult(
      uploadUrl: json['uploadUrl'] as String,
      imageKey: json['imageKey'] as String,
      headers: Map<String, dynamic>.from(json['headers'] as Map),
      expiresAt: DateTime.parse(json['expiresAt'] as String),
    );
  }
}

/// 이미지 변환 로직.
///
/// 테스트에서도 실제 변환 결과를 직접 검증할 수 있도록 분리했어요.
@visibleForTesting
Uint8List convertImageBytesToJpeg(
  Uint8List bytes, {
  int maxImageDimension = 1600,
  int jpegQuality = 85,
}) {
  if (bytes.isEmpty) {
    throw const FormatException('이미지 파일이 비어 있어요. 다른 사진을 선택해 주세요.');
  }

  if (maxImageDimension <= 0) {
    throw ArgumentError.value(
      maxImageDimension,
      'maxImageDimension',
      '이미지 최대 크기는 0보다 커야 합니다.',
    );
  }

  if (jpegQuality < 1 || jpegQuality > 100) {
    throw ArgumentError.value(
      jpegQuality,
      'jpegQuality',
      'JPEG 품질은 1~100이어야 합니다.',
    );
  }

  final decodedImage = img.decodeImage(bytes);

  if (decodedImage == null) {
    throw const FormatException('이 사진 형식은 지원하지 않아요. JPEG 또는 PNG 사진을 선택해 주세요.');
  }

  // JPEG 디코더는 EXIF Orientation을 디코딩 과정에서 이미 반영합니다.
  // 따라서 여기서 bakeOrientation을 다시 실행하지 않습니다.

  final needsResize =
      decodedImage.width > maxImageDimension ||
      decodedImage.height > maxImageDimension;

  final processedImage = needsResize
      ? img.copyResize(
          decodedImage,
          width: decodedImage.width >= decodedImage.height
              ? maxImageDimension
              : null,
          height: decodedImage.height > decodedImage.width
              ? maxImageDimension
              : null,
          maintainAspect: true,
        )
      : decodedImage;

  // GPS, 카메라 정보, 촬영 날짜, Orientation 등
  // 원본 EXIF 메타데이터 전체 제거
  processedImage.exif = img.ExifData();

  // EXIF가 제거된 이미지로 새 JPEG 생성
  final convertedBytes = img.encodeJpg(processedImage, quality: jpegQuality);

  if (convertedBytes.isEmpty) {
    throw const FormatException('이미지 변환에 실패했어요. 다른 사진을 선택해 주세요.');
  }

  // 최종 JPEG를 다시 디코딩하여 결과물의 유효성 확인
  final verificationImage = img.decodeJpg(convertedBytes);

  if (verificationImage == null) {
    throw const FormatException('변환된 이미지가 올바른 JPEG 형식이 아니에요.');
  }

  // 최종 JPEG에 EXIF가 남아 있다면 업로드하지 않음
  final remainingExif = img.decodeJpgExif(convertedBytes);

  if (remainingExif != null && !remainingExif.isEmpty) {
    throw const FormatException('이미지 위치정보 및 메타데이터 제거에 실패했어요.');
  }

  return convertedBytes;
}

class ImageUploadService {
  ImageUploadService(this._apiClient, {Dio Function()? uploadClientFactory})
    : _uploadClientFactory = uploadClientFactory ?? (() => Dio());

  final ApiClient _apiClient;
  final Dio Function() _uploadClientFactory;

  static const int maxFileSize = 10 * 1024 * 1024;
  static const int maxImageDimension = 1600;
  static const int jpegQuality = 85;

  /// 이미지 바이트를 EXIF가 제거된 JPEG로 변환하고 크기 조절
  Future<Uint8List> _convertToJpeg(Uint8List bytes) async {
    return convertImageBytesToJpeg(
      bytes,
      maxImageDimension: maxImageDimension,
      jpegQuality: jpegQuality,
    );
  }

  Future<String> upload(Uint8List imageBytes) async {
    final convertedBytes = await _convertToJpeg(imageBytes);

    if (convertedBytes.isEmpty) {
      throw Exception('이미지 파일이 비어 있습니다.');
    }

    if (convertedBytes.length > maxFileSize) {
      throw const FormatException('사진이 10MB를 초과해요. 더 작은 사진을 선택해 주세요.');
    }

    const contentType = 'image/jpeg';

    // 1. 백엔드에 업로드 URL 요청
    final response = await _apiClient.dio.post(
      '/api/v1/images/upload-url',
      data: {
        'contentType': contentType,
        'contentLength': convertedBytes.length,
      },
    );

    final uploadResult = ImageUploadResult.fromJson(
      Map<String, dynamic>.from(response.data),
    );

    // 2. S3에 JPEG 이미지 업로드
    final s3Dio = _uploadClientFactory();
    s3Dio.options.connectTimeout = const Duration(seconds: 30);
    s3Dio.options.sendTimeout = const Duration(seconds: 60);
    s3Dio.options.receiveTimeout = const Duration(seconds: 30);

    final headers = Map<String, dynamic>.from(uploadResult.headers);
    headers.putIfAbsent('Content-Type', () => contentType);

    try {
      await s3Dio.put(
        uploadResult.uploadUrl,
        data: convertedBytes,
        options: Options(
          headers: headers,
          contentType: contentType,
          responseType: ResponseType.plain,
        ),
      );
    } finally {
      s3Dio.close();
    }

    return uploadResult.imageKey;
  }
}
