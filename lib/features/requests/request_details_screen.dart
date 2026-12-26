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
    final role = ref.watch(roleProvider);
    final isBuyer = role == Role.buyer && req.mine;
    final accepted = market.acceptedOffer(req.id);
    final isChosenSeller =
        role == Role.seller && accepted?.sellerId == demoSellerId;
    int trustOf(String sellerId) =>
        trustScore(market.sellers[sellerId]!, market.reviewsFor(sellerId));

    final offers = market.offersFor(req.id)
      ..sort(
        (a, b) => _sort == _Sort.price
            ? a.price.compareTo(b.price)
            : trustOf(b.sellerId).compareTo(trustOf(a.sellerId)),
      );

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
                  Row(
                    children: [
                      Icon(req.sector.icon, color: DallalColors.clay),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          req.sector.nameAr,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Chip(label: Text(statusLabel(req.status))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(req.specs),
                  const SizedBox(height: 8),
                  Text(
                    '📍 ${req.city}   💰 ${sar(req.budgetMin)} – ${sar(req.budgetMax)}',
                  ),
                  if (req.isGroup)
                    Text('👥 طلب جماعي: ${req.groupCount} مشترك'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (accepted != null && (isBuyer || isChosenSeller))
            _ContactCard(
              requestId: req.id,
              isBuyer: isBuyer,
              fee: req.sector.offerFeeSar,
            ),
          if (req.status == RequestStatus.matched && isBuyer)
            FilledButton.icon(
              onPressed: () => store.completeDeal(req.id),
              icon: const Icon(Icons.check_circle),
              label: const Text('تأكيد إتمام الصفقة'),
            ),
          if (req.status == RequestStatus.completed && isBuyer && !req.reviewed)
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: DallalColors.palm),
              onPressed: () => context.push('/request/${req.id}/review'),
              icon: const Icon(Icons.star),
              label: const Text('قيّم البائع'),
            ),
          if (req.reviewed)
            const Center(child: Text('✅ شكراً، تم إرسال تقييمك')),
          const SizedBox(height: 12),
          if (role == Role.seller)
            _SellerOfferSection(request: req)
          else ...[
            Row(
              children: [
                Text(
                  'العروض (${offers.length})',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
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
              ],
            ),
            const SizedBox(height: 8),
            if (offers.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(
                  child: Text('لسه ما وصلت عروض.. بنبلغك أول ما يوصل عرض'),
                ),
              ),
            for (final o in offers)
              _OfferCard(
                offer: o,
                seller: market.sellers[o.sellerId]!,
                trust: trustOf(o.sellerId),
                accepted: req.acceptedOfferId == o.id,
                canAccept: isBuyer && req.status == RequestStatus.open,
                onAccept: () => store.acceptOffer(req.id, o.id),
              ),
          ],
        ],
      ),
    );
  }
}

/// Seller view of a request: only their own offer, never competitors'
/// prices or count. Lets them offer once while the request is open.
class _SellerOfferSection extends ConsumerStatefulWidget {
  const _SellerOfferSection({required this.request});
  final BuyRequest request;

  @override
  ConsumerState<_SellerOfferSection> createState() =>
      _SellerOfferSectionState();
}

class _SellerOfferSectionState extends ConsumerState<_SellerOfferSection> {
  final _price = TextEditingController();
  final _notes = TextEditingController();

  @override
  void dispose() {
    _price.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _send() {
    final price = int.tryParse(_price.text.trim()) ?? 0;
    final id = ref
        .read(marketProvider.notifier)
        .sendOffer(
          requestId: widget.request.id,
          sellerId: demoSellerId,
          price: price,
          notes: _notes.text.trim(),
        );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          id == null
              ? 'لا يمكن إرسال العرض: تحقق من السعر أو التوثيق المطلوب'
              : 'تم إرسال عرضك ✔ — ستُبلَّغ إذا اختارك المشتري',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final market = ref.watch(marketProvider);
    final req = widget.request;
    final seller = market.sellers[demoSellerId]!;
    final mine = market
        .offersFor(req.id)
        .where((o) => o.sellerId == demoSellerId)
        .firstOrNull;

    if (mine != null) {
      final chosen = req.acceptedOfferId == mine.id;
      return Card(
        child: ListTile(
          leading: Icon(
            chosen ? Icons.check_circle : Icons.local_offer,
            color: chosen ? DallalColors.palm : DallalColors.clay,
          ),
          title: Text('عرضك: ${sar(mine.price)}'),
          subtitle: Text(
            [
              if (mine.notes.isNotEmpty) mine.notes,
              chosen
                  ? 'اختارك المشتري'
                  : req.status == RequestStatus.open
                  ? 'بانتظار قرار المشتري'
                  : 'اختار المشتري عرضاً آخر',
            ].join('\n'),
          ),
        ),
      );
    }
    if (req.status != RequestStatus.open) {
      return const Center(child: Text('هذا الطلب لم يعد يستقبل عروضاً'));
    }
    if (!seller.canWorkIn(req.sector)) {
      return Card(
        child: ListTile(
          leading: const Icon(Icons.verified_user),
          title: const Text('هذا القسم يتطلب توثيقاً'),
          subtitle: Text(
            req.sector.requiredVerifications.map((v) => v.labelAr).join('، '),
          ),
        ),
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('قدّم عرضك', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            TextField(
              controller: _price,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'سعرك (ر.س)'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _notes,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'تفاصيل العرض',
                helperText: 'لا تكتب رقم جوال أو رابط؛ يظهر رقمك بعد اختيارك',
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'إرسال العرض مجاني. إذا اختارك المشتري تدفع ${req.sector.offerFeeSar} ر.س لفتح التواصل.',
              style: const TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 8),
            FilledButton(onPressed: _send, child: const Text('أرسل العرض')),
          ],
        ),
      ),
    );
  }
}

/// Contact gate (DESIGN.md 10.2): the phone appears only after the buyer
/// picked the offer and the seller paid the unlock fee or has a plan.
class _ContactCard extends ConsumerWidget {
  const _ContactCard({
    required this.requestId,
    required this.isBuyer,
    required this.fee,
  });

  final String requestId;
  final bool isBuyer;
  final int fee;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final market = ref.watch(marketProvider);
    final open = market.contactOpen(requestId);
    final phone = isBuyer
        ? market.sellerPhoneFor(requestId)
        : market.buyerPhoneFor(requestId, demoSellerId);

    return Card(
      color: DallalColors.sand,
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  open ? Icons.lock_open : Icons.lock,
                  color: DallalColors.palm,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    open
                        ? '${isBuyer ? 'جوال البائع' : 'جوال المشتري'}: $phone'
                        : isBuyer
                        ? 'يظهر رقم البائع بعد تأكيده للطلب'
                        : 'المشتري اختار عرضك! افتح التواصل برسوم $fee ر.س',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (!open && !isBuyer)
              FilledButton.icon(
                onPressed: () {
                  ref
                      .read(marketProvider.notifier)
                      .unlockContact(requestId, demoSellerId);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('تم الدفع (تجريبي) وفتح التواصل ✔'),
                    ),
                  );
                },
                icon: const Icon(Icons.payments),
                label: Text('ادفع $fee ر.س وافتح التواصل'),
              ),
            OutlinedButton.icon(
              onPressed: () => context.push('/request/$requestId/chat'),
              icon: const Icon(Icons.chat),
              label: const Text('المحادثة'),
            ),
          ],
        ),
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
            side: const BorderSide(color: DallalColors.palm, width: 2),
          )
        : null,
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => context.push('/seller/${seller.id}'),
            child: Row(
              children: [
                TrustRing(score: trust),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        seller.name,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        '${seller.city} · ${seller.completedDeals} صفقة',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
                Text(
                  sar(offer.price),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: DallalColors.clay,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(offer.notes),
          if (canAccept)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                onPressed: onAccept,
                child: const Text('اختر هذا العرض'),
              ),
            ),
          if (accepted)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                '✔ العرض المختار — تواصل مع البائع من المحادثة',
                style: TextStyle(color: DallalColors.palm),
              ),
            ),
        ],
      ),
    ),
  );
}
