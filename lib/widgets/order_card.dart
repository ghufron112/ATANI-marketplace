import 'dart:convert';
import 'package:flutter/material.dart';

import '../core/theme/atani_theme.dart';
import '../core/utils/app_formatters.dart';
import '../models/order_record.dart';
import 'product_card.dart';

class OrderStatusBadge extends StatelessWidget {
  final String status;
  const OrderStatusBadge({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final isDone = status == 'Selesai';
    final isShipping = status == 'Dikirim';
    final background = isDone
        ? AtaniTheme.paleGreen
        : isShipping
            ? AtaniTheme.paleBlue
            : AtaniTheme.palePeach;
    final foreground = isDone
        ? AtaniTheme.darkGreen
        : isShipping
            ? AtaniTheme.blue
            : AtaniTheme.coral;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
          color: background, borderRadius: BorderRadius.circular(10)),
      child: Text(status,
          style: TextStyle(
              color: foreground, fontSize: 10, fontWeight: FontWeight.w800)),
    );
  }
}

class FilterChipsWidget extends StatelessWidget {
  final List<String> items;
  final String? selected;
  final ValueChanged<String>? onSelect;
  const FilterChipsWidget(
      {super.key, required this.items, this.selected, this.onSelect});

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
          children: items.map((x) {
        final active = x == (selected ?? items.first);
        return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ActionChip(
              onPressed: onSelect == null ? null : () => onSelect!(x),
              label: Text(x),
              backgroundColor: active ? AtaniTheme.paleGreen : Colors.white,
              side: BorderSide(
                  color: active ? AtaniTheme.paleGreen : AtaniTheme.border),
            ));
      }).toList()));
}

class SavedOrderCard extends StatelessWidget {
  final OrderRecord order;
  final VoidCallback? onTap;
  final VoidCallback? onWriteReview;

  const SavedOrderCard({
    super.key,
    required this.order,
    this.onTap,
    this.onWriteReview,
  });

  void _showPaymentProofDialog(BuildContext context) {
    final proof = order.paymentProof;
    if (proof == null || proof.isEmpty) return;

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(children: [
          Icon(Icons.receipt_long_rounded, color: AtaniTheme.green),
          SizedBox(width: 8),
          Text('Bukti Pembayaran', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        ]),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('No. Pesanan: ${order.id}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: proof.startsWith('http')
                  ? Image.network(proof, fit: BoxFit.cover)
                  : Image.memory(base64Decode(proof), fit: BoxFit.cover),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Tutup')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final firstLine = order.items.isEmpty ? null : order.items.first;
    final extraCount = order.items.length - 1;

    return Material(
      color: AtaniTheme.surface,
      borderRadius: BorderRadius.circular(AtaniTheme.radiusMd),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AtaniTheme.radiusMd),
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AtaniTheme.radiusMd),
            border: Border.all(color: AtaniTheme.border),
            boxShadow: AtaniTheme.shadow,
          ),
          child: Column(children: [
            Row(children: [
              Text(order.id,
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 12)),
              const Spacer(),
              OrderStatusBadge(status: order.status),
            ]),
            const Divider(height: 18),
            if (firstLine != null)
              Row(children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(11),
                  child: SizedBox(
                      width: 60,
                      height: 60,
                      child: ProductPhoto(product: firstLine.product)),
                ),
                const SizedBox(width: 11),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(firstLine.product.name,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(
                          '${firstLine.quantity} ${firstLine.product.unit} · ${firstLine.product.farmer}',
                          style: const TextStyle(
                              color: AtaniTheme.muted, fontSize: 11)),
                      if (extraCount > 0)
                        Text('dan $extraCount produk lainnya',
                            style: const TextStyle(
                                color: AtaniTheme.muted, fontSize: 10)),
                    ])),
                Text(formatRupiah(order.total),
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 12)),
              ]),
            if (order.deliveryAddress.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AtaniTheme.paleBlue,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(children: [
                  const Icon(Icons.location_on_rounded,
                      size: 16, color: AtaniTheme.blue),
                  const SizedBox(width: 7),
                  Expanded(
                      child: Text(
                    '${order.deliveryRecipient} · ${order.deliveryPhone}\n${order.deliveryAddress}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 10, height: 1.35),
                  )),
                ]),
              ),
            ],
            if (order.paymentProof != null && order.paymentProof!.isNotEmpty) ...[
              const SizedBox(height: 8),
              InkWell(
                onTap: () => _showPaymentProofDialog(context),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: AtaniTheme.paleGreen,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Row(children: [
                    Icon(Icons.check_circle_outline_rounded,
                        color: AtaniTheme.darkGreen, size: 15),
                    SizedBox(width: 6),
                    Text('Bukti pembayaran terlampir (Ketuk untuk melihat)',
                        style: TextStyle(
                            fontSize: 10,
                            color: AtaniTheme.darkGreen,
                            fontWeight: FontWeight.w700)),
                  ]),
                ),
              ),
            ],
            if (onWriteReview != null) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: AtaniTheme.palePeach,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(children: [
                  const Icon(Icons.star_outline_rounded,
                      color: AtaniTheme.coral, size: 19),
                  const SizedBox(width: 8),
                  const Expanded(
                      child: Text('Ulasan cepat',
                          style: TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 12))),
                  ...List.generate(
                      5,
                      (_) => const Padding(
                            padding: EdgeInsets.only(left: 2),
                            child: Icon(Icons.star_border_rounded,
                                color: AtaniTheme.coral, size: 18),
                          )),
                ]),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: onWriteReview,
                  icon: const Icon(Icons.rate_review_outlined, size: 17),
                  label: const Text('Tulis ulasan'),
                  style:
                      FilledButton.styleFrom(backgroundColor: AtaniTheme.coral),
                ),
              ),
            ],
            if (onTap != null) ...[
              const SizedBox(height: 9),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: onTap,
                  icon: Icon(
                    order.status == 'Selesai'
                        ? Icons.receipt_long_outlined
                        : Icons.location_searching_rounded,
                    size: 16,
                  ),
                  label: Text(order.status == 'Selesai'
                      ? 'Lihat detail pesanan'
                      : 'Lacak pesanan'),
                ),
              ),
            ],
            const SizedBox(height: 10),
            Row(children: [
              Text(
                  '${order.createdAt.day}/${order.createdAt.month}/${order.createdAt.year}',
                  style:
                      const TextStyle(color: AtaniTheme.muted, fontSize: 10)),
              const Spacer(),
              Text(order.payment,
                  style:
                      const TextStyle(color: AtaniTheme.muted, fontSize: 10)),
            ]),
          ]),
        ),
      ),
    );
  }
}
