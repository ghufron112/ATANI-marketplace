import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/product_review.dart';

class ReviewStore {
  ReviewStore(this._preferences);

  static const _storageKey = 'product_reviews_v1';
  final SharedPreferences _preferences;

  List<ProductReview> load() {
    final value = _preferences.getString(_storageKey);
    if (value == null || value.isEmpty) return const [];
    try {
      final list = jsonDecode(value) as List<dynamic>;
      return list
          .whereType<Map>()
          .map((entry) =>
              ProductReview.fromJson(Map<String, dynamic>.from(entry)))
          .toList(growable: false);
    } on FormatException {
      return const [];
    } on TypeError {
      return const [];
    }
  }

  List<ProductReview> forProduct(String productName) => load()
      .where((review) => review.productName == productName)
      .toList(growable: false);

  Future<bool> add(ProductReview review) async {
    final updated = [review, ...load()];
    return _preferences.setString(
      _storageKey,
      jsonEncode(updated.map((item) => item.toJson()).toList()),
    );
  }
}
