class SavedChannel {
  const SavedChannel({
    required this.channelId,
    required this.title,
    required this.logoUrl,
    required this.bannerUrl,
    this.subscriberCount,
    required this.savedAt,
  });

  final String channelId;
  final String title;
  final String logoUrl;
  final String bannerUrl;
  final int? subscriberCount;
  final DateTime savedAt;

  Map<String, dynamic> toJson() => {
        'channelId': channelId,
        'title': title,
        'logoUrl': logoUrl,
        'bannerUrl': bannerUrl,
        'subscriberCount': subscriberCount,
        'savedAt': savedAt.millisecondsSinceEpoch,
      };

  factory SavedChannel.fromJson(Map<dynamic, dynamic> json) {
    return SavedChannel(
      channelId: json['channelId'] as String,
      title: json['title'] as String,
      logoUrl: json['logoUrl'] as String? ?? '',
      bannerUrl: json['bannerUrl'] as String? ?? '',
      subscriberCount: json['subscriberCount'] as int?,
      savedAt: DateTime.fromMillisecondsSinceEpoch(json['savedAt'] as int),
    );
  }
}