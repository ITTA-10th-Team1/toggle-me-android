import '../../../core/network/api_client.dart';
import 'item_detail_model.dart';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../item/model/item_extra_link.dart';

class ItemDetailRepository {
  ItemDetailRepository(this._apiClient);

  final ApiClient _apiClient;

  /// 아이템 상세 조회
  Future<ItemDetailModel> getItem(int itemId) async {
    final response = await _apiClient.dio.get('/api/v1/items/$itemId');

    return ItemDetailModel.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }

  /// 아이템 삭제
  /// 성공 시 서버가 204 No Content를 반환한다.
  Future<void> deleteItem(int itemId) async {
    await _apiClient.dio.delete('/api/v1/items/$itemId');
  }

  Future<List<Map<String, dynamic>>> getRecommendations(int itemId) async {
    try {
      final response = await _apiClient.dio.post(
        '/api/v1/items/$itemId/recommendations',
      );

      debugPrint('[AI 추천] statusCode: ${response.statusCode}');
      debugPrint('[AI 추천] response: ${response.data}');

      return (response.data as List<dynamic>)
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
    } on DioException catch (e) {
      debugPrint('[AI 추천] 요청 실패');
      debugPrint('[AI 추천] statusCode: ${e.response?.statusCode}');
      debugPrint('[AI 추천] response: ${e.response?.data}');
      debugPrint('[AI 추천] message: ${e.message}');
      rethrow;
    } catch (e) {
      debugPrint('[AI 추천] 응답 처리 오류: $e');
      rethrow;
    }
  }

  Future<ItemDetailModel> updateExtraLinks(
    int itemId,
    List<ItemExtraLink> extraLinks,
  ) async {
    final response = await _apiClient.dio.patch(
      '/api/v1/items/$itemId',
      data: {
        'extraLinks': extraLinks
            .map((link) => {'url': link.url, 'memo': link.memo})
            .toList(),
      },
    );

    return ItemDetailModel.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }

  Future<ItemDetailModel> updateVisibility(
    int itemId,
    String visibility,
  ) async {
    final response = await _apiClient.dio.patch(
      '/api/v1/items/$itemId',
      data: {'visibility': visibility},
    );

    return ItemDetailModel.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }

  /// 아이템 메모를 수정한다.
  Future<ItemDetailModel> updateMemo(int itemId, String memo) async {
    final response = await _apiClient.dio.patch(
      '/api/v1/items/$itemId',
      data: {'memo': memo},
    );

    return ItemDetailModel.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }
}
