import 'dart:async';
import 'dart:typed_data';

import '../../../core/network/api_client.dart';
import '../../../core/network/image_upload_service.dart';
import '../model/item_model.dart';
import '../model/item_extra_link.dart';

class ItemRepository {
  ItemRepository(this._apiClient)
    : _imageUploadService = ImageUploadService(_apiClient);

  final ApiClient _apiClient;
  final ImageUploadService _imageUploadService;

  /// 이미지 업로드 후 imageKey 반환
  Future<String> uploadImage(Uint8List imageBytes) {
    return _imageUploadService.upload(imageBytes);
  }

  /// AI 분석 요청
  Future<String> requestAnalysis(String imageKey, int furnitureTypeId) async {
    return _analyze({'imageKey': imageKey, 'furnitureTypeId': furnitureTypeId});
  }

  Future<String> suggestFurniture(String imageKey) {
    return _analyze({'imageKey': imageKey});
  }

  Future<String> _analyze(Map<String, dynamic> payload) async {
    final response = await _apiClient.dio.post(
      '/api/v1/images/analysis',
      data: payload,
    );

    final result = ImageAnalysisResult.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );

    return result.analysisId;
  }

  /// AI 분석 결과 조회
  Future<ImageAnalysisStatus> getAnalysisResult(String analysisId) async {
    final response = await _apiClient.dio.get(
      '/api/v1/images/analysis/$analysisId',
    );

    return ImageAnalysisStatus.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }

  /// AI 분석이 완료될 때까지 최대 60초 대기
  Future<ImageAnalysisStatus> pollAnalysis(
    String analysisId, {
    bool Function()? shouldContinue,
  }) async {
    final stopwatch = Stopwatch()..start();

    const limit = Duration(seconds: 60);

    while (stopwatch.elapsed < limit) {
      if (shouldContinue != null && !shouldContinue()) {
        return const ImageAnalysisStatus(status: 'FAILED');
      }

      try {
        final result = await getAnalysisResult(analysisId)
            .timeout(limit - stopwatch.elapsed);

        if (result.status == 'COMPLETED' || result.status == 'FAILED') {
          return result;
        }
      } on TimeoutException {
        break;
      }

      if (shouldContinue != null && !shouldContinue()) {
        break;
      }

      await Future<void>.delayed(const Duration(seconds: 2));
    }

    return const ImageAnalysisStatus(status: 'FAILED');
  }

  /// AI 분석 결과 신고
  Future<void> reportAnalysis({
    required String analysisId,
    required List<String> targets,
    required String reason,
  }) async {
    await _apiClient.dio.post(
      '/api/v1/images/analysis/$analysisId/reports',
      data: {'targets': targets, 'reason': reason},
    );
  }

  /// 공통 아이템 등록
  /// 모든 가구에서 imageKey 필수
  /// TV(furnitureTypeId: 5)에서만 대표 링크 및 추가 링크 등록 가능
  Future<int> registerItem({
    required String imageKey,
    String? linkUrl,
    required int furnitureTypeId,
    int floorNumber = 1,
    required String memo,
    required String visibility,
    required List<String> tags,
    List<ItemExtraLink> extraLinks = const [],
  }) async {
    final normalizedLinkUrl = linkUrl?.trim();

    // 이미지 검사
    if (imageKey.trim().isEmpty) {
      throw ArgumentError('사진이 필요합니다.');
    }

    // 대표 링크 검사
    if (normalizedLinkUrl != null && normalizedLinkUrl.isNotEmpty) {
      if (furnitureTypeId != 5) {
        throw ArgumentError('링크는 TV 기록에서만 등록할 수 있습니다.');
      }

      if (normalizedLinkUrl.length > 500) {
        throw ArgumentError('링크는 500자 이내로 입력해 주세요.');
      }
    }

    // 추가 링크 정규화
    final normalizedExtraLinks = extraLinks
        .where((link) => link.url.trim().isNotEmpty)
        .map(
          (link) => ItemExtraLink(
            url: link.url.trim(),
            memo: link.memo?.trim().isEmpty == true ? null : link.memo?.trim(),
          ),
        )
        .toList();

    // TV 추가 링크 개수 검사
    if (furnitureTypeId == 5 && normalizedExtraLinks.length > 10) {
      throw ArgumentError('추가 링크는 최대 10개까지 등록할 수 있습니다.');
    }

    // TV가 아닌 가구에 추가 링크가 전달되는 경우
    if (furnitureTypeId != 5 && normalizedExtraLinks.isNotEmpty) {
      throw ArgumentError('추가 링크는 TV 기록에서만 등록할 수 있습니다.');
    }

    // 추가 링크 URL 및 메모 길이 검사
    for (final link in normalizedExtraLinks) {
      if (link.url.length > 500) {
        throw ArgumentError('링크는 500자 이내로 입력해 주세요.');
      }

      if ((link.memo?.length ?? 0) > 200) {
        throw ArgumentError('링크 메모는 200자 이내로 입력해 주세요.');
      }
    }

    // 태그 앞뒤 공백 및 # 제거, 소문자 변환, 중복 제거
    final normalizedTags = <String>[];
    final seenTags = <String>{};

    for (final tag in tags) {
      final normalized = tag
          .trim()
          .replaceAll(RegExp(r'^#+|#+$'), '')
          .trim()
          .toLowerCase();

      if (normalized.isNotEmpty && seenTags.add(normalized)) {
        normalizedTags.add(normalized);
      }
    }

    if (normalizedTags.length > 3) {
      throw ArgumentError('태그는 최대 3개까지 선택할 수 있습니다.');
    }

    // 아이템 등록 API
    final response = await _apiClient.dio.post(
      '/api/v1/items',
      data: {
        'imageKey': imageKey,

        if (normalizedLinkUrl != null && normalizedLinkUrl.isNotEmpty)
          'linkUrl': normalizedLinkUrl,

        'furnitureTypeId': furnitureTypeId,
        'floorNumber': floorNumber,
        'memo': memo,
        'visibility': visibility,
        'tags': normalizedTags,

        // TV인 경우에만 추가 링크 전달
        if (furnitureTypeId == 5)
          'extraLinks': normalizedExtraLinks
              .map((link) => link.toJson())
              .toList(),
      },
    );

    final data = Map<String, dynamic>.from(response.data as Map);

    return (data['id'] as num).toInt();
  }
}
