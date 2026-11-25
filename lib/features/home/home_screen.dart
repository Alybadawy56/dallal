import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/market_store.dart';
import '../../data/models.dart';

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
    final mine = market.requests.where((r) => r.mine).toList();
    final open =
        market.requests.where((r) => r.status == RequestStatus.open).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('دَلّال',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 26)),
      ),
      body: _tab == 0
          ? ListView(
              padding: const EdgeInsets.all(16),
              children: [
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
                              Text(s.nameAr,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontSize: 12)),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                Text('أحدث الطلبات في نجران',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                for (final r in open) RequestTile(request: r),
              ],
            )
          : mine.isEmpty
              ? const Center(child: Text('لا توجد طلبات بعد'))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [for (final r in mine) RequestTile(request: r)],
                ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/request/new'),
        backgroundColor: DallalColors.palm,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('اطلب الآن'),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home), label: 'الرئيسية'),
          NavigationDestination(icon: Icon(Icons.receipt_long), label: 'طلباتي'),
        ],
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
            Text('اطلب.. والعروض تجيك',
                style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: DallalColors.palm)),
            SizedBox(height: 6),
            Text('اكتب اللي تبيه بمواصفاتك، وخلّ البائعين الموثّقين يتنافسون على أفضل سعر.'),
          ],
        ),
      );
}

class RequestTile extends ConsumerWidget {
  const RequestTile({super.key, required this.request});
  final BuyRequest request;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count =
        ref.watch(marketProvider.select((m) => m.offersFor(request.id).length));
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
            '${request.isGroup ? ' · 👥 جماعي (${request.groupCount})' : ''}'),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('$count',
                style: const TextStyle(
                    fontWeight: FontWeight.bold, color: DallalColors.clay)),
            const Text('عروض', style: TextStyle(fontSize: 11)),
          ],
        ),
      ),
    );
  }
}
