import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/market_store.dart';
import '../../data/models.dart';

class ListingDetailsScreen extends ConsumerStatefulWidget {
  const ListingDetailsScreen({super.key, required this.listingId});
  final String listingId;

  @override
  ConsumerState<ListingDetailsScreen> createState() =>
      _ListingDetailsScreenState();
}

class _ListingDetailsScreenState extends ConsumerState<ListingDetailsScreen> {
  final _amount = TextEditingController();

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _snack(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<int?> _askAmount(String title) => showDialog<int>(
    context: context,
    builder: (_) => _AmountDialog(title: title),
  );

  void _agree(String bidId) {
    final reqId = ref.read(marketProvider.notifier).agreeBid(bidId);
    if (reqId != null) {
      _snack('تم الاتفاق على السعر ✔ — أكمل الصفقة من صفحة الطلب');
      context.push('/request/$reqId');
    }
  }

  @override
  Widget build(BuildContext context) {
    final market = ref.watch(marketProvider);
    final store = ref.read(marketProvider.notifier);
    final role = ref.watch(roleProvider);
    final l = market.listing(widget.listingId);
    final seller = market.sellers[l.sellerId]!;
    final status = l.statusAt(DateTime.now());
    final bids = market.bidsFor(l.id);
    final isOwner = role == Role.seller && l.sellerId == demoSellerId;
    final hasOpenBid = bids.any((b) => b.status == BidStatus.pending);
    final agreed = bids.any((b) => b.status == BidStatus.accepted);
    final canBid =
        !isOwner &&
        l.negotiable &&
        status == ListingStatus.active &&
        !hasOpenBid &&
        !agreed &&
        bids.length < Bid.maxRounds;

    return Scaffold(
      appBar: AppBar(title: Text(l.title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(l.sector.icon, color: DallalColors.clay),
                      const SizedBox(width: 8),
                      Expanded(child: Text(l.sector.nameAr)),
                      Text(
                        sar(l.price),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: DallalColors.clay,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(l.specs),
                  const SizedBox(height: 8),
                  Text(
                    '📍 ${l.city}   ${l.negotiable ? '🤝 قابل للسَّوْم' : 'السعر نهائي'}',
                  ),
                  if (status == ListingStatus.expired)
                    const Text(
                      '⏳ انتهت مدة العرض (30 يوماً)',
                      style: TextStyle(color: Colors.orange),
                    ),
                  if (status == ListingStatus.sold)
                    const Text(
                      '✔ تم بيع هذا العرض',
                      style: TextStyle(color: DallalColors.palm),
                    ),
                ],
              ),
            ),
          ),
          Card(
            child: ListTile(
              onTap: () => context.push('/seller/${seller.id}'),
              leading: TrustRing(score: market.trustOf(seller.id)),
              title: Text(seller.name),
              subtitle: Text('${seller.completedDeals} صفقة مكتملة'),
              trailing: const Icon(Icons.chevron_left),
            ),
          ),
          const SizedBox(height: 8),
          if (isOwner && status == ListingStatus.expired)
            FilledButton.icon(
              onPressed: () => store.renewListing(l.id),
              icon: const Icon(Icons.refresh),
              label: const Text('تجديد العرض 30 يوماً'),
            ),
          if (!isOwner && status == ListingStatus.active) ...[
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => context.push(
                      '/request/new',
                      extra: RequestDraft(
                        sector: l.sector,
                        title: l.title,
                        specs: l.specs,
                        budgetMax: l.price,
                      ),
                    ),
                    icon: const Icon(Icons.copy),
                    label: const Text('أبي زيّه'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('اطلب معاينة'),
                        content: const Text(
                          'مندوب الحي يعاين ويصوّر ويرسل لك تقريراً.\nالرسوم من 50 إلى 150 ر.س.\n\nالخدمة قيد الإطلاق.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: const Text('حسناً'),
                          ),
                        ],
                      ),
                    ),
                    icon: const Icon(Icons.search),
                    label: const Text('اطلب معاينة'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (canBid)
              FilledButton.icon(
                onPressed: () async {
                  final v = await _askAmount(
                    'سُم على العرض (الجولة ${bids.length + 1} من ${Bid.maxRounds})',
                  );
                  if (v == null) return;
                  if (store.placeBid(l.id, v) == null) {
                    _snack('لا يمكن إرسال السَّوْم الآن');
                  }
                },
                icon: const Icon(Icons.gavel),
                label: const Text('سُم على السعر'),
              ),
          ],
          if (bids.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('السَّوْم', style: Theme.of(context).textTheme.titleMedium),
            for (final b in bids)
              Card(
                margin: const EdgeInsets.only(top: 8),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'الجولة ${b.round}: ${sar(b.amount)} — ${_bidLabel(b)}',
                      ),
                      if (isOwner && b.status == BidStatus.pending)
                        Wrap(
                          spacing: 8,
                          children: [
                            FilledButton(
                              onPressed: () => _agree(b.id),
                              child: const Text('قبول'),
                            ),
                            OutlinedButton(
                              onPressed: () async {
                                final v = await _askAmount('سعرك المقابل');
                                if (v != null) store.counterBid(b.id, v);
                              },
                              child: const Text('سعر مقابل'),
                            ),
                            TextButton(
                              onPressed: () => store.rejectBid(b.id),
                              child: const Text('رفض'),
                            ),
                          ],
                        ),
                      if (!isOwner && b.status == BidStatus.countered)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: FilledButton(
                            onPressed: () => _agree(b.id),
                            child: Text('اقبل ${sar(b.counterAmount!)}'),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  String _bidLabel(Bid b) => _label(b);
}

/// Owns its controller so it lives until the dialog's exit animation ends.
class _AmountDialog extends StatefulWidget {
  const _AmountDialog({required this.title});
  final String title;

  @override
  State<_AmountDialog> createState() => _AmountDialogState();
}

class _AmountDialogState extends State<_AmountDialog> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: _c,
      autofocus: true,
      keyboardType: TextInputType.number,
      decoration: const InputDecoration(labelText: 'المبلغ (ر.س)'),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('إلغاء'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, int.tryParse(_c.text.trim())),
        child: const Text('إرسال'),
      ),
    ],
  );
}

String _label(Bid b) => switch (b.status) {
  BidStatus.pending => 'بانتظار رد البائع',
  BidStatus.accepted => 'تم الاتفاق ✔',
  BidStatus.rejected => 'مرفوض',
  BidStatus.countered => 'رد البائع بـ ${sar(b.counterAmount!)}',
};
