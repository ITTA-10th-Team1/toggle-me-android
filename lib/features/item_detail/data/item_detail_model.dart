import '../../item/model/item_extra_link.dart';

class ItemDetailModel {
  const ItemDetailModel({
    required this.id,
    required this.furnitureTypeId,
    required this.recordedOn,
    required this.imageUrl,
    this.memo,
    this.linkUrl,
    this.linkTitle,
    this.extraLinks = const [],
    required this.visibility,
    required this.tags,
    required this.createdAt,
    this.analysisId,
  });

  final int id;
  final int furnitureTypeId;
  final String recordedOn;
  final String imageUrl;
  final String? memo;
  final String? linkUrl;
  final String? linkTitle;
  final String visibility;
  final List<String> tags;
  final DateTime createdAt;
  final int? analysisId;
  final List<ItemExtraLink> extraLinks;

  bool get isPublic => visibility.toUpperCase() == 'PUBLIC';

  ItemDetailModel copyWith({int? analysisId}) {
    return ItemDetailModel(
      id: id,
      furnitureTypeId: furnitureTypeId,
      recordedOn: recordedOn,
      imageUrl: imageUrl,
      memo: memo,
      linkUrl: linkUrl,
      linkTitle: linkTitle,
      extraLinks: extraLinks,
      visibility: visibility,
      tags: tags,
      createdAt: createdAt,
      analysisId: analysisId ?? this.analysisId,
    );
  }

  factory ItemDetailModel.fromJson(Map<String, dynamic> json) {
    return ItemDetailModel(
      id: (json['id'] as num).toInt(),
      furnitureTypeId: (json['furnitureTypeId'] as num).toInt(),
      recordedOn: json['recordedOn']?.toString() ?? '',
      imageUrl: json['imageUrl']?.toString() ?? '',
      memo: json['memo']?.toString(),
      linkUrl: json['linkUrl']?.toString(),
      linkTitle: json['linkTitle']?.toString(),
      extraLinks: (json['extraLinks'] as List<dynamic>? ?? [])
          .map(
            (link) =>
                ItemExtraLink.fromJson(Map<String, dynamic>.from(link as Map)),
          )
          .toList(),
      visibility: json['visibility']?.toString() ?? 'PRIVATE',
      tags: (json['tags'] as List<dynamic>? ?? [])
          .map((tag) => tag.toString())
          .toList(),
      createdAt: DateTime.parse(json['createdAt'].toString()),
      analysisId: (json['analysisId'] as num?)?.toInt(),
    );
  }
}

/// 냉장고 추천 모델
class ItemRecommendationModel {
  const ItemRecommendationModel({required this.name, required this.imageUrl});

  final String name;
  final String imageUrl;

  factory ItemRecommendationModel.fromJson(Map<String, dynamic> json) {
    return ItemRecommendationModel(
      name: json['name']?.toString() ?? '',
      imageUrl: json['imageUrl']?.toString() ?? '',
    );
  }
}

/// 책장 추천 모델
class BookRecommendationModel {
  const BookRecommendationModel({
    required this.title,
    required this.authors,
    required this.thumbnail,
    this.url,
  });

  final String title;
  final List<String> authors;
  final String thumbnail;
  final String? url;

  factory BookRecommendationModel.fromJson(Map<String, dynamic> json) {
    return BookRecommendationModel(
      title: json['title']?.toString() ?? '',
      authors: (json['authors'] as List<dynamic>? ?? [])
          .map((author) => author.toString())
          .toList(),
      thumbnail: json['thumbnail']?.toString() ?? '',
      url: json['url']?.toString(),
    );
  }
}

/// TV 추천 모델
class TvRecommendationModel {
  const TvRecommendationModel({required this.title, this.imageUrl});

  final String title;
  final String? imageUrl;

  factory TvRecommendationModel.fromJson(Map<String, dynamic> json) {
    return TvRecommendationModel(
      title: json['title']?.toString() ?? '',
      imageUrl: json['imageUrl']?.toString(),
    );
  }
}

/// 화장대 추천 모델
class VanityRecommendationModel {
  const VanityRecommendationModel({required this.name, this.imageUrl});

  final String name;
  final String? imageUrl;

  factory VanityRecommendationModel.fromJson(Map<String, dynamic> json) {
    return VanityRecommendationModel(
      name: json['name']?.toString() ?? '',
      imageUrl: json['imageUrl']?.toString(),
    );
  }
}
