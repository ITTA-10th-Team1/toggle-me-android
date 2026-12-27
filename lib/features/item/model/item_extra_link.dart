class ItemExtraLink {
  const ItemExtraLink({required this.url, this.memo});

  final String url;
  final String? memo;

  factory ItemExtraLink.fromJson(Map<String, dynamic> json) {
    return ItemExtraLink(
      url: json['url']?.toString() ?? '',
      memo: json['memo']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {'url': url, 'memo': memo};
  }
}
