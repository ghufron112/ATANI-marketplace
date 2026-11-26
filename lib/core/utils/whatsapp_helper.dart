import 'package:url_launcher/url_launcher.dart';

class WhatsAppHelper {
  /// Format nomor handphone lokal Indonesia ke format internasional (e.g. 08123... -> 628123...)
  static String formatIndonesianPhone(String rawPhone) {
    var cleaned = rawPhone.replaceAll(RegExp(r'\D'), '');
    if (cleaned.startsWith('0')) {
      cleaned = '62${cleaned.substring(1)}';
    } else if (cleaned.startsWith('8')) {
      cleaned = '62$cleaned';
    }
    return cleaned;
  }

  /// Membuka obrolan WhatsApp dengan nomor dan pesan template otomatis
  static Future<bool> openWhatsApp({
    String? phone,
    required String message,
  }) async {
    final targetPhone = (phone != null && phone.trim().isNotEmpty)
        ? phone
        : '081234567890';
    final formatted = formatIndonesianPhone(targetPhone);
    if (formatted.length < 9) return false;

    final encodedMessage = Uri.encodeComponent(message);
    final urlString = 'https://wa.me/$formatted?text=$encodedMessage';
    final uri = Uri.parse(urlString);

    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      return launched;
    } catch (_) {
      return false;
    }
  }

  /// Pesan default saat pembeli menanyakan produk
  static String productInquiryMessage({
    required String productName,
    required String farmerName,
    required String price,
    required String unit,
  }) {
    return 'Halo $farmerName, saya tertarik dengan produk hasil tani "$productName" (Rp$price/$unit) di aplikasi ATANI. Apakah stoknya masih segar dan siap dikirim?';
  }

  /// Pesan default saat pembeli menanyakan pesanan
  static String orderInquiryMessage({
    required String orderId,
    required String recipientName,
  }) {
    return 'Halo, saya $recipientName ingin menanyakan status pesanan saya di ATANI dengan nomor pesanan #$orderId. Terima kasih!';
  }

  /// Alias singkat untuk order inquiry
  static String orderInquiry({
    required String orderId,
    String? farmerName,
  }) {
    return 'Halo ${farmerName ?? "Petani ATANI"}, saya ingin menanyakan perkembangan pesanan #$orderId di aplikasi ATANI. Terima kasih!';
  }
}
