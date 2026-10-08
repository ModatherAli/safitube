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

  /// Tolerant: corrupt or partially-written records produce an entry with an
  /// empty channelId, which the repository filters out instead of throwing.
  factory SavedChannel.fromJson(Map<dynamic, dynamic> json) {
    final savedAtRaw = json['savedAt'];
    return SavedChannel(
      channelId: json['channelId'] is String ? json['channelId'] as String : '',
      title: json['title'] is String ? json['title'] as String : '',
      logoUrl: json['logoUrl'] is String ? json['logoUrl'] as String : '',
      bannerUrl: json['bannerUrl'] is String ? json['bannerUrl'] as String : '',
      subscriberCount: json['subscriberCount'] is int
          ? json['subscriberCount'] as int
          : null,
      savedAt: savedAtRaw is int
          ? DateTime.fromMillisecondsSinceEpoch(savedAtRaw)
          : DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}
