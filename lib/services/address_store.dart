import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/delivery_address.dart';

class AddressStore {
  AddressStore(this._preferences);

  static const _storageKey = 'delivery_addresses_v1';
  final SharedPreferences _preferences;

  List<DeliveryAddress> load() {
    final encoded = _preferences.getString(_storageKey);
    if (encoded == null || encoded.isEmpty) return const [];
    try {
      final decoded = jsonDecode(encoded) as List<dynamic>;
      final addresses = decoded
          .whereType<Map>()
          .map((item) =>
              DeliveryAddress.fromJson(Map<String, dynamic>.from(item)))
          .toList();
      addresses.sort((a, b) => b.isPrimary
          ? 1
          : a.isPrimary
              ? -1
              : 0);
      return addresses;
    } on FormatException {
      return const [];
    } on TypeError {
      return const [];
    }
  }

  Future<bool> save(DeliveryAddress address) async {
    final addresses = load();
    final isNew = addresses.every((item) => item.id != address.id);
    final makePrimary = address.isPrimary || addresses.isEmpty;
    final replacement = address.copyWith(isPrimary: makePrimary);
    final updated = [
      for (final item in addresses)
        if (item.id == address.id)
          replacement
        else
          item.copyWith(isPrimary: makePrimary ? false : item.isPrimary),
      if (isNew) replacement,
    ];
    return _write(updated);
  }

  Future<bool> setPrimary(String id) async => _write([
        for (final address in load())
          address.copyWith(isPrimary: address.id == id),
      ]);

  Future<bool> delete(String id) async {
    final remaining = load().where((address) => address.id != id).toList();
    if (remaining.isNotEmpty &&
        remaining.every((address) => !address.isPrimary)) {
      remaining[0] = remaining[0].copyWith(isPrimary: true);
    }
    return _write(remaining);
  }

  Future<bool> _write(List<DeliveryAddress> addresses) =>
      _preferences.setString(
        _storageKey,
        jsonEncode(addresses.map((address) => address.toJson()).toList()),
      );
}
