import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/network/member_api.dart';
import '../../../../core/network/request_error_message.dart';
import '../../../room/data/room_repository.dart';
import '../../data/item_recommendation_storage.dart';
import '../../data/item_repository.dart';
import '../../model/item_model.dart';

final apiClientProvider = Provider<ApiClient>((ref) {
  final client = ApiClient(
    readAccessToken: memberApi.accessToken,
    refreshAccessToken: memberApi.refreshAccessToken,
  );

  ref.onDispose(() => client.dio.close());

  return client;
});

final itemRepositoryProvider = Provider<ItemRepository>((ref) {
  return ItemRepository(ref.watch(apiClientProvider));
});

/// Recording is allowed only for a real, visible furniture entry in my room.
/// In particular, do not invent a desk ID before the server registers it.
/// 기록 화면에서 사용할 방 Repository
final recordingRoomRepositoryProvider = Provider<RoomRepository>(
  (ref) => RoomRepository(memberApi),
);
final recordingFurnitureProvider = FutureProvider.autoDispose<Map<String, int>>(
  (ref) async {
    final repo = ref.watch(recordingRoomRepositoryProvider);
    final session = await repo.api.captureSession(isActive: () => ref.mounted);

    final rooms = await repo.list('/api/v1/rooms', session: session);
    if (rooms.isEmpty) return {'box': 4};

    final furniture = await repo.furnitureForRoom(
      (rooms.first['id'] as num).toInt(),
      session: session,
    );

    final availableFurniture = {
      for (final item in furniture)
        if (!item.hidden && !item.isLocalBox) item.code: item.typeId,
    };

    // 상자는 방에 배치하지 않아도 기록할 수 있음.
    // 서버 가구 목록에 없더라도 기록 목록에는 포함한다.
    availableFurniture['box'] = 4;

    return availableFurniture;
  },
);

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
    this.isGeneratingTags = false,
    this.isSubmitting = false,
    this.recommendedTags = const [],
    this.recommendedSearchQueries = const [],
    this.selectedTags = const {},
    this.errorMessage,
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

  Future<void> selectFurniture(int id, {bool skipAnalysis = false}) async {
    final key = state.imageKey;
    if (key == null || state.isSubmitting) return;
    final op = ++_operationId;
    final candidate = skipAnalysis
        ? null
        : _candidates.where((c) => c.typeId == id).firstOrNull;
    state = state.copyWith(
      recommendedTags: candidate?.tags ?? [],
      recommendedSearchQueries: candidate?.queries ?? [],
      selectedTags: {},
      clearError: true,
      isGeneratingTags: !skipAnalysis && candidate == null,
    );
    if (skipAnalysis || candidate != null) return;
    try {
      final analysis = await _repository.requestAnalysis(key, id);
      if (!ref.mounted || op != _operationId) return;
      final result = await _repository.pollAnalysis(
        analysis,
        shouldContinue: () => ref.mounted && op == _operationId,
      );
      if (!ref.mounted || op != _operationId) return;
      state = state.copyWith(
        isGeneratingTags: false,
        recommendedTags: result.tags,
        recommendedSearchQueries: result.searchQueries,
      );
    } catch (e) {
      if (ref.mounted && op == _operationId) {
        state = state.copyWith(
          isGeneratingTags: false,
          errorMessage: requestErrorMessage(e),
        );
      }
    }
  }

  ItemRepository get _repository => ref.read(itemRepositoryProvider);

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
      // 이미지 바이트 읽기
      final imageBytes = await image.readAsBytes();

      if (!ref.mounted || operationId != _operationId) return;

      state = state.copyWith(selectedImageBytes: imageBytes);

      // 1. S3 이미지 업로드
      final imageKey = await _repository.uploadImage(imageBytes);

      if (!ref.mounted || operationId != _operationId) return;

      state = state.copyWith(
        imageKey: imageKey,
        isUploading: false,
        isGeneratingTags: !skipAnalysis,
      );
      // The image API rejects analysis requests for the box.
      if (skipAnalysis) return;

      // 2. AI 분석 요청
      final analysisId = furnitureTypeId == null
          ? await _repository.suggestFurniture(imageKey)
          : await _repository.requestAnalysis(imageKey, furnitureTypeId);

      if (!ref.mounted || operationId != _operationId) return;

      // 3. AI 분석 결과 조회
      final analysisResult = await _repository.pollAnalysis(
        analysisId,
        shouldContinue: () => operationId == _operationId,
      );

      if (!ref.mounted || operationId != _operationId) return;

      if (furnitureTypeId == null) _candidates = analysisResult.candidates;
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
        isGeneratingTags: false,
        errorMessage: requestErrorMessage(e),
      );
    }
  }

  /// 사진 삭제
  void removeImage() {
    if (state.isSubmitting) return;

    _operationId++;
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

    if (analysisId == null ||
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
    required String memo,
    required String visibility,
    String? linkUrl,
  }) async {
    if (state.isSubmitting || state.isGeneratingTags) {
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
        memo: memo,
        visibility: visibility,
        tags: state.selectedTags.toList(),
      );

      savedItemId = itemId;

      // 거울인 경우 AI 검색어 저장
      if (ref.mounted && state.recommendedSearchQueries.isNotEmpty) {
        try {
          await ref
              .read(itemRecommendationStorageProvider)
              .saveSearchQueries(itemId, state.recommendedSearchQueries);
        } catch (_) {
          // 기록 성공 여부에는 영향을 주지 않음
        }
      }

      if (ref.mounted) state = const ItemUploadState();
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
