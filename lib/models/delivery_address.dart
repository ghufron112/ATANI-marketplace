class DeliveryAddress {
  final String id;
  final String label;
  final String recipient;
  final String phone;
  final String address;
  final String detail;
  final bool isPrimary;
  final double? latitude;
  final double? longitude;

  const DeliveryAddress({
    required this.id,
    required this.label,
    required this.recipient,
    required this.phone,
    required this.address,
    this.detail = '',
    this.isPrimary = false,
    this.latitude,
    this.longitude,
  });

  DeliveryAddress copyWith({
    String? label,
    String? recipient,
    String? phone,
    String? address,
    String? detail,
    bool? isPrimary,
    double? latitude,
    double? longitude,
  }) =>
      DeliveryAddress(
        id: id,
        label: label ?? this.label,
        recipient: recipient ?? this.recipient,
        phone: phone ?? this.phone,
        address: address ?? this.address,
        detail: detail ?? this.detail,
        isPrimary: isPrimary ?? this.isPrimary,
        latitude: latitude ?? this.latitude,
        longitude: longitude ?? this.longitude,
      );

  factory DeliveryAddress.fromJson(Map<String, dynamic> json) =>
      DeliveryAddress(
        id: json['id'] as String? ?? '',
        label: json['label'] as String? ?? 'Rumah',
        recipient: json['recipient'] as String? ?? '',
        phone: json['phone'] as String? ?? '',
        address: json['address'] as String? ?? '',
        detail: json['detail'] as String? ?? '',
        isPrimary: json['isPrimary'] as bool? ?? false,
        latitude: (json['latitude'] as num?)?.toDouble(),
        longitude: (json['longitude'] as num?)?.toDouble(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'recipient': recipient,
        'phone': phone,
        'address': address,
        'detail': detail,
        'isPrimary': isPrimary,
        'latitude': latitude,
        'longitude': longitude,
      };
}
