import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/market_store.dart';

class ReviewScreen extends ConsumerStatefulWidget {
  const ReviewScreen({super.key, required this.requestId});
  final String requestId;

  @override
  ConsumerState<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends ConsumerState<ReviewScreen> {
  static const _axes = [
    'جودة المنتج / الخدمة',
    'مطابقة الوصف',
    'الالتزام بالموعد',
    'التعامل',
  ];
  final _scores = [0, 0, 0, 0];
  final _comment = TextEditingController();

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  void _submit() {
    if (_scores.contains(0)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('قيّم كل المحاور من فضلك')));
      return;
    }
    ref
        .read(marketProvider.notifier)
        .addReview(
          requestId: widget.requestId,
          quality: _scores[0],
          accuracy: _scores[1],
          punctuality: _scores[2],
          conduct: _scores[3],
          comment: _comment.text.trim(),
        );
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final market = ref.watch(marketProvider);
    final req = market.request(widget.requestId);
    final offer = market.offers.firstWhere((o) => o.id == req.acceptedOfferId);
    final seller = market.sellers[offer.sellerId]!;

    return Scaffold(
      appBar: AppBar(title: const Text('تقييم البائع')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'كيف كانت تجربتك مع ${seller.name}؟',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 16),
          for (var i = 0; i < _axes.length; i++) ...[
            Text(_axes[i]),
            Row(
              children: [
                for (var s = 1; s <= 5; s++)
                  IconButton(
                    onPressed: () => setState(() => _scores[i] = s),
                    icon: Icon(
                      _scores[i] >= s ? Icons.star : Icons.star_border,
                      color: Colors.amber.shade700,
                      size: 32,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          TextField(
            controller: _comment,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'تعليقك (اختياري)'),
          ),
          const SizedBox(height: 8),
          const Text(
            'التقييم مرتبط بصفقة مكتملة، ويحق للبائع الرد عليه مرة واحدة.',
            style: TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: _submit, child: const Text('إرسال التقييم')),
        ],
      ),
    );
  }
}
