import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:atani/models/chat_message.dart';
import 'package:atani/models/product.dart';
import 'package:atani/services/supabase_backend.dart';

class ChatStore {
  final SharedPreferences prefs;
  static const String _key = 'atani_chat_messages_v2';
  static final ValueNotifier<int> totalUnreadNotifier = ValueNotifier<int>(0);
  static final Map<String, ValueNotifier<List<ChatMessage>>> _conversationNotifiers = {};

  ChatStore(this.prefs) {
    _refreshTotalUnread();
  }

  static ValueNotifier<List<ChatMessage>> getConversationNotifier(
      String farmerName, SharedPreferences prefs) {
    if (!_conversationNotifiers.containsKey(farmerName)) {
      final store = ChatStore(prefs);
      _conversationNotifiers[farmerName] =
          ValueNotifier<List<ChatMessage>>(store.loadConversation(farmerName));
    }
    return _conversationNotifiers[farmerName]!;
  }

  List<ChatMessage> _loadAll() {
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((item) => ChatMessage.fromJson(Map<String, dynamic>.from(item as Map)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _saveAll(List<ChatMessage> list) async {
    final encoded = jsonEncode(list.map((m) => m.toJson()).toList());
    await prefs.setString(_key, encoded);
    _refreshTotalUnread();
  }

  void _refreshTotalUnread() {
    final all = _loadAll();
    final count = all.where((m) => !m.isFromBuyer && !m.isRead).length;
    totalUnreadNotifier.value = count;
  }

  /// Memuat riwayat chat dengan petani tertentu
  List<ChatMessage> loadConversation(String farmerName) {
    final all = _loadAll();
    final filtered = all.where((m) =>
        m.recipientName.toLowerCase() == farmerName.toLowerCase() ||
        m.senderName.toLowerCase() == farmerName.toLowerCase()).toList();

    // Jika percakapan baru, buat pesan sapaan awal dari petani
    if (filtered.isEmpty) {
      final welcomeMessage = ChatMessage(
        id: 'welcome_${farmerName.hashCode}_${DateTime.now().millisecondsSinceEpoch}',
        senderId: 'farmer_${farmerName.hashCode}',
        senderName: farmerName,
        recipientId: 'buyer',
        recipientName: 'Pembeli',
        text: 'Halo kak! Selamat datang di lapak hasil tani $farmerName. Hasil panen kami dipetik langsung dari kebun segar hari ini. Ada yang bisa kami bantu? 🌱',
        timestamp: DateTime.now().subtract(const Duration(minutes: 5)),
        isFromBuyer: false,
        isRead: true,
      );
      all.add(welcomeMessage);
      _saveAll(all);
      return [welcomeMessage];
    }

    filtered.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return filtered;
  }

  /// Daftar semua obrolan/inbox (ringkasan percakapan terakhir)
  List<Map<String, dynamic>> loadInboxThreads() {
    final all = _loadAll();
    final Map<String, List<ChatMessage>> grouped = {};

    for (final msg in all) {
      final otherParty = msg.isFromBuyer ? msg.recipientName : msg.senderName;
      grouped.putIfAbsent(otherParty, () => []).add(msg);
    }

    final List<Map<String, dynamic>> threads = [];
    grouped.forEach((farmer, messages) {
      messages.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      final lastMsg = messages.first;
      final unreadCount = messages.where((m) => !m.isFromBuyer && !m.isRead).length;
      threads.add({
        'farmer_name': farmer,
        'last_message': lastMsg.text,
        'timestamp': lastMsg.timestamp,
        'unread_count': unreadCount,
        'last_msg_obj': lastMsg,
      });
    });

    threads.sort((a, b) =>
        (b['timestamp'] as DateTime).compareTo(a['timestamp'] as DateTime));
    return threads;
  }

  /// Menandai semua pesan dari petani ini sebagai sudah dibaca
  Future<void> markAsRead(String farmerName) async {
    final all = _loadAll();
    bool changed = false;
    for (int i = 0; i < all.length; i++) {
      if (all[i].senderName.toLowerCase() == farmerName.toLowerCase() &&
          !all[i].isFromBuyer &&
          !all[i].isRead) {
        all[i] = all[i].copyWith(isRead: true);
        changed = true;
      }
    }
    if (changed) {
      await _saveAll(all);
      _notifyConversation(farmerName);
    }
  }

  /// Mengirim pesan dari pembeli ke petani
  Future<ChatMessage> sendMessage({
    required String farmerName,
    required String text,
    Product? attachedProduct,
    String? attachedOrderId,
  }) async {
    final buyerMessage = ChatMessage(
      id: 'msg_${DateTime.now().millisecondsSinceEpoch}',
      senderId: 'buyer',
      senderName: 'Pembeli',
      recipientId: 'farmer_${farmerName.hashCode}',
      recipientName: farmerName,
      text: text,
      timestamp: DateTime.now(),
      isFromBuyer: true,
      productAttachment: attachedProduct,
      orderIdAttachment: attachedOrderId,
      isRead: true,
    );

    final all = _loadAll();
    all.add(buyerMessage);
    await _saveAll(all);
    _notifyConversation(farmerName);

    // Sinkronisasi ke Supabase jika terhubung
    if (SupabaseBackend.isConfigured) {
      try {
        final client = Supabase.instance.client;
        await client.from('chat_messages').insert({
          'id': buyerMessage.id,
          'sender_id': buyerMessage.senderId,
          'sender_name': buyerMessage.senderName,
          'recipient_name': buyerMessage.recipientName,
          'text': buyerMessage.text,
          'created_at': buyerMessage.timestamp.toIso8601String(),
          'is_from_buyer': true,
        });
      } catch (_) {
        // Fallback offline lokal tetap berjalan aman
      }
    }

    // Simulasi respons cerdas realtime dari petani (1.5 detik)
    _triggerAutomatedFarmerReply(farmerName, text, attachedProduct);

    return buyerMessage;
  }

  void _notifyConversation(String farmerName) {
    if (_conversationNotifiers.containsKey(farmerName)) {
      _conversationNotifiers[farmerName]!.value = loadConversation(farmerName);
    }
  }

  void _triggerAutomatedFarmerReply(
      String farmerName, String buyerText, Product? product) {
    Timer(const Duration(milliseconds: 1500), () async {
      final replyText = _generateSmartReply(farmerName, buyerText, product);
      final farmerReply = ChatMessage(
        id: 'reply_${DateTime.now().millisecondsSinceEpoch}',
        senderId: 'farmer_${farmerName.hashCode}',
        senderName: farmerName,
        recipientId: 'buyer',
        recipientName: 'Pembeli',
        text: replyText,
        timestamp: DateTime.now(),
        isFromBuyer: false,
        isRead: false,
      );

      final all = _loadAll();
      all.add(farmerReply);
      await _saveAll(all);
      _notifyConversation(farmerName);
    });
  }

  String _generateSmartReply(String farmerName, String query, Product? product) {
    final lower = query.toLowerCase();
    if (lower.contains('stok') || lower.contains('segar') || lower.contains('ada')) {
      return 'Iya kak, stok ${product?.name ?? "hasil panen kami"} selalu segar baru dipetik dari kebun. Siap kami kirimkan hari ini ya kak!';
    }
    if (lower.contains('ongkir') || lower.contains('kirim') || lower.contains('kapan')) {
      return 'Pengiriman langsung diproses kurir ATANI setelah pesanan dibuat kak. Estimasi tiba dalam 1–2 hari kerja sesuai jarak alamat kakak.';
    }
    if (lower.contains('nego') || lower.contains('diskon') || lower.contains('grosir')) {
      return 'Harga yang tertera sudah harga petani langsung kak, sangat bersahabat. Kalau pesan dalam jumlah banyak (di atas 20 kg) bisa kami beri bonus ekstra komoditas segar!';
    }
    if (lower.contains('pesanan') || lower.contains('order')) {
      return 'Baik kak, pesanan kakak sudah masuk ke catatan kami dan sedang disiapkan dengan packing rapi agar tiba tetap segar. Terima kasih sudah berbelanja di ATANI!';
    }
    return 'Halo kak! Terima kasih atas pertanyaannya. Pesanan atau pertanyaan kakak sudah kami catat. Segera kami siapkan yang terbaik ya! 😊🌾';
  }
}
