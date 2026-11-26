import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/product.dart';

class ProductStore {
  ProductStore(this._preferences);

  static const _storageKey = 'seller_products_v1';
  final SharedPreferences _preferences;

  List<Product> load() {
    final encoded = _preferences.getString(_storageKey);
    if (encoded == null || encoded.isEmpty) return const [];
    try {
      final decoded = jsonDecode(encoded) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(Product.fromJson)
          .toList(growable: false);
    } on FormatException {
      return const [];
    } on TypeError {
      return const [];
    }
  }

  Future<Product> save({
    required String name,
    required String price,
    required String unit,
    required String category,
    required String stock,
    required String description,
    required String farmer,
    required String? photoPath,
    required Uint8List photoBytes,
  }) async {
    String? savedPhotoPath;
    String? savedPhotoBase64;
    if (kIsWeb) {
      savedPhotoBase64 = base64Encode(photoBytes);
    } else if (photoPath != null) {
      final documents = await getApplicationDocumentsDirectory();
      final photoDirectory =
          Directory('${documents.path}/atani/product_photos');
      await photoDirectory.create(recursive: true);
      final extension = photoPath.split('.').last.toLowerCase();
      final safeExtension =
          RegExp(r'^[a-z0-9]{2,5}$').hasMatch(extension) ? extension : 'jpg';
      final destination = File(
        '${photoDirectory.path}/${DateTime.now().microsecondsSinceEpoch}.$safeExtension',
      );
      await File(photoPath).copy(destination.path);
      savedPhotoPath = destination.path;
    }

    final product = Product(
      name,
      farmer,
      price,
      unit,
      '',
      category: category,
      stock: stock,
      description: description,
      localImagePath: savedPhotoPath,
      localImageBase64: savedPhotoBase64,
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      approvalStatus: 'pending',
    );
    final products = [...load(), product];
    final written = await _preferences.setString(
      _storageKey,
      jsonEncode(products.map((item) => item.toJson()).toList()),
    );
    if (!written) throw const FileSystemException('Produk gagal disimpan.');
    return product;
  }

  Future<bool> setApprovalStatus(String productId, String status) async {
    final products = load().map((product) {
      if (product.id != productId) return product;
      return Product(
        product.name,
        product.farmer,
        product.price,
        product.unit,
        product.image,
        category: product.category,
        stock: product.stock,
        description: product.description,
        localImagePath: product.localImagePath,
        localImageBase64: product.localImageBase64,
        id: product.id,
        approvalStatus: status,
      );
    }).toList();
    return _preferences.setString(
      _storageKey,
      jsonEncode(products.map((product) => product.toJson()).toList()),
    );
  }

  static const _stockOverridesKey = 'product_stock_overrides_v1';

  Map<String, double> loadStockOverrides() {
    final raw = _preferences.getString(_stockOverridesKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, (v as num).toDouble()));
    } catch (_) {
      return {};
    }
  }

  Future<void> deductStock(String productName, double quantity) async {
    final overrides = loadStockOverrides();
    final current = overrides[productName] ?? 25.0;
    final next = (current - quantity).clamp(0.0, 999999.0);
    overrides[productName] = next;
    await _preferences.setString(_stockOverridesKey, jsonEncode(overrides));

    final currentSellerProducts = load();
    if (currentSellerProducts.any((p) => p.name == productName || p.id == productName)) {
      final updated = currentSellerProducts.map((p) {
        if (p.name == productName || p.id == productName) {
          final cur = p.stockNumber;
          final nxt = (cur - quantity).clamp(0.0, 999999.0);
          final formatted = nxt % 1 == 0 ? nxt.toInt().toString() : nxt.toStringAsFixed(1);
          return p.copyWith(stock: formatted);
        }
        return p;
      }).toList();
      await _preferences.setString(
        _storageKey,
        jsonEncode(updated.map((p) => p.toJson()).toList()),
      );
    }
  }

  double getAdjustedStock(Product product) {
    final overrides = loadStockOverrides();
    if (overrides.containsKey(product.name)) {
      return overrides[product.name]!;
    }
    return product.stockNumber;
  }
}
