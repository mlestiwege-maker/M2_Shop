class ProductQuestion {
  final String id;
  final String userName;
  final String question;
  final String answer;
  final DateTime? answeredAt;
  final DateTime? createdAt;

  const ProductQuestion({
    required this.id,
    required this.userName,
    required this.question,
    this.answer = '',
    this.answeredAt,
    this.createdAt,
  });

  bool get isAnswered => answer.isNotEmpty;

  factory ProductQuestion.fromJson(Map<String, dynamic> json) => ProductQuestion(
        id: (json['_id'] ?? json['id'] ?? '').toString(),
        userName: json['userName']?.toString() ?? 'Customer',
        question: json['question']?.toString() ?? '',
        answer: json['answer']?.toString() ?? '',
        answeredAt: json['answeredAt'] != null
            ? DateTime.tryParse(json['answeredAt'].toString())
            : null,
        createdAt: json['createdAt'] != null
            ? DateTime.tryParse(json['createdAt'].toString())
            : null,
      );
}
