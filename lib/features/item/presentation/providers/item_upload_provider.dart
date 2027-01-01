import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/network/member_api.dart';
import '../../../../core/network/request_error_message.dart';
import '../../../auth/data/consent_service.dart';
import '../../../room/data/room_repository.dart';
import '../../data/item_recommendation_storage.dart';
import '../../data/item_repository.dart';
import '../../model/item_model.dart';
import '../../model/item_extra_link.dart';

final apiClientProvider = Provider<ApiClient>((ref) {
  final client = ApiClient(
    readAccessToken: memberApi.accessToken,
    refreshAccessToken: memberApi.refreshAccessToken,
  );

  ref.onDispose(() => client.dio.close());

  return client;
});

final consentServiceProvider = Provider<ConsentService>((ref) {
  return consentService;
});

final itemRepositoryProvider = Provider<ItemRepository>((ref) {
  return ItemRepository(ref.watch(apiClientProvider));
});

/// 기록 화면에서 사용할 방 Repository
final recordingRoomRepositoryProvider = Provider<RoomRepository>(
  (ref) => RoomRepository(memberApi),
);

final recordingFurnitureProvider = FutureProvider.autoDispose
    .family<Map<String, int>, int>((ref, floorNumber) async {
      final repo = ref.watch(recordingRoomRepositoryProvider);
      final session = await repo.api.captureSession(
        isActive: () => ref.mounted,
      );

      final rooms = await repo.list('/api/v1/rooms', session: session);

      // 방이 없으면 기존 정책대로 빈 목록 반환
      if (rooms.isEmpty) return {};

      final furniture = await repo.furnitureForRoom(
        (rooms.first['id'] as num).toInt(),
        floorNumber: floorNumber,
        session: session,
      );

      final availableFurniture = <String, int>{
        for (final item in furniture)
          if (!item.hidden && !item.isLocalBox) item.code: item.typeId,
      };

      // 상자 ID는 서버 카탈로그에서 조회
      final furnitureTypes = await repo.list(
        '/api/v1/furniture-types',
        session: session,
      );

      for (final type in furnitureTypes) {
        if (type['code'] == 'box' && type['id'] is num) {
          availableFurniture['box'] = (type['id'] as num).toInt();
          break;
        }
      }

      return availableFurniture;
    });

final itemRecommendationStorageProvider = Provider<ItemRecommendationStorage>(
  (ref) => ItemRecommendationStorage(),
);

class ItemUploadState {
  const ItemUploadState({
    this.selectedImage,
    this.selectedImageBytes,
    this.imageKey,
    this.analysisId,
    this.analysisStatus,
    this.isReporting = false,
    this.hasReported = false,
    this.isUploading = false,
    this.isCheckingConsent = false,
    this.isGeneratingTags = false,
    this.isSubmitting = false,
    this.recommendedTags = const [],
    this.recommendedSearchQueries = const [],
    this.selectedTags = const {},
    this.errorMessage,
    this.aiPhotoConsented = false,
  });

  final XFile? selectedImage;
  final Uint8List? selectedImageBytes;
  final String? imageKey;
  final String? analysisId;
  final String? analysisStatus;
  final bool isReporting;
  final bool hasReported;
  final bool isUploading;
  final bool isGeneratingTags;
  final bool isSubmitting;
  final List<String> recommendedTags;
  final List<String> recommendedSearchQueries;
  final Set<String> selectedTags;
  final String? errorMessage;
  final bool aiPhotoConsented;
  final bool isCheckingConsent;

  ItemUploadState copyWith({
    XFile? selectedImage,
    Uint8List? selectedImageBytes,
    String? imageKey,
    String? analysisId,
    String? analysisStatus,
    bool? isReporting,
    bool? hasReported,
    bool? isUploading,
    bool? isGeneratingTags,
    bool? isSubmitting,
    List<String>? recommendedTags,
    List<String>? recommendedSearchQueries,
    Set<String>? selectedTags,
    String? errorMessage,
    bool clearImage = false,
    bool clearImageKey = false,
    bool clearError = false,
    bool? aiPhotoConsented,
    bool? isCheckingConsent,
  }) {
    return ItemUploadState(
      selectedImage: clearImage ? null : selectedImage ?? this.selectedImage,
      selectedImageBytes: clearImage
          ? null
          : selectedImageBytes ?? this.selectedImageBytes,
      imageKey: clearImageKey ? null : imageKey ?? this.imageKey,
      analysisId: analysisId ?? this.analysisId,
      analysisStatus: analysisStatus ?? this.analysisStatus,
      isReporting: isReporting ?? this.isReporting,
      hasReported: hasReported ?? this.hasReported,
      isUploading: isUploading ?? this.isUploading,
      isGeneratingTags: isGeneratingTags ?? this.isGeneratingTags,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      recommendedTags: recommendedTags ?? this.recommendedTags,
      recommendedSearchQueries:
          recommendedSearchQueries ?? this.recommendedSearchQueries,
      selectedTags: selectedTags ?? this.selectedTags,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      aiPhotoConsented: aiPhotoConsented ?? this.aiPhotoConsented,
      isCheckingConsent: isCheckingConsent ?? this.isCheckingConsent,
    );
  }
}

final itemUploadProvider =
    NotifierProvider.autoDispose<ItemUploadNotifier, ItemUploadState>(
      ItemUploadNotifier.new,
    );

class ItemUploadNotifier extends Notifier<ItemUploadState> {
  int _operationId = 0;
  int? savedItemId;
  List<FurnitureCandidate> _candidates = const [];

  int? firstAvailable(Iterable<int> available) => _candidates
      .where((c) => available.contains(c.typeId))
      .firstOrNull
      ?.typeId;

  ItemRepository get _repository => ref.read(itemRepositoryProvider);

  /// AI 사진 분석 동의 여부 확인
  Future<bool> _hasAiPhotoConsent() async {
    try {
      final status = await ref.read(consentServiceProvider).load();
      return status?.aiPhotoConsented == true;
    } catch (_) {
      // 동의 상태를 확인할 수 없으면 AI 분석을 실행하지 않음
      return false;
    }
  }

  @override
  ItemUploadState build() {
    ref.onDispose(() => _operationId++);
    return const ItemUploadState();
  }

  /// 사진 선택 또는 교체
  Future<void> setImage(
    XFile image, {
    int? furnitureTypeId,
    bool skipAnalysis = false,
  }) async {
    if (state.isSubmitting) return;

    _operationId++;
    final operationId = _operationId;

    _candidates = const [];
    savedItemId = null;

    state = ItemUploadState(selectedImage: image, isUploading: true);

    try {
      // 1. 이미지 바이트 읽기
      final imageBytes = await image.readAsBytes();

      if (!ref.mounted || operationId != _operationId) return;

      state = state.copyWith(selectedImageBytes: imageBytes);

      // 2. S3 이미지 업로드
      final imageKey = await _repository.uploadImage(imageBytes);

      if (!ref.mounted || operationId != _operationId) return;

      state = state.copyWith(
        imageKey: imageKey,
        isUploading: false,
        isCheckingConsent: true,
        isGeneratingTags: false,
      );

      // 3. AI 사진 분석 동의 확인
      final aiPhotoConsented = await _hasAiPhotoConsent();

      if (!ref.mounted || operationId != _operationId) return;

      state = state.copyWith(
        aiPhotoConsented: aiPhotoConsented,
        isCheckingConsent: false,
      );

      // 상자이거나 AI 사진 분석 미동의라면 분석 요청을 보내지 않음
      if (skipAnalysis || !aiPhotoConsented) return;

      state = state.copyWith(isGeneratingTags: true);

      // 4. AI 분석 요청
      final analysisId = furnitureTypeId == null
          ? await _repository.suggestFurniture(imageKey)
          : await _repository.requestAnalysis(imageKey, furnitureTypeId);

      if (!ref.mounted || operationId != _operationId) return;

      // 5. AI 분석 결과 조회
      final analysisResult = await _repository.pollAnalysis(
        analysisId,
        shouldContinue: () => ref.mounted && operationId == _operationId,
      );

      if (!ref.mounted || operationId != _operationId) return;

      if (furnitureTypeId == null) {
        _candidates = analysisResult.candidates;
      }

      state = state.copyWith(
        analysisId: analysisId,
        analysisStatus: analysisResult.status,
        isGeneratingTags: false,
        recommendedTags: analysisResult.tags,
        recommendedSearchQueries: analysisResult.searchQueries,
        selectedTags: {},
        errorMessage: analysisResult.status == 'COMPLETED'
            ? null
            : 'AI 분석을 완료하지 못했어요. 사진은 그대로 기록할 수 있어요.',
      );
    } catch (e) {
      if (!ref.mounted || operationId != _operationId) return;

      state = state.copyWith(
        isUploading: false,
        isCheckingConsent: false,
        isGeneratingTags: false,
        errorMessage: requestErrorMessage(e),
      );
    }
  }

  /// 가구 종류 선택 또는 변경
  Future<void> selectFurniture(int id, {bool skipAnalysis = false}) async {
    final key = state.imageKey;

    if (key == null || state.isSubmitting) return;

    final op = ++_operationId;

    // 상자는 기존처럼 AI 분석을 건너뜀
    if (skipAnalysis) {
      state = state.copyWith(
        recommendedTags: [],
        recommendedSearchQueries: [],
        selectedTags: {},
        isCheckingConsent: false,
        isGeneratingTags: false,
        clearError: true,
      );
      return;
    }

    // 가구 변경 즉시 기존 AI 결과 초기화
    state = state.copyWith(
      recommendedTags: [],
      recommendedSearchQueries: [],
      selectedTags: {},
      isCheckingConsent: true,
      isGeneratingTags: false,
      clearError: true,
    );

    // 가구 변경 시에도 AI 사진 분석 동의 확인
    final aiPhotoConsented = await _hasAiPhotoConsent();

    if (!ref.mounted || op != _operationId) return;

    state = state.copyWith(
      aiPhotoConsented: aiPhotoConsented,
      isCheckingConsent: false,
    );

    // 미동의 계정은 분석 요청을 보내지 않음
    if (!aiPhotoConsented) return;

    // 이미 분석된 가구 종류라면 기존 결과 사용
    final candidate = _candidates.where((c) => c.typeId == id).firstOrNull;

    if (candidate != null) {
      state = state.copyWith(
        recommendedTags: candidate.tags,
        recommendedSearchQueries: candidate.queries,
        isGeneratingTags: false,
      );
      return;
    }

    // 새 가구 종류에 대해 AI 분석 실행
    state = state.copyWith(isGeneratingTags: true);

    try {
      final analysisId = await _repository.requestAnalysis(key, id);

      if (!ref.mounted || op != _operationId) return;

      final result = await _repository.pollAnalysis(
        analysisId,
        shouldContinue: () => ref.mounted && op == _operationId,
      );

      if (!ref.mounted || op != _operationId) return;

      state = state.copyWith(
        analysisId: analysisId,
        analysisStatus: result.status,
        isGeneratingTags: false,
        recommendedTags: result.tags,
        recommendedSearchQueries: result.searchQueries,
        selectedTags: {},
        errorMessage: result.status == 'COMPLETED'
            ? null
            : 'AI 분석을 완료하지 못했어요. 사진은 그대로 기록할 수 있어요.',
      );
    } catch (e) {
      if (!ref.mounted || op != _operationId) return;

      state = state.copyWith(
        isGeneratingTags: false,
        errorMessage: requestErrorMessage(e),
      );
    }
  }

  /// 사진 삭제
  void removeImage() {
    if (state.isSubmitting) return;

    _operationId++;
    _candidates = const [];
    state = const ItemUploadState();
  }

  /// 태그 선택
  void toggleTag(String tag) {
    if (state.isSubmitting) return;

    final selected = Set<String>.from(state.selectedTags);

    if (selected.contains(tag)) {
      selected.remove(tag);
    } else {
      if (selected.length >= 3) return;
      selected.add(tag);
    }

    state = state.copyWith(selectedTags: selected);
  }

  /// AI 분석 결과 신고
  Future<bool> reportAnalysis({
    required List<String> targets,
    required String reason,
  }) async {
    final analysisId = state.analysisId;

    if (!state.aiPhotoConsented ||
        analysisId == null ||
        state.analysisStatus != 'COMPLETED' ||
        state.isReporting ||
        state.hasReported) {
      return false;
    }

    state = state.copyWith(isReporting: true, clearError: true);

    try {
      await _repository.reportAnalysis(
        analysisId: analysisId,
        targets: targets,
        reason: reason,
      );

      if (!ref.mounted) return false;

      state = state.copyWith(isReporting: false, hasReported: true);

      return true;
    } catch (e) {
      if (!ref.mounted) return false;

      state = state.copyWith(
        isReporting: false,
        errorMessage: requestErrorMessage(e),
      );

      return false;
    }
  }

  /// 공통 아이템 등록
  Future<bool> submit({
    required int furnitureTypeId,
    int floorNumber = 1,
    required String memo,
    required String visibility,
    String? linkUrl,
    List<ItemExtraLink> extraLinks = const [],
  }) async {
    if (state.isSubmitting ||
        state.isCheckingConsent ||
        state.isGeneratingTags) {
      return false;
    }

    final imageKey = state.imageKey;

    // 모든 가구에서 사진 필수
    if (imageKey == null || state.isUploading) {
      state = state.copyWith(errorMessage: '사진 업로드가 완료되지 않았습니다.');
      return false;
    }

    state = state.copyWith(isSubmitting: true, clearError: true);

    try {
      final itemId = await _repository.registerItem(
        imageKey: imageKey,
        linkUrl: linkUrl?.trim().isEmpty == true ? null : linkUrl?.trim(),
        furnitureTypeId: furnitureTypeId,
        floorNumber: floorNumber,
        memo: memo,
        visibility: visibility,
        tags: state.selectedTags.toList(),
        extraLinks: extraLinks,
      );

      savedItemId = itemId;

      // AI 사진 분석 동의 계정에 한해 AI 검색어 저장
      if (ref.mounted &&
          state.aiPhotoConsented &&
          state.recommendedSearchQueries.isNotEmpty) {
        try {
          await ref
              .read(itemRecommendationStorageProvider)
              .saveSearchQueries(itemId, state.recommendedSearchQueries);
        } catch (_) {
          // 기록 성공 여부에는 영향을 주지 않음
        }
      }

      if (ref.mounted) {
        state = const ItemUploadState();
      }

      return true;
    } catch (e) {
      if (ref.mounted) {
        state = state.copyWith(
          isSubmitting: false,
          errorMessage: requestErrorMessage(e),
        );
      }

      rethrow;
    }
  }

  /// 오류 메시지 초기화
  void clearError() {
    state = state.copyWith(clearError: true);
  }

  /// 직접 입력한 태그 추가
  void addCustomTag(String value) {
    if (state.isSubmitting) return;

    final tag = value.trim().replaceAll(RegExp(r'^#+'), '').trim();

    if (tag.isEmpty) return;

    final formattedTag = '#$tag';

    if (state.recommendedTags.contains(formattedTag) ||
        state.selectedTags.length >= 3) {
      return;
    }

    state = state.copyWith(
      recommendedTags: [...state.recommendedTags, formattedTag],
      selectedTags: {...state.selectedTags, formattedTag},
    );
  }
}
