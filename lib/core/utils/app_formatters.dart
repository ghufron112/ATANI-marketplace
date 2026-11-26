import '../../models/product.dart';

int productPrice(Product product) =>
    int.tryParse(product.price.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

String formatRupiah(int amount) {
  final digits = amount.toString();
  final result = StringBuffer('Rp');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) result.write('.');
    result.write(digits[i]);
  }
  return result.toString();
}
