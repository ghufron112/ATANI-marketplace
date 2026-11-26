import 'package:atani/models/product.dart';

class ChatMessage {
  final String id;
  final String senderId;
  final String senderName;
  final String recipientId;
  final String recipientName;
  final String text;
  final DateTime timestamp;
  final bool isFromBuyer;
  final Product? productAttachment;
  final String? orderIdAttachment;
  final bool isRead;

  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.recipientId,
    required this.recipientName,
    required this.text,
    required this.timestamp,
    required this.isFromBuyer,
    this.productAttachment,
    this.orderIdAttachment,
    this.isRead = true,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'sender_id': senderId,
        'sender_name': senderName,
        'recipient_id': recipientId,
        'recipient_name': recipientName,
        'text': text,
        'timestamp': timestamp.toIso8601String(),
        'is_from_buyer': isFromBuyer,
        if (productAttachment != null)
          'product_attachment': productAttachment!.toJson(),
        if (orderIdAttachment != null) 'order_id_attachment': orderIdAttachment,
        'is_read': isRead,
      };

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    Product? attachedProduct;
    if (json['product_attachment'] != null) {
      try {
        final p = Map<String, dynamic>.from(json['product_attachment'] as Map);
        attachedProduct = Product.fromJson(p);
      } catch (_) {}
    }

    return ChatMessage(
      id: json['id'] as String? ?? '',
      senderId: json['sender_id'] as String? ?? '',
      senderName: json['sender_name'] as String? ?? '',
      recipientId: json['recipient_id'] as String? ?? '',
      recipientName: json['recipient_name'] as String? ?? '',
      text: json['text'] as String? ?? '',
      timestamp: DateTime.tryParse(json['timestamp'] as String? ?? '') ??
          DateTime.now(),
      isFromBuyer: json['is_from_buyer'] as bool? ?? true,
      productAttachment: attachedProduct,
      orderIdAttachment: json['order_id_attachment'] as String?,
      isRead: json['is_read'] as bool? ?? true,
    );
  }

  ChatMessage copyWith({
    String? id,
    String? senderId,
    String? senderName,
    String? recipientId,
    String? recipientName,
    String? text,
    DateTime? timestamp,
    bool? isFromBuyer,
    Product? productAttachment,
    String? orderIdAttachment,
    bool? isRead,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      senderId: senderId ?? this.senderId,
      senderName: senderName ?? this.senderName,
      recipientId: recipientId ?? this.recipientId,
      recipientName: recipientName ?? this.recipientName,
      text: text ?? this.text,
      timestamp: timestamp ?? this.timestamp,
      isFromBuyer: isFromBuyer ?? this.isFromBuyer,
      productAttachment: productAttachment ?? this.productAttachment,
      orderIdAttachment: orderIdAttachment ?? this.orderIdAttachment,
      isRead: isRead ?? this.isRead,
    );
  }
}
