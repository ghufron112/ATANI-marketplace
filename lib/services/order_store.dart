import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/order_record.dart';

class OrderStore {
  OrderStore(this._preferences);

  static const _storageKey = 'buyer_orders_v1';
  final SharedPreferences _preferences;

  List<OrderRecord> load() {
    final value = _preferences.getString(_storageKey);
    if (value == null || value.isEmpty) return const [];
    try {
      final list = jsonDecode(value) as List<dynamic>;
      return list
          .whereType<Map>()
          .map(
              (entry) => OrderRecord.fromJson(Map<String, dynamic>.from(entry)))
          .toList(growable: false);
    } on FormatException {
      return const [];
    } on TypeError {
      return const [];
    }
  }

  Future<OrderRecord> create(OrderRecord order) async {
    final updated = [order, ...load()];
    final saved = await _preferences.setString(
      _storageKey,
      jsonEncode(updated.map((item) => item.toJson()).toList()),
    );
    if (!saved) throw StateError('Pesanan gagal disimpan.');
    return order;
  }

  Future<bool> updateStatus(String id, String status) async {
    final updated = [
      for (final order in load())
        order.id == id ? order.copyWith(status: status) : order,
    ];
    return _preferences.setString(
      _storageKey,
      jsonEncode(updated.map((item) => item.toJson()).toList()),
    );
  }
}
