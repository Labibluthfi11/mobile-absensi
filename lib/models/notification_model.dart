class NotificationModel {
  final int id;
  final String title;
  final String message; // Isi notifikasi
  final String type;

  // Perubahan 1: targetPage dijadikan nullable (String?)
  // karena di DB Laravel menggunakan nullable()
  final String? targetPage;

  // Perubahan 2: targetId (ID pengajuan yang ditolak) ditambahkan, nullable (int?)
  final int? targetId;
  final bool hasInvalidTargetId;

  final bool isRead;
  final DateTime createdAt;

  NotificationModel({
    required this.id,
    required this.title,
    required this.message,
    required this.type,
    this.targetPage, // Tidak perlu 'required' karena nullable
    this.targetId, // Tidak perlu 'required' karena nullable
    this.hasInvalidTargetId = false,
    required this.isRead,
    required this.createdAt,
  });

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    final rawTargetId = json['target_id'];
    final targetId = _parseTargetId(rawTargetId);
    return NotificationModel(
      id: json['id'] as int,
      title: json['title'] as String,
      message: json['message'] as String,
      type: json['type'] as String,
      targetPage: json['target_page'] as String?,

      // ✅ FIX: handle kalau target_id dikirim sebagai String dari backend
      targetId: targetId,
      hasInvalidTargetId:
          rawTargetId != null && (targetId == null || targetId <= 0),

      isRead: json['is_read'] == 1,
      createdAt: DateTime.parse(json['created_at']),
    );
  }
}

int? _parseTargetId(Object? value) {
  if (value is int) return value;
  if (value is num && value.isFinite && value == value.roundToDouble()) {
    return value.toInt();
  }
  if (value is String) return int.tryParse(value.trim());
  return null;
}
