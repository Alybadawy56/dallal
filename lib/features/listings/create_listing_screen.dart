import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/market_store.dart';
import '../../data/models.dart';

class CreateListingScreen extends ConsumerStatefulWidget {
  const CreateListingScreen({super.key});

  @override
  ConsumerState<CreateListingScreen> createState() =>
      _CreateListingScreenState();
}

class _CreateListingScreenState extends ConsumerState<CreateListingScreen> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _specs = TextEditingController();
  final _price = TextEditingController();
  final _city = TextEditingController(text: 'نجران');
  Sector _sector = Sector.equipment;
  bool _negotiable = true;

  @override
  void dispose() {
    for (final c in [_title, _specs, _price, _city]) {
      c.dispose();
    }
    super.dispose();
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    final id = ref
        .read(marketProvider.notifier)
        .addListing(
          sellerId: demoSellerId,
          sector: _sector,
          title: _title.text.trim(),
          specs: _specs.text.trim(),
          price: int.parse(_price.text.trim()),
          negotiable: _negotiable,
          city: _city.text.trim(),
        );
    if (id == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('لا يمكن النشر: تحقق من التوثيق المطلوب أو حالة حسابك'),
        ),
      );
      return;
    }
    context.pushReplacement('/listing/$id');
  }

  @override
  Widget build(BuildContext context) {
    String? required(String? v) =>
        (v == null || v.trim().isEmpty) ? 'مطلوب' : null;
    return Scaffold(
      appBar: AppBar(title: const Text('عرض جديد')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Wrap(
              spacing: 8,
              children: [
                for (final s in Sector.values.where((s) => s.listingsEnabled))
                  ChoiceChip(
                    avatar: Icon(s.icon, size: 18),
                    label: Text(s.nameAr),
                    selected: _sector == s,
                    onSelected: (_) => setState(() => _sector = s),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _title,
              decoration: const InputDecoration(labelText: 'عنوان العرض'),
              validator: required,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _specs,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'الوصف والمواصفات',
                helperText:
                    'لا تكتب رقم جوال أو رابط؛ التواصل يتم داخل التطبيق',
              ),
              validator: required,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _price,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'السعر (ر.س)'),
              validator: (v) => (int.tryParse(v?.trim() ?? '') ?? 0) <= 0
                  ? 'أدخل سعراً صحيحاً'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _city,
              decoration: const InputDecoration(labelText: 'المدينة'),
              validator: required,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _negotiable,
              onChanged: (v) => setState(() => _negotiable = v),
              title: const Text('قابل للسَّوْم'),
            ),
            const Text(
              'مدة العرض 30 يوماً ويمكن تجديده. النشر مجاني.',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: _submit, child: const Text('انشر العرض')),
          ],
        ),
      ),
    );
  }
}
