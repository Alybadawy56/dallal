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
                (r) => market.acceptedOffer(r.id)?.sellerId == demoSellerId,
              )
              .toList()
        : market.requests.where((r) => r.mine).toList();
    final open = market.requests
        .where((r) => r.status == RequestStatus.open)
        .toList();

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
        _ => ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            if (!isSeller)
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
            Text(
              'أحدث الطلبات في نجران',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            for (final r in open) RequestTile(request: r),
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
          const NavigationDestination(
            icon: Icon(Icons.storefront),
            label: 'اعرض',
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
    final count = ref.watch(
      marketProvider.select((m) => m.offersFor(request.id).length),
    );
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
              '$count',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: DallalColors.clay,
              ),
            ),
            const Text('عروض', style: TextStyle(fontSize: 11)),
          ],
        ),
      ),
    );
  }
}
