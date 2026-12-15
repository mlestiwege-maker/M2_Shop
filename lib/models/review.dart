class Review {
  final String id;
  final String userName;
  final double rating;
  final String comment;
  final DateTime? createdAt;

  const Review({
    required this.id,
    required this.userName,
    required this.rating,
    required this.comment,
    this.createdAt,
  });

  factory Review.fromJson(Map<String, dynamic> json) {
    final user = json['user'];
    return Review(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      userName: user is Map
          ? (user['fullName']?.toString() ?? 'Customer')
          : 'Customer',
      rating: (json['rating'] as num?)?.toDouble() ?? 0,
      comment: json['comment']?.toString() ?? '',
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
    );
  }
}
