class AppNotification {
  final int id;
  final String category; // 'notification' | 'message'
  final String type; // 'transaction' | 'topup' | 'security' | 'promo' | 'system'
  final String title;
  final String body;
  final Map<String, dynamic> meta;
  final bool isRead;
  final DateTime? createdAt;

  const AppNotification({
    required this.id,
    required this.category,
    required this.type,
    required this.title,
    required this.body,
    this.meta = const {},
    this.isRead = false,
    this.createdAt,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    final rawMeta = json['meta'];
    return AppNotification(
      id: (json['id'] as num).toInt(),
      category: json['category']?.toString() ?? 'notification',
      type: json['type']?.toString() ?? 'system',
      title: json['title']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
      meta: rawMeta is Map<String, dynamic>
          ? rawMeta
          : (rawMeta is Map
                ? Map<String, dynamic>.from(rawMeta)
                : const {}),
      isRead: json['is_read'] == true,
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'category': category,
    'type': type,
    'title': title,
    'body': body,
    'meta': meta,
    'is_read': isRead,
    'created_at': createdAt?.toIso8601String(),
  };

  AppNotification copyWith({bool? isRead}) {
    return AppNotification(
      id: id,
      category: category,
      type: type,
      title: title,
      body: body,
      meta: meta,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt,
    );
  }
}
