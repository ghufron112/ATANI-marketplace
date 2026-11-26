class Product {
  final String name;
  final String farmer;
  final String price;
  final String unit;
  final String image;
  final String category;
  final String stock;
  final String description;
  final String? localImagePath;
  final String? localImageBase64;
  final String? id;
  final String approvalStatus;
  final String phone;

  const Product(
    this.name,
    this.farmer,
    this.price,
    this.unit,
    this.image, {
    this.category = 'Sayuran',
    this.stock = '25',
    this.description = '',
    this.localImagePath,
    this.localImageBase64,
    this.id,
    this.approvalStatus = 'approved',
    this.phone = '081234567890',
  });

  double get stockNumber {
    final clean = stock.replaceAll(',', '.').trim();
    return double.tryParse(clean) ?? 0.0;
  }

  bool get isOutOfStock => stockNumber <= 0;

  Product copyWith({
    String? name,
    String? farmer,
    String? price,
    String? unit,
    String? image,
    String? category,
    String? stock,
    String? description,
    String? localImagePath,
    String? localImageBase64,
    String? id,
    String? approvalStatus,
    String? phone,
  }) =>
      Product(
        name ?? this.name,
        farmer ?? this.farmer,
        price ?? this.price,
        unit ?? this.unit,
        image ?? this.image,
        category: category ?? this.category,
        stock: stock ?? this.stock,
        description: description ?? this.description,
        localImagePath: localImagePath ?? this.localImagePath,
        localImageBase64: localImageBase64 ?? this.localImageBase64,
        id: id ?? this.id,
        approvalStatus: approvalStatus ?? this.approvalStatus,
        phone: phone ?? this.phone,
      );

  factory Product.fromJson(Map<String, dynamic> json) => Product(
        json['name'] as String? ?? 'Produk Baru',
        json['farmer'] as String? ?? 'Petani ATANI',
        json['price'] as String? ?? '0',
        json['unit'] as String? ?? 'kg',
        json['image'] as String? ?? '',
        category: json['category'] as String? ?? 'Sayuran',
        stock: json['stock'] as String? ?? '0',
        description: json['description'] as String? ?? '',
        localImagePath: json['localImagePath'] as String?,
        localImageBase64: json['localImageBase64'] as String?,
        id: json['id'] as String?,
        approvalStatus: json['approvalStatus'] as String? ?? 'approved',
        phone: json['phone'] as String? ?? '081234567890',
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'farmer': farmer,
        'price': price,
        'unit': unit,
        'image': image,
        'category': category,
        'stock': stock,
        'description': description,
        'localImagePath': localImagePath,
        'localImageBase64': localImageBase64,
        'id': id,
        'approvalStatus': approvalStatus,
        'phone': phone,
      };
}
