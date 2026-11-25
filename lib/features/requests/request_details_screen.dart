import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../core/trust.dart';
import '../../core/widgets.dart';
import '../../data/market_store.dart';
import '../../data/models.dart';

enum _Sort { price, trust }

class RequestDetailsScreen extends ConsumerStatefulWidget {
  const RequestDetailsScreen({super.key, required this.requestId});
  final String requestId;

  @override
  ConsumerState<RequestDetailsScreen> createState() =>
      _RequestDetailsScreenState();
}

class _RequestDetailsScreenState extends ConsumerState<RequestDetailsScreen> {
  _Sort _sort = _Sort.price;

  @override
  Widget build(BuildContext context) {
    final market = ref.watch(marketProvider);
    final store = ref.read(marketProvider.notifier);
    final req = market.request(widget.requestId);
    int trustOf(String sellerId) =>
        trustScore(market.sellers[sellerId]!, market.reviewsFor(sellerId));

    final offers = market.offersFor(req.id)
      ..sort((a, b) => _sort == _Sort.price
          ? a.price.compareTo(b.price)
          : trustOf(b.sellerId).compareTo(trustOf(a.sellerId)));

    return Scaffold(
      appBar: AppBar(title: Text(req.title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Icon(req.sector.icon, color: DallalColors.clay),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(req.sector.nameAr,
                          overflow: TextOverflow.ellipsis),
                    ),
                    Chip(label: Text(statusLabel(req.status))),
                  ]),
                  const SizedBox(height: 8),
                  Text(req.specs),
                  const SizedBox(height: 8),
                  Text(
                      '📍 ${req.city}   💰 ${sar(req.budgetMin)} – ${sar(req.budgetMax)}'),
                  if (req.isGroup) Text('👥 طلب جماعي: ${req.groupCount} مشترك'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (req.status == RequestStatus.matched && req.mine)
            FilledButton.icon(
              onPressed: () => store.completeDeal(req.id),
              icon: const Icon(Icons.check_circle),
              label: const Text('تأكيد إتمام الصفقة'),
            ),
          if (req.status == RequestStatus.completed && req.mine && !req.reviewed)
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: DallalColors.palm),
              onPressed: () => context.push('/request/${req.id}/review'),
              icon: const Icon(Icons.star),
              label: const Text('قيّم البائع'),
            ),
          if (req.reviewed)
            const Center(child: Text('✅ شكراً، تم إرسال تقييمك')),
          const SizedBox(height: 12),
          Row(children: [
            Text('العروض (${offers.length})',
                style: Theme.of(context).textTheme.titleMedium),
            const Spacer(),
            SegmentedButton<_Sort>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: _Sort.price, label: Text('الأرخص')),
                ButtonSegment(value: _Sort.trust, label: Text('الأوثق')),
              ],
              selected: {_sort},
              onSelectionChanged: (s) => setState(() => _sort = s.first),
            ),
          ]),
          const SizedBox(height: 8),
          if (offers.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                  child: Text('لسه ما وصلت عروض.. بنبلغك أول ما يوصل عرض')),
            ),
          for (final o in offers)
            _OfferCard(
              offer: o,
              seller: market.sellers[o.sellerId]!,
              trust: trustOf(o.sellerId),
              accepted: req.acceptedOfferId == o.id,
              canAccept: req.mine && req.status == RequestStatus.open,
              onAccept: () => store.acceptOffer(req.id, o.id),
            ),
        ],
      ),
    );
  }
}

class _OfferCard extends StatelessWidget {
  const _OfferCard({
    required this.offer,
    required this.seller,
    required this.trust,
    required this.accepted,
    required this.canAccept,
    required this.onAccept,
  });

  final Offer offer;
  final Seller seller;
  final int trust;
  final bool accepted;
  final bool canAccept;
  final VoidCallback onAccept;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 8),
        shape: accepted
            ? RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: DallalColors.palm, width: 2))
            : null,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                onTap: () => context.push('/seller/${seller.id}'),
                child: Row(children: [
                  TrustRing(score: trust),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(seller.name,
                            style: const TextStyle(fontWeight: FontWeight.bold)),
                        Text('${seller.city} · ${seller.completedDeals} صفقة',
                            style: const TextStyle(fontSize: 12)),
                      ],
                    ),
                  ),
                  Text(sar(offer.price),
                      style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: DallalColors.clay)),
                ]),
              ),
              const SizedBox(height: 8),
              Text(offer.notes),
              if (canAccept)
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton(
                      onPressed: onAccept, child: const Text('اختر هذا العرض')),
                ),
              if (accepted)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text('✔ العرض المختار — تواصل مع البائع من المحادثة',
                      style: TextStyle(color: DallalColors.palm)),
                ),
            ],
          ),
        ),
      );
}
