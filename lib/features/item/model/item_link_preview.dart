class ItemLinkPreview {
  const ItemLinkPreview({
    required this.url,
    required this.thumbnailUrl,
    required this.tags,
    this.title,
    this.channel,
  });

  final String url;
  final String? title;
  final String? channel;
  final String thumbnailUrl;
  final List<String> tags;

  factory ItemLinkPreview.fromJson(Map<String, dynamic> json) {
    return ItemLinkPreview(
      url: json['url'] as String,
      title: json['title'] as String?,
      channel: json['channel'] as String?,
      thumbnailUrl: json['thumbnailUrl'] as String,
      tags: (json['tags'] as List<dynamic>? ?? []).whereType<String>().toList(),
    );
  }
}
