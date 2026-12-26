import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/market_store.dart';
import '../../data/models.dart';

/// «اعرض»: sellers' ready items. Expired listings are hidden from buyers.
class ListingsTab extends ConsumerWidget {
  const ListingsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final market = ref.watch(marketProvider);
    final role = ref.watch(roleProvider);
    final now = DateTime.now();
    final visible = role == Role.seller
        ? market.listings.where((l) => l.sellerId == demoSellerId).toList()
        : market.listings
              .where((l) => l.statusAt(now) == ListingStatus.active)
              .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        Text(
          role == Role.seller ? 'عروضي' : 'عروض جاهزة في نجران',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 4),
        const Text(
          'الأقسام المتاحة حالياً: تأجير المعدات والمحاصيل الزراعية',
          style: TextStyle(fontSize: 12),
        ),
        const SizedBox(height: 8),
        if (visible.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('لا توجد عروض بعد')),
          ),
        for (final l in visible) ListingTile(listing: l),
      ],
    );
  }
}

class ListingTile extends ConsumerWidget {
  const ListingTile({super.key, required this.listing, this.badge});
  final Listing listing;
  final String? badge;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final market = ref.watch(marketProvider);
    final seller = market.sellers[listing.sellerId]!;
    final status = listing.statusAt(DateTime.now());
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: () => context.push('/listing/${listing.id}'),
        leading: TrustRing(score: market.trustOf(seller.id), size: 40),
        title: Text(listing.title),
        subtitle: Text(
          [
            seller.name,
            listing.city,
            if (listing.negotiable) 'قابل للسَّوْم',
            if (status == ListingStatus.expired) '⏳ منتهي',
            if (status == ListingStatus.sold) '✔ مباع',
            ?badge,
          ].join(' · '),
        ),
        trailing: Text(
          sar(listing.price),
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            color: DallalColors.clay,
          ),
        ),
      ),
    );
  }
}
