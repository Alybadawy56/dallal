import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/models.dart';
import 'theme.dart';

final _sar = NumberFormat.decimalPattern('ar');
String sar(int v) => '${_sar.format(v)} ر.س';

String statusLabel(RequestStatus s) => switch (s) {
  RequestStatus.open => 'مفتوح للعروض',
  RequestStatus.matched => 'تم اختيار عرض',
  RequestStatus.completed => 'مكتمل',
};

/// Circular trust score 0–100.
class TrustRing extends StatelessWidget {
  const TrustRing({super.key, required this.score, this.size = 44});
  final int score;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = score >= 80
        ? DallalColors.palm
        : score >= 60
        ? Colors.orange.shade700
        : Colors.red.shade700;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CircularProgressIndicator(
            value: score / 100,
            strokeWidth: size / 10,
            color: color,
            backgroundColor: color.withValues(alpha: 0.15),
          ),
          Text(
            '$score',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: size / 3,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class StarsRow extends StatelessWidget {
  const StarsRow({super.key, required this.value, this.size = 16});
  final double value;
  final double size;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 1; i <= 5; i++)
        Icon(
          value >= i
              ? Icons.star
              : value >= i - 0.5
              ? Icons.star_half
              : Icons.star_border,
          size: size,
          color: Colors.amber.shade700,
        ),
    ],
  );
}
