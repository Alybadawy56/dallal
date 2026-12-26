import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/market_store.dart';
import '../../data/models.dart';
import '../listings/listings_tab.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final market = ref.watch(marketProvider);
    final role = ref.watch(roleProvider);
    final isSeller = role == Role.seller;
    final mine = isSeller
        ? market.requests
              .where(
                (r) => market
                    .offersFor(r.id)
                    .any((o) => o.sellerId == demoSellerId),
              )
              .toList()
        : market.requests.where((r) => r.mine).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'دَلّال',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 26),
        ),
        actions: [
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            onPressed: () => ref.read(roleProvider.notifier).toggle(),
            icon: const Icon(Icons.swap_horiz),
            label: Text(isSeller ? 'بائع' : 'مشتري'),
          ),
        ],
      ),
      body: switch (_tab) {
        1 => const ListingsTab(),
        2 =>
          mine.isEmpty
              ? Center(
                  child: Text(
                    isSeller ? 'لا توجد صفقات بعد' : 'لا توجد طلبات بعد',
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [for (final r in mine) RequestTile(request: r)],
                ),
        _ when isSeller => _SellerHome(
          onOpenTab: (i) => setState(() => _tab = i),
        ),
        _ => ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            for (final n in market.notices.take(3)) _MatchBanner(notice: n),
            const _Hero(),
            const SizedBox(height: 20),
            Text('الأقسام', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              children: [
                for (final s in Sector.values)
                  Card(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => context.push('/request/new', extra: s),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(s.icon, color: DallalColors.clay, size: 30),
                          const SizedBox(height: 6),
                          Text(
                            s.nameAr,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            if (mine.isNotEmpty) ...[
              Text(
                'طلباتي الأخيرة',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              for (final r in mine.take(3)) RequestTile(request: r),
            ],
          ],
        ),
      },
      floatingActionButton: isSeller
          ? FloatingActionButton.extended(
              onPressed: () => context.push('/listing/new'),
              backgroundColor: DallalColors.palm,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.storefront),
              label: const Text('أضف عرض'),
            )
          : FloatingActionButton.extended(
              onPressed: () => context.push('/request/new'),
              backgroundColor: DallalColors.palm,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: const Text('اطلب الآن'),
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.home),
            label: 'الرئيسية',
          ),
          NavigationDestination(
            icon: const Icon(Icons.storefront),
            label: isSeller ? 'عروضي' : 'السوق',
          ),
          NavigationDestination(
            icon: const Icon(Icons.receipt_long),
            label: isSeller ? 'صفقاتي' : 'طلباتي',
          ),
        ],
      ),
    );
  }
}

/// Seller home: only selling data — requests they can offer on, bids
/// waiting for them, deals waiting for the contact fee.
class _SellerHome extends ConsumerWidget {
  const _SellerHome({required this.onOpenTab});
  final void Function(int tab) onOpenTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final market = ref.watch(marketProvider);
    final seller = market.sellers[demoSellerId]!;
    final myListingIds = {
      for (final l in market.listings)
        if (l.sellerId == demoSellerId) l.id,
    };
    final pendingBids = market.bids
        .where(
          (b) =>
              myListingIds.contains(b.listingId) &&
              b.status == BidStatus.pending,
        )
        .length;
    final lockedDeals = market.requests
        .where(
          (r) =>
              market.acceptedOffer(r.id)?.sellerId == demoSellerId &&
              !market.contactOpen(r.id),
        )
        .length;
    final opportunities = market.requests
        .where(
          (r) =>
              !r.mine &&
              r.status == RequestStatus.open &&
              seller.canWorkIn(r.sector),
        )
        .toList();

    Widget stat(String label, int value, IconData icon, VoidCallback onTap) =>
        Expanded(
          child: Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    Icon(icon, color: DallalColors.clay),
                    Text(
                      '$value',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        Card(
          color: DallalColors.sand,
          child: ListTile(
            leading: TrustRing(score: market.trustOf(seller.id)),
            title: Text(
              seller.name,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(
              '${seller.completedDeals} صفقة مكتملة'
              '${seller.subscribed ? ' · مشترك' : ''}',
            ),
            onTap: () => context.push('/seller/${seller.id}'),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            stat(
              'سومات بانتظار ردك',
              pendingBids,
              Icons.gavel,
              () => onOpenTab(1),
            ),
            stat(
              'صفقات تنتظر فتح التواصل',
              lockedDeals,
              Icons.lock,
              () => onOpenTab(2),
            ),
            stat('طلبات تناسبك', opportunities.length, Icons.inbox, () {}),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          'طلبات المشترين في أقسامك',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        if (opportunities.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('لا توجد طلبات جديدة الآن')),
          ),
        for (final r in opportunities) RequestTile(request: r),
      ],
    );
  }
}

/// "فيه عرض يطابق طلبك" (DESIGN.md section 9).
class _MatchBanner extends ConsumerWidget {
  const _MatchBanner({required this.notice});
  final MatchNotice notice;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final market = ref.watch(marketProvider);
    final req = market.request(notice.requestId);
    return Card(
      color: DallalColors.palm,
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        textColor: Colors.white,
        iconColor: Colors.white,
        leading: const Icon(Icons.notifications_active),
        title: Text('عرض يطابق طلبك «${req.title}» بنسبة ${notice.score}%'),
        subtitle: Text(market.listing(notice.listingId).title),
        onTap: () => context.push('/listing/${notice.listingId}'),
        trailing: IconButton(
          tooltip: 'إخفاء',
          icon: const Icon(Icons.close),
          onPressed: () =>
              ref.read(marketProvider.notifier).dismissNotice(notice),
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: DallalColors.sand,
      borderRadius: BorderRadius.circular(20),
    ),
    child: const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'اطلب.. والعروض تجيك',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: DallalColors.palm,
          ),
        ),
        SizedBox(height: 6),
        Text(
          'اكتب اللي تبيه بمواصفاتك، وخلّ البائعين الموثّقين يتنافسون على أفضل سعر.',
        ),
      ],
    ),
  );
}

class RequestTile extends ConsumerWidget {
  const RequestTile({super.key, required this.request});
  final BuyRequest request;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final market = ref.watch(marketProvider);
    final isSeller = ref.watch(roleProvider) == Role.seller;
    final offers = market.offersFor(request.id);
    // Sellers never see how many competitors offered, only their own state.
    final myOffer = offers.where((o) => o.sellerId == demoSellerId).firstOrNull;
    final (String top, String bottom) = !isSeller
        ? ('${offers.length}', 'عروض')
        : myOffer == null
        ? ('＋', 'قدّم عرض')
        : market.acceptedOffer(request.id)?.id == myOffer.id
        ? ('✔', 'تم اختيارك')
        : request.status == RequestStatus.open
        ? (sar(myOffer.price), 'عرضك')
        : ('✖', 'لم يُختر');
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: () => context.push('/request/${request.id}'),
        leading: CircleAvatar(
          backgroundColor: DallalColors.sand,
          child: Icon(request.sector.icon, color: DallalColors.clay),
        ),
        title: Text(request.title),
        subtitle: Text(
          '${request.city} · ${sar(request.budgetMin)} – ${sar(request.budgetMax)}'
          '${request.isGroup ? ' · 👥 جماعي (${request.groupCount})' : ''}',
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              top,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: DallalColors.clay,
              ),
            ),
            Text(bottom, style: const TextStyle(fontSize: 11)),
          ],
        ),
      ),
    );
  }
}
