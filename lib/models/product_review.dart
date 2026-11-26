class ProductReview {
  final String productName;
  final String author;
  final int rating;
  final String comment;
  final DateTime createdAt;

  const ProductReview({
    required this.productName,
    required this.author,
    required this.rating,
    required this.comment,
    required this.createdAt,
  });

  factory ProductReview.fromJson(Map<String, dynamic> json) => ProductReview(
        productName: json['productName'] as String? ?? '',
        author: json['author'] as String? ?? 'Pembeli ATANI',
        rating: (json['rating'] as num?)?.clamp(1, 5).toInt() ?? 5,
        comment: json['comment'] as String? ?? '',
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
      );

  Map<String, dynamic> toJson() => {
        'productName': productName,
        'author': author,
        'rating': rating,
        'comment': comment,
        'createdAt': createdAt.toIso8601String(),
      };
}
