import 'product.dart';

class OrderLine {
  final Product product;
  final int quantity;

  const OrderLine({required this.product, required this.quantity});

  Map<String, dynamic> toJson() => {
        'product': product.toJson(),
        'quantity': quantity,
      };

  factory OrderLine.fromJson(Map<String, dynamic> json) => OrderLine(
        product:
            Product.fromJson(Map<String, dynamic>.from(json['product'] as Map)),
        quantity: json['quantity'] as int? ?? 1,
      );
}

class OrderRecord {
  final String id;
  final DateTime createdAt;
  final String status;
  final String payment;
  final int total;
  final List<OrderLine> items;
  final String deliveryRecipient;
  final String deliveryPhone;
  final String deliveryAddress;
  final String? paymentProof;
  final String? notes;

  const OrderRecord({
    required this.id,
    required this.createdAt,
    required this.status,
    required this.payment,
    required this.total,
    required this.items,
    this.deliveryRecipient = '',
    this.deliveryPhone = '',
    this.deliveryAddress = '',
    this.paymentProof,
    this.notes,
  });

  OrderRecord copyWith({
    String? status,
    String? paymentProof,
    String? notes,
  }) => OrderRecord(
        id: id,
        createdAt: createdAt,
        status: status ?? this.status,
        payment: payment,
        total: total,
        items: items,
        deliveryRecipient: deliveryRecipient,
        deliveryPhone: deliveryPhone,
        deliveryAddress: deliveryAddress,
        paymentProof: paymentProof ?? this.paymentProof,
        notes: notes ?? this.notes,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'createdAt': createdAt.toIso8601String(),
        'status': status,
        'payment': payment,
        'total': total,
        'items': items.map((item) => item.toJson()).toList(),
        'deliveryRecipient': deliveryRecipient,
        'deliveryPhone': deliveryPhone,
        'deliveryAddress': deliveryAddress,
        'paymentProof': paymentProof,
        'notes': notes,
      };

  factory OrderRecord.fromJson(Map<String, dynamic> json) => OrderRecord(
        id: json['id'] as String? ?? '#ATN-ORDER',
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
        status: json['status'] as String? ?? 'Diproses',
        payment: json['payment'] as String? ?? 'COD',
        total: json['total'] as int? ?? 0,
        items: (json['items'] as List<dynamic>? ?? const [])
            .whereType<Map>()
            .map((item) => OrderLine.fromJson(Map<String, dynamic>.from(item)))
            .toList(growable: false),
        deliveryRecipient: json['deliveryRecipient'] as String? ?? '',
        deliveryPhone: json['deliveryPhone'] as String? ?? '',
        deliveryAddress: json['deliveryAddress'] as String? ?? '',
        paymentProof: json['paymentProof'] as String?,
        notes: json['notes'] as String?,
      );
}
