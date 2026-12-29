import '../../../../core/network/request_error_message.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../item/presentation/providers/item_upload_provider.dart';
import '../../data/item_detail_model.dart';
import '../../data/item_detail_repository.dart';
import '../../../item/data/item_recommendation_storage.dart';
import '../../../item/model/item_extra_link.dart';
import '../../../../core/network/member_api.dart';

final itemDetailRepositoryProvider = Provider<ItemDetailRepository>((ref) {
  return ItemDetailRepository(ref.watch(apiClientProvider));
});

/// 로그인한 사용자의 닉네임 조회
final currentMemberNicknameProvider = FutureProvider.autoDispose<String>((
  ref,
) async {
  if (!await memberApi.hasSession) return '';

  final response = await memberApi.request('GET', '/api/v1/members/me');

  final me = Map<String, dynamic>.from(response as Map);
  return me['nickname'] as String? ?? '';
});

class ItemDetailState {
  const ItemDetailState({
    this.item,
    this.isLoading = false,
    this.isDeleting = false,
    this.errorMessage,
    this.recommendations = const [],
    this.bookRecommendations = const [],
    this.searchQueries = const [],
    this.isLoadingRecommendations = false,
    this.recommendationError,
    this.hasLoadedRecommendations = false,
    this.isUpdatingVisibility = false,
    this.isUpdatingMemo = false,
    this.isUpdatingExtraLinks = false,
    this.tvRecommendations = const [],
    this.vanityRecommendations = const [],
    this.isReporting = false,
    this.hasReported = false,
    this.aiPhotoConsented = false,
    this.isAiConsentLoaded = false,
  });

  final ItemDetailModel? item;
  final bool isLoading;
  final bool isDeleting;
  final String? errorMessage;
  final List<BookRecommendationModel> bookRecommendations;
  final List<ItemRecommendationModel> recommendations;
  final List<TvRecommendationModel> tvRecommendations;
  final List<VanityRecommendationModel> vanityRecommendations;
  final List<String> searchQueries;
  final bool isLoadingRecommendations;
  final String? recommendationError;
  final bool hasLoadedRecommendations;
  final bool isUpdatingVisibility;
  final bool isUpdatingMemo;
  final bool isReporting;
  final bool hasReported;
  final bool aiPhotoConsented;
  final bool isUpdatingExtraLinks;
  final bool isAiConsentLoaded;

  ItemDetailState copyWith({
    ItemDetailModel? item,
    bool? isLoading,
    bool? isDeleting,
    String? errorMessage,
    bool clearItem = false,
    bool clearError = false,
    List<ItemRecommendationModel>? recommendations,
    List<String>? searchQueries,
    bool? isLoadingRecommendations,
    String? recommendationError,
    List<BookRecommendationModel>? bookRecommendations,
    bool clearRecommendationError = false,
    bool? hasLoadedRecommendations,
    bool? isUpdatingVisibility,
    bool? isUpdatingMemo,
    List<TvRecommendationModel>? tvRecommendations,
    List<VanityRecommendationModel>? vanityRecommendations,
    bool? isReporting,
    bool? hasReported,
    bool? aiPhotoConsented,
    bool? isUpdatingExtraLinks,
    bool? isAiConsentLoaded,
  }) {
    return ItemDetailState(
      item: clearItem ? null : item ?? this.item,
      isLoading: isLoading ?? this.isLoading,
      isDeleting: isDeleting ?? this.isDeleting,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      recommendations: recommendations ?? this.recommendations,
      bookRecommendations: bookRecommendations ?? this.bookRecommendations,
      searchQueries: searchQueries ?? this.searchQueries,
      isLoadingRecommendations:
          isLoadingRecommendations ?? this.isLoadingRecommendations,
      recommendationError: clearRecommendationError
          ? null
          : recommendationError ?? this.recommendationError,
      hasLoadedRecommendations:
          hasLoadedRecommendations ?? this.hasLoadedRecommendations,
      isUpdatingVisibility: isUpdatingVisibility ?? this.isUpdatingVisibility,
      isUpdatingMemo: isUpdatingMemo ?? this.isUpdatingMemo,
      tvRecommendations: tvRecommendations ?? this.tvRecommendations,
      vanityRecommendations:
          vanityRecommendations ?? this.vanityRecommendations,
      isReporting: isReporting ?? this.isReporting,
      hasReported: hasReported ?? this.hasReported,
      aiPhotoConsented: aiPhotoConsented ?? this.aiPhotoConsented,
      isUpdatingExtraLinks: isUpdatingExtraLinks ?? this.isUpdatingExtraLinks,
      isAiConsentLoaded: isAiConsentLoaded ?? this.isAiConsentLoaded,
    );
  }
}

final itemDetailProvider =
    NotifierProvider.autoDispose<ItemDetailNotifier, ItemDetailState>(
      ItemDetailNotifier.new,
    );

class ItemDetailNotifier extends Notifier<ItemDetailState> {
  int _requestId = 0;
  int _recommendationRequestId = 0;

  ItemDetailRepository get _repository =>
      ref.read(itemDetailRepositoryProvider);

  @override
  ItemDetailState build() {
    ref.onDispose(() {
      _requestId++;
      _recommendationRequestId++;
    });
    return const ItemDetailState();
  }

  /// 상세 화면 진입 시 최신 이미지 URL을 포함한 상세 정보를 조회한다.

  Future<void> fetchDetail(int itemId) async {
    final requestId = ++_requestId;
    _recommendationRequestId++;

    state = const ItemDetailState(isLoading: true);

    try {
      final item = await _repository.getItem(itemId);

      if (!ref.mounted || requestId != _requestId) return;

      // 상세 정보는 동의 여부와 관계없이 먼저 표시
      state = ItemDetailState(
        item: item,
        aiPhotoConsented: false,
        isAiConsentLoaded: false,
      );

      // 동의 상태는 별도로 조회
      try {
        final consentStatus = await ref.read(consentServiceProvider).load();

        if (!ref.mounted || requestId != _requestId) return;

        state = state.copyWith(
          aiPhotoConsented: consentStatus?.aiPhotoConsented == true,
          isAiConsentLoaded: true,
        );
      } catch (_) {
        // 동의 조회 실패 시 AI 분석 관련 기능만 비활성화
        if (!ref.mounted || requestId != _requestId) return;

        state = state.copyWith(
          aiPhotoConsented: false,
          isAiConsentLoaded: true,
        );
      }
    } catch (e) {
      if (!ref.mounted || requestId != _requestId) return;

      state = ItemDetailState(
        errorMessage: requestErrorMessage(e),
        aiPhotoConsented: false,
      );
    }
  }

  /// 로컬에 저장된 거울 검색어 조회

  Future<void> fetchSearchQueries(int itemId) async {
    if (!state.aiPhotoConsented || state.item?.id != itemId) {
      return;
    }

    try {
      final queries = await ItemRecommendationStorage().getSearchQueries(
        itemId,
      );

      if (!ref.mounted || !state.aiPhotoConsented || state.item?.id != itemId) {
        return;
      }

      state = state.copyWith(searchQueries: queries);
    } catch (_) {
      // 로컬 검색어 조회 실패는 상세 정보 표시와 무관함
    }
  }

  /// 냉장고 기록 기반 AI 음식 추천
  /// 냉장고 또는 책장 기록 기반 AI 추천
  Future<void> fetchRecommendations(int itemId) async {
    if (!state.aiPhotoConsented ||
        state.item?.id != itemId ||
        state.isLoadingRecommendations ||
        state.hasLoadedRecommendations ||
        state.isDeleting) {
      return;
    }

    final furnitureTypeId = state.item?.furnitureTypeId;

    if (![1, 2, 3, 5, 6].contains(furnitureTypeId)) return;

    final requestId = ++_recommendationRequestId;

    state = state.copyWith(
      isLoadingRecommendations: true,
      clearRecommendationError: true,
    );

    try {
      final response = await _repository.getRecommendations(itemId);

      if (!ref.mounted || requestId != _recommendationRequestId) return;

      switch (furnitureTypeId) {
        case 1:
          state = state.copyWith(
            searchQueries: response
                .take(3)
                .map((json) => json['query'].toString())
                .toList(),
          );
          break;

        case 2:
          state = state.copyWith(
            recommendations: response
                .take(3)
                .map((json) => ItemRecommendationModel.fromJson(json))
                .toList(),
          );
          break;

        case 3:
          state = state.copyWith(
            bookRecommendations: response
                .take(3)
                .map((json) => BookRecommendationModel.fromJson(json))
                .toList(),
          );
          break;

        case 5:
          state = state.copyWith(
            tvRecommendations: response
                .take(3)
                .map((json) => TvRecommendationModel.fromJson(json))
                .toList(),
          );
          break;

        case 6:
          state = state.copyWith(
            vanityRecommendations: response
                .take(3)
                .map((json) => VanityRecommendationModel.fromJson(json))
                .toList(),
          );
          break;
      }

      state = state.copyWith(
        isLoadingRecommendations: false,
        hasLoadedRecommendations: true,
      );
    } catch (e) {
      if (!ref.mounted || requestId != _recommendationRequestId) return;

      state = state.copyWith(
        isLoadingRecommendations: false,
        recommendationError: requestErrorMessage(e),
      );
    }
  }

  /// AI 분석 결과 신고
  Future<bool> reportAnalysis({
    required List<String> targets,
    required String reason,
  }) async {
    final analysisId = state.item?.analysisId;

    if (!state.aiPhotoConsented ||
        analysisId == null ||
        state.isReporting ||
        state.hasReported ||
        state.isDeleting) {
      return false;
    }

    state = state.copyWith(isReporting: true, clearError: true);

    try {
      await ref
          .read(itemRepositoryProvider)
          .reportAnalysis(
            analysisId: analysisId.toString(),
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

  /// 아이템 공개 여부 변경
  Future<bool> updateVisibility(int itemId, bool isPublic) async {
    if (state.isUpdatingVisibility ||
        state.isUpdatingMemo ||
        state.isUpdatingExtraLinks ||
        state.isDeleting ||
        state.item?.id != itemId) {
      return false;
    }

    final requestId = _requestId;

    state = state.copyWith(isUpdatingVisibility: true, clearError: true);

    try {
      final updatedItem = await _repository.updateVisibility(
        itemId,
        isPublic ? 'PUBLIC' : 'PRIVATE',
      );

      if (!ref.mounted || requestId != _requestId || state.item?.id != itemId) {
        return false;
      }

      state = state.copyWith(item: updatedItem, isUpdatingVisibility: false);

      return true;
    } catch (e) {
      if (!ref.mounted || requestId != _requestId || state.item?.id != itemId) {
        return false;
      }

      state = state.copyWith(
        isUpdatingVisibility: false,
        errorMessage: requestErrorMessage(e),
      );

      return false;
    }
  }

  /// 아이템 메모 수정
  Future<bool> updateMemo(int itemId, String memo) async {
    if (state.isUpdatingMemo ||
        state.isUpdatingVisibility ||
        state.isUpdatingExtraLinks ||
        state.isDeleting ||
        state.item?.id != itemId) {
      return false;
    }

    final requestId = _requestId;

    state = state.copyWith(isUpdatingMemo: true, clearError: true);

    try {
      final updatedItem = await _repository.updateMemo(itemId, memo);

      if (!ref.mounted || requestId != _requestId || state.item?.id != itemId) {
        return false;
      }

      state = state.copyWith(item: updatedItem, isUpdatingMemo: false);

      return true;
    } catch (e) {
      if (!ref.mounted || requestId != _requestId || state.item?.id != itemId) {
        return false;
      }

      state = state.copyWith(
        isUpdatingMemo: false,
        errorMessage: requestErrorMessage(e),
      );

      return false;
    }
  }

  /// TV 추가 링크 전체 목록 수정
  Future<bool> updateExtraLinks(
    int itemId,
    List<ItemExtraLink> extraLinks,
  ) async {
    if (state.isUpdatingExtraLinks ||
        state.isUpdatingMemo ||
        state.isUpdatingVisibility ||
        state.isDeleting ||
        state.item?.id != itemId) {
      return false;
    }

    if (extraLinks.length > 10) {
      state = state.copyWith(errorMessage: '추가 링크는 최대 10개까지 등록할 수 있어요.');
      return false;
    }

    final requestId = _requestId;

    state = state.copyWith(isUpdatingExtraLinks: true, clearError: true);

    try {
      final updatedItem = await _repository.updateExtraLinks(
        itemId,
        extraLinks,
      );

      if (!ref.mounted || requestId != _requestId || state.item?.id != itemId) {
        return false;
      }

      final currentItem = state.item!;

      state = state.copyWith(
        item: updatedItem.copyWith(analysisId: currentItem.analysisId),
        isUpdatingExtraLinks: false,
      );

      return true;
    } catch (e) {
      if (!ref.mounted || requestId != _requestId || state.item?.id != itemId) {
        return false;
      }

      state = state.copyWith(
        isUpdatingExtraLinks: false,
        errorMessage: requestErrorMessage(e),
      );

      return false;
    }
  }

  /// 삭제 성공 여부 반환
  Future<bool> deleteItem(int itemId) async {
    if (state.isDeleting ||
        state.isUpdatingVisibility ||
        state.isUpdatingMemo ||
        state.isUpdatingExtraLinks ||
        state.isReporting ||
        state.item?.id != itemId) {
      return false;
    }

    final requestId = _requestId;

    state = state.copyWith(isDeleting: true, clearError: true);

    try {
      await _repository.deleteItem(itemId);

      if (!ref.mounted || requestId != _requestId || state.item?.id != itemId) {
        return true;
      }

      _requestId++;
      _recommendationRequestId++;

      state = const ItemDetailState();
      return true;
    } catch (e) {
      if (!ref.mounted || requestId != _requestId || state.item?.id != itemId) {
        return false;
      }

      state = state.copyWith(
        isDeleting: false,
        errorMessage: requestErrorMessage(e),
      );

      return false;
    }
  }
}
