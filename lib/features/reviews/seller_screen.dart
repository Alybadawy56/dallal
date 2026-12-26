import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme.dart';
import '../../core/trust.dart';
import '../../core/widgets.dart';
import '../../data/market_store.dart';
import '../../data/models.dart';

class SellerScreen extends ConsumerWidget {
  const SellerScreen({super.key, required this.sellerId});
  final String sellerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final market = ref.watch(marketProvider);
    final seller = market.sellers[sellerId]!;
    final reviews = market.reviewsFor(sellerId);
    final score = trustScore(seller, reviews);
    final badges = badgesFor(seller, reviews);

    double avgOf(int Function(Review) f) => reviews.isEmpty
        ? 0
        : reviews.map(f).reduce((a, b) => a + b) / reviews.length;

    final axes = {
      'الجودة': avgOf((r) => r.quality),
      'مطابقة الوصف': avgOf((r) => r.accuracy),
      'الالتزام بالموعد': avgOf((r) => r.punctuality),
      'التعامل': avgOf((r) => r.conduct),
    };

    return Scaffold(
      appBar: AppBar(title: Text(seller.name)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(child: TrustRing(score: score, size: 96)),
          const SizedBox(height: 6),
          const Center(child: Text('درجة الثقة')),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [for (final b in badges) Chip(label: Text(b.labelAr))],
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  for (final e in axes.entries)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Expanded(child: Text(e.key)),
                          StarsRow(value: e.value),
                          const SizedBox(width: 6),
                          Text(e.value.toStringAsFixed(1)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'التوثيق',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  for (final v in Verification.values)
                    Row(
                      children: [
                        Icon(
                          seller.verifications.contains(v)
                              ? Icons.verified
                              : Icons.radio_button_unchecked,
                          size: 18,
                          color: seller.verifications.contains(v)
                              ? DallalColors.palm
                              : Colors.grey,
                        ),
                        const SizedBox(width: 6),
                        Text(v.labelAr),
                      ],
                    ),
                  const SizedBox(height: 6),
                  Text(
                    'صفقات مكتملة: ${seller.completedDeals} من ${seller.acceptedDeals} · '
                    'متوسط الرد: ${seller.avgResponseHours} ساعة',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'التقييمات (${reviews.length})',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          for (final r in reviews)
            Card(
              margin: const EdgeInsets.only(top: 8),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          r.reviewerName,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(width: 8),
                        StarsRow(value: r.average, size: 14),
                        const Spacer(),
                        Text(
                          DateFormat.yMMMd('ar').format(r.createdAt),
                          style: const TextStyle(fontSize: 11),
                        ),
                      ],
                    ),
                    if (r.comment.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(r.comment),
                    ],
                    if (r.sellerReply != null)
                      Container(
                        margin: const EdgeInsets.only(top: 8),
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: DallalColors.sand,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text('رد البائع: ${r.sellerReply}'),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
