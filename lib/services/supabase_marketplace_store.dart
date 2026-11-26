import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/delivery_address.dart';
import '../models/order_record.dart';
import '../models/product.dart';
import 'supabase_backend.dart';

class SupabaseMarketplaceStore {
  SupabaseClient get _client {
    final client = SupabaseBackend.client;
    if (client == null) throw StateError('Supabase belum dikonfigurasi.');
    return client;
  }

  Future<List<Product>> loadProducts() async {
    final rows = await _client
        .from('products')
        .select()
        .order('created_at', ascending: false);
    return rows.map((row) => _productFromRow(row)).toList();
  }

  Future<Product> saveProduct({
    required String name,
    required int price,
    required String unit,
    required String category,
    required double stock,
    required String description,
    required String farmer,
    required String fileName,
    required Uint8List photoBytes,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw StateError('Masuk terlebih dahulu untuk mengunggah produk.');
    }

    final extension = fileName.split('.').last.toLowerCase();
    final safeExtension =
        const {'jpg', 'jpeg', 'png', 'webp'}.contains(extension)
            ? extension
            : 'jpg';
    final contentType = switch (safeExtension) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => 'image/jpeg',
    };
    final path =
        '${user.id}/${DateTime.now().microsecondsSinceEpoch}.$safeExtension';
    await _client.storage.from('product-images').uploadBinary(
          path,
          photoBytes,
          fileOptions: FileOptions(contentType: contentType),
        );
    final imageUrl = _client.storage.from('product-images').getPublicUrl(path);
    final row = await _client
        .from('products')
        .insert({
          'seller_id': user.id,
          'farmer_name': farmer,
          'name': name,
          'price': price,
          'unit': unit,
          'category': category,
          'stock': stock,
          'description': description,
          'image_url': imageUrl,
          'approval_status': 'pending',
        })
        .select()
        .single();
    return _productFromRow(row);
  }

  Future<void> reviewProduct(String id, String status) async {
    await _client.from('products').update({
      'approval_status': status,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', id);
  }

  Future<List<DeliveryAddress>> loadAddresses() async {
    final rows = await _client
        .from('addresses')
        .select()
        .order('is_primary', ascending: false)
        .order('created_at');
    return rows
        .map((row) => DeliveryAddress(
              id: row['id'] as String,
              label: row['label'] as String,
              recipient: row['recipient'] as String,
              phone: row['phone'] as String,
              address: row['address'] as String,
              detail: row['detail'] as String? ?? '',
              isPrimary: row['is_primary'] as bool? ?? false,
            ))
        .toList();
  }

  Future<DeliveryAddress> saveAddress(DeliveryAddress address) async {
    final user = _client.auth.currentUser;
    if (user == null) throw StateError('Masuk untuk menyimpan alamat.');
    final isNew = address.id.isEmpty || !address.id.contains('-');
    final wasEmpty = (await loadAddresses()).isEmpty;
    final makePrimary = address.isPrimary || wasEmpty;
    if (makePrimary) {
      await _client
          .from('addresses')
          .update({'is_primary': false}).eq('user_id', user.id);
    }
    final values = {
      'user_id': user.id,
      'label': address.label,
      'recipient': address.recipient,
      'phone': address.phone,
      'address': address.address,
      'detail': address.detail,
      'is_primary': makePrimary,
    };
    final row = isNew
        ? await _client.from('addresses').insert(values).select().single()
        : await _client
            .from('addresses')
            .update(values)
            .eq('id', address.id)
            .select()
            .single();
    return DeliveryAddress(
      id: row['id'] as String,
      label: row['label'] as String,
      recipient: row['recipient'] as String,
      phone: row['phone'] as String,
      address: row['address'] as String,
      detail: row['detail'] as String? ?? '',
      isPrimary: row['is_primary'] as bool? ?? false,
    );
  }

  Future<void> setPrimaryAddress(String id) async {
    final user = _client.auth.currentUser;
    if (user == null) throw StateError('Sesi login tidak ditemukan.');
    await _client
        .from('addresses')
        .update({'is_primary': false}).eq('user_id', user.id);
    await _client.from('addresses').update({'is_primary': true}).eq('id', id);
  }

  Future<void> deleteAddress(String id) async {
    final selected = await _client
        .from('addresses')
        .select('is_primary')
        .eq('id', id)
        .maybeSingle();
    await _client.from('addresses').delete().eq('id', id);
    if (selected?['is_primary'] == true) {
      final remaining = await loadAddresses();
      if (remaining.isNotEmpty) await setPrimaryAddress(remaining.first.id);
    }
  }

  Future<void> createOrder(OrderRecord order) async {
    final user = _client.auth.currentUser;
    if (user == null) throw StateError('Masuk terlebih dahulu untuk memesan.');
    final subtotal = order.items.fold<int>(
      0,
      (sum, item) => sum + _price(item.product) * item.quantity,
    );
    final shipping = order.items.isEmpty ? 0 : 10000;
    final discount = subtotal >= 100000 ? 5000 : 0;
    final row = await _client
        .from('orders')
        .insert({
          'order_number': order.id,
          'buyer_id': user.id,
          'status': order.status,
          'payment_method': order.payment,
          'subtotal': subtotal,
          'shipping_cost': shipping,
          'discount': discount,
          'total': order.total,
          'delivery_recipient': order.deliveryRecipient,
          'delivery_phone': order.deliveryPhone,
          'delivery_address': order.deliveryAddress,
          'payment_proof_url': order.paymentProof ?? '',
          'notes': order.notes ?? '',
        })
        .select('id')
        .single();
    final orderId = row['id'] as String;
    if (order.items.isEmpty) return;
    await _client.from('order_items').insert(order.items
        .map((item) => {
              'order_id': orderId,
              'product_id': (item.product.id != null &&
                      item.product.id!.length == 36 &&
                      item.product.id!.contains('-'))
                  ? item.product.id
                  : null,
              'product_name': item.product.name,
              'farmer_name': item.product.farmer,
              'unit': item.product.unit,
              'quantity': item.quantity,
              'unit_price': _price(item.product),
              'image_url': item.product.image,
            })
        .toList());

    // Otomatis potong stok produk di database cloud
    for (final item in order.items) {
      final pId = item.product.id;
      if (pId != null && pId.length == 36 && pId.contains('-')) {
        try {
          await _client.rpc('decrement_product_stock', params: {
            'p_product_id': pId,
            'p_quantity': item.quantity,
          });
        } catch (_) {
          try {
            final pRow = await _client
                .from('products')
                .select('stock')
                .eq('id', pId)
                .single();
            final cur = (pRow['stock'] as num? ?? 0).toDouble();
            final nxt = (cur - item.quantity).clamp(0.0, 999999.0);
            await _client.from('products').update({'stock': nxt}).eq('id', pId);
          } catch (_) {}
        }
      }
    }
  }

  Future<String> uploadPaymentProof({
    required String orderNumber,
    required Uint8List photoBytes,
    required String fileName,
  }) async {
    final user = _client.auth.currentUser;
    final extension = fileName.split('.').last.toLowerCase();
    final safeExtension =
        const {'jpg', 'jpeg', 'png', 'webp'}.contains(extension)
            ? extension
            : 'jpg';
    final path = 'payment_proofs/${user?.id ?? 'guest'}/$orderNumber.$safeExtension';
    await _client.storage.from('product-images').uploadBinary(
          path,
          photoBytes,
          fileOptions: FileOptions(
            upsert: true,
            contentType: 'image/$safeExtension',
          ),
        );
    final url = _client.storage.from('product-images').getPublicUrl(path);
    await _client
        .from('orders')
        .update({'payment_proof_url': url})
        .eq('order_number', orderNumber);
    return url;
  }

  Future<List<OrderRecord>> loadOrders() async {
    final rows = await _client
        .from('orders')
        .select()
        .order('created_at', ascending: false);
    final result = <OrderRecord>[];
    for (final row in rows) {
      final orderId = row['id'] as String;
      final itemRows =
          await _client.from('order_items').select().eq('order_id', orderId);
      final lines = itemRows.map((item) {
        final product = Product(
          item['product_name'] as String,
          item['farmer_name'] as String,
          (item['unit_price'] as num).toInt().toString(),
          item['unit'] as String,
          item['image_url'] as String? ?? '',
          id: item['product_id'] as String?,
        );
        return OrderLine(
            product: product, quantity: (item['quantity'] as num).toInt());
      }).toList();
      result.add(OrderRecord(
        id: row['order_number'] as String,
        createdAt: DateTime.parse(row['created_at'] as String).toLocal(),
        status: row['status'] as String,
        payment: row['payment_method'] as String,
        total: (row['total'] as num).toInt(),
        deliveryRecipient: row['delivery_recipient'] as String? ?? '',
        deliveryPhone: row['delivery_phone'] as String? ?? '',
        deliveryAddress: row['delivery_address'] as String? ?? '',
        paymentProof: row['payment_proof_url'] as String?,
        notes: row['notes'] as String?,
        items: lines,
      ));
    }
    return result;
  }

  Future<void> updateOrderStatus(String orderNumber, String status) async {
    await _client
        .from('orders')
        .update({'status': status}).eq('order_number', orderNumber);
  }

  Product _productFromRow(Map<String, dynamic> row) => Product(
        row['name'] as String,
        row['farmer_name'] as String? ?? 'Petani ATANI',
        _formatPrice((row['price'] as num).toInt()),
        row['unit'] as String,
        row['image_url'] as String? ?? '',
        category: row['category'] as String? ?? 'Sayuran',
        stock: (row['stock'] as num? ?? 0).toString(),
        description: row['description'] as String? ?? '',
        id: row['id'] as String,
        approvalStatus: row['approval_status'] as String? ?? 'pending',
      );

  int _price(Product product) =>
      int.tryParse(product.price.replaceAll(RegExp(r'\D'), '')) ?? 0;

  String _formatPrice(int value) {
    final digits = value.toString();
    final out = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) out.write('.');
      out.write(digits[i]);
    }
    return out.toString();
  }
}
