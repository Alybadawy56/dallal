import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/market_store.dart';
import '../../data/models.dart';

class CreateRequestScreen extends ConsumerStatefulWidget {
  const CreateRequestScreen({super.key});

  @override
  ConsumerState<CreateRequestScreen> createState() =>
      _CreateRequestScreenState();
}

class _CreateRequestScreenState extends ConsumerState<CreateRequestScreen> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _specs = TextEditingController();
  final _min = TextEditingController();
  final _max = TextEditingController();
  final _city = TextEditingController(text: 'نجران');
  Sector? _sector;
  bool _group = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_sector != null) return;
    switch (GoRouterState.of(context).extra) {
      case final Sector s:
        _sector = s;
      case final RequestDraft d: // "أبي زيّه" from a listing
        _sector = d.sector;
        _title.text = d.title;
        _specs.text = d.specs;
        if (d.budgetMax != null) _max.text = '${d.budgetMax}';
      default:
        _sector = Sector.cars;
    }
  }

  @override
  void dispose() {
    for (final c in [_title, _specs, _min, _max, _city]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? 'مطلوب' : null;

  String? _number(String? v) =>
      int.tryParse(v?.trim() ?? '') == null ? 'أدخل رقماً' : null;

  void _submit() {
    if (!_form.currentState!.validate()) return;
    final min = int.parse(_min.text.trim());
    final max = int.parse(_max.text.trim());
    if (max < min) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('الحد الأعلى أقل من الحد الأدنى')),
      );
      return;
    }
    final id = ref
        .read(marketProvider.notifier)
        .addRequest(
          sector: _sector!,
          title: _title.text.trim(),
          specs: _specs.text.trim(),
          budgetMin: min,
          budgetMax: max,
          city: _city.text.trim(),
          isGroup: _group,
        );
    context.pushReplacement('/request/$id');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('طلب جديد')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('القسم', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in Sector.values)
                  ChoiceChip(
                    avatar: Icon(s.icon, size: 18),
                    label: Text(s.nameAr),
                    selected: _sector == s,
                    onSelected: (_) => setState(() => _sector = s),
                  ),
              ],
            ),
            if (_sector == Sector.realEstate)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'ستصلك العروض من وسطاء يحملون رخصة فال فقط.',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _title,
              decoration: const InputDecoration(labelText: 'وش تبي؟'),
              validator: _required,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _specs,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'المواصفات بالتفصيل',
              ),
              validator: _required,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _min,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'الميزانية من (ر.س)',
                    ),
                    validator: _number,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _max,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'إلى (ر.س)'),
                    validator: _number,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _city,
              decoration: const InputDecoration(labelText: 'المدينة'),
              validator: _required,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _group,
              onChanged: (v) => setState(() => _group = v),
              title: const Text('طلب جماعي'),
              subtitle: const Text('اسمح لغيرك ينضم للطلب عشان سعر الجملة'),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _submit,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: const Text('انشر الطلب'),
            ),
          ],
        ),
      ),
    );
  }
}
