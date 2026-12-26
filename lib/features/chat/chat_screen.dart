import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../core/trust.dart';
import '../../data/market_store.dart';

/// Deal chat between the buyer and the chosen seller. Contact details are
/// masked before a message is stored (server: messages trigger).
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, required this.requestId});
  final String requestId;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _send() {
    final fromBuyer = ref.read(roleProvider) == Role.buyer;
    final store = ref.read(marketProvider.notifier);
    final result = store.sendMessage(
      widget.requestId,
      fromBuyer: fromBuyer,
      text: _input.text,
    );
    if (result == null) return;
    _input.clear();
    if (result.flagged) {
      final offer = ref.read(marketProvider).acceptedOffer(widget.requestId)!;
      final sanction = store.sanctionOf(fromBuyer ? buyerId : offer.sellerId);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red.shade700,
          content: Text('تم إخفاء بيانات التواصل. ${sanction.messageAr}'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final market = ref.watch(marketProvider);
    final fromBuyer = ref.watch(roleProvider) == Role.buyer;
    final req = market.request(widget.requestId);
    final offer = market.acceptedOffer(req.id);
    final messages = market.chatFor(req.id);
    final seller = offer == null ? null : market.sellers[offer.sellerId];
    final senderId = fromBuyer ? buyerId : offer?.sellerId ?? '';
    final suspended =
        sanctionFor(market.violations[senderId] ?? 0).index >=
        Sanction.suspended.index;

    return Scaffold(
      appBar: AppBar(
        title: Text(fromBuyer ? (seller?.name ?? 'المحادثة') : 'المشتري'),
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: DallalColors.sand,
            padding: const EdgeInsets.all(8),
            child: const Text(
              '🔒 التواصل داخل دَلّال يحميك: الضمان والتقييم للصفقات داخل التطبيق فقط.',
              style: TextStyle(fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                for (final m in messages)
                  Align(
                    alignment: m.fromBuyer == fromBuyer
                        ? AlignmentDirectional.centerStart
                        : AlignmentDirectional.centerEnd,
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      padding: const EdgeInsets.all(10),
                      constraints: const BoxConstraints(maxWidth: 280),
                      decoration: BoxDecoration(
                        color: m.fromBuyer == fromBuyer
                            ? DallalColors.clay.withValues(alpha: 0.12)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(m.text),
                          if (m.flagged)
                            const Text(
                              'أُخفيت بيانات تواصل',
                              style: TextStyle(fontSize: 10, color: Colors.red),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: suspended
                  ? Text(
                      Sanction.suspended.messageAr,
                      style: const TextStyle(color: Colors.red),
                    )
                  : Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _input,
                            decoration: const InputDecoration(
                              hintText: 'اكتب رسالة',
                            ),
                            onSubmitted: (_) => _send(),
                          ),
                        ),
                        IconButton(
                          onPressed: _send,
                          icon: const Icon(
                            Icons.send,
                            color: DallalColors.palm,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
