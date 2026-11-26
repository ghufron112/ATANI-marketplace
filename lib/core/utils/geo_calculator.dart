import 'dart:math' as math;

class GeoCalculator {
  // Koordinat pusat sentra pertanian Sumenep (Kecamatan Guluk-Guluk / Sumenep Kota)
  static const double defaultOriginLat = -7.0256;
  static const double defaultOriginLng = 113.5682;

  /// Menghitung jarak garis lurus (lingkaran besar) menggunakan rumus Haversine dalam Kilometer
  static double calculateDistanceKm({
    required double lat1,
    required double lon1,
    required double lat2,
    required double lon2,
  }) {
    const double earthRadiusKm = 6371.0;

    final dLat = _degreesToRadians(lat2 - lat1);
    final dLon = _degreesToRadians(lon2 - lon1);

    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_degreesToRadians(lat1)) *
            math.cos(_degreesToRadians(lat2)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);

    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusKm * c;
  }

  /// Menghitung ongkos kirim dinamis:
  /// - Base fee (ongkir dasar s.d. 3 km): Rp 6.000
  /// - Per km tambahan: Rp 1.500 / km
  /// - Jika koordinat null, gunakan tarif standar flat Rp 10.000
  static int calculateShippingFee({
    double? destLat,
    double? destLng,
    double originLat = defaultOriginLat,
    double originLng = defaultOriginLng,
  }) {
    if (destLat == null || destLng == null) {
      return 10000; // Tarif flat default jika belum menentukan titik peta
    }

    final distanceKm = calculateDistanceKm(
      lat1: originLat,
      lon1: originLng,
      lat2: destLat,
      lon2: destLng,
    );

    // Dibulatkan ke atas
    if (distanceKm <= 3.0) {
      return 6000;
    }

    final extraKm = distanceKm - 3.0;
    final totalFee = 6000 + (extraKm * 1500).round();
    // Dibulatkan ke ratusan terdekat
    return ((totalFee + 99) ~/ 100) * 100;
  }

  static double _degreesToRadians(double degrees) {
    return degrees * (math.pi / 180.0);
  }
}
