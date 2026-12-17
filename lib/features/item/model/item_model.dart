class ImageUploadResult {
  const ImageUploadResult({
    required this.uploadUrl,
    required this.imageKey,
    required this.headers,
  });

  final String uploadUrl;
  final String imageKey;
  final Map<String, String> headers;

  factory ImageUploadResult.fromJson(Map<String, dynamic> json) {
    final rawHeaders = json['headers'] as Map? ?? {};

    return ImageUploadResult(
      uploadUrl: json['uploadUrl'] as String,
      imageKey: json['imageKey'] as String,
      headers: rawHeaders.map(
        (key, value) => MapEntry(key.toString(), value.toString()),
      ),
    );
  }
}

class ImageAnalysisResult {
  const ImageAnalysisResult({required this.analysisId});

  final String analysisId;

  factory ImageAnalysisResult.fromJson(Map<String, dynamic> json) {
    return ImageAnalysisResult(analysisId: json['analysisId'].toString());
  }
}

class FurnitureCandidate {
  const FurnitureCandidate(this.typeId, this.tags, this.queries);
  final int typeId;
  final List<String> tags, queries;
}

class ImageAnalysisStatus {
  const ImageAnalysisStatus({
    required this.status,
    this.tags = const [],
    this.searchQueries = const [],
    this.candidates = const [],
  });

  final String status;
  final List<String> tags;
  final List<String> searchQueries;
  final List<FurnitureCandidate> candidates;

  factory ImageAnalysisStatus.fromJson(Map<String, dynamic> json) {
    final result = json['result'] as Map<String, dynamic>?;

    final rawTags = result?['tags'] as List<dynamic>? ?? [];
    final rawSearchQueries = result?['searchQueries'] as List<dynamic>? ?? [];

    return ImageAnalysisStatus(
      candidates: [
        for (final candidate in (result?['candidates'] as List? ?? const []))
          if (candidate is Map && candidate['furnitureTypeId'] is num)
            FurnitureCandidate(
              (candidate['furnitureTypeId'] as num).toInt(),
              (candidate['tags'] as List? ?? const [])
                  .whereType<String>()
                  .toList(),
              (candidate['searchQueries'] as List? ?? const [])
                  .whereType<String>()
                  .toList(),
            ),
      ],
      status: json['status'] as String? ?? 'FAILED',
      tags: rawTags.map((tag) => tag.toString()).toList(),
      searchQueries: rawSearchQueries.map((query) => query.toString()).toList(),
    );
  }
}
