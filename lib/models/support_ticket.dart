class TicketReply {
  final String message;
  final String authorName;
  final String authorRole;
  final DateTime? createdAt;

  const TicketReply({
    required this.message,
    this.authorName = '',
    this.authorRole = 'customer',
    this.createdAt,
  });

  factory TicketReply.fromJson(Map<String, dynamic> json) => TicketReply(
        message: json['message']?.toString() ?? '',
        authorName: json['authorName']?.toString() ?? '',
        authorRole: json['authorRole']?.toString() ?? 'customer',
        createdAt: json['createdAt'] != null
            ? DateTime.tryParse(json['createdAt'].toString())
            : null,
      );
}

class SupportTicket {
  final String id;
  final String subject;
  final String category;
  final String status;
  final List<TicketReply> replies;
  final DateTime? createdAt;

  const SupportTicket({
    required this.id,
    required this.subject,
    this.category = 'other',
    this.status = 'open',
    this.replies = const [],
    this.createdAt,
  });

  factory SupportTicket.fromJson(Map<String, dynamic> json) => SupportTicket(
        id: (json['_id'] ?? json['id'] ?? '').toString(),
        subject: json['subject']?.toString() ?? '',
        category: json['category']?.toString() ?? 'other',
        status: json['status']?.toString() ?? 'open',
        replies: (json['replies'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(TicketReply.fromJson)
            .toList(),
        createdAt: json['createdAt'] != null
            ? DateTime.tryParse(json['createdAt'].toString())
            : null,
      );
}
