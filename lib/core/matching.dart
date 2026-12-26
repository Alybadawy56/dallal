import 'dart:math';

import '../data/models.dart';
import 'contact_filter.dart' show normalizeDigits;

/// Listing ↔ request match score 0–100 (DESIGN.md section 9):
/// 40% specs + 30% price within budget + 20% location + 10% seller trust.
/// Different sectors never match.
int matchScore(BuyRequest request, Listing listing, int sellerTrust) {
  if (request.sector != listing.sector) return 0;

  final wanted = keywords('${request.title} ${request.specs}');
  final offered = keywords('${listing.title} ${listing.specs}');
  final specs = wanted.isEmpty
      ? 0.0
      : wanted.where(offered.contains).length / wanted.length;

  final double price;
  if (listing.price <= request.budgetMax) {
    price = 1;
  } else {
    // 0 once the price is 50% above the budget.
    final over =
        (listing.price - request.budgetMax) / max(request.budgetMax, 1);
    price = (1 - over * 2).clamp(0.0, 1.0);
  }

  final location =
      normalizeArabic(request.city) == normalizeArabic(listing.city)
      ? 1.0
      : 0.3;

  final score =
      40 * specs + 30 * price + 20 * location + 10 * (sellerTrust / 100);
  return score.round().clamp(0, 100);
}

const matchThreshold = 75;

const _stopWords = {
  'في',
  'من',
  'على',
  'الى',
  'إلى',
  'او',
  'أو',
  'مع',
  'بدون',
  'عن',
  'لكل',
  'ابي',
  'أبي',
  'ابغى',
  'أبغى',
  'ابغا',
  'احتاج',
  'أحتاج',
  'مطلوب',
  'اقل',
  'أقل',
  'اكثر',
  'أكثر',
  'حدود',
  'تقريبا',
  'نظيف',
  'نظيفة',
};

final _normalizedStopWords = _stopWords.map(normalizeArabic).toSet();

String normalizeArabic(String s) => normalizeDigits(s)
    .replaceAll(RegExp('[\u064B-\u0652\u0640]'), '') // diacritics, tatweel
    .replaceAll(RegExp('[أإآ]'), 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll('ى', 'ي')
    .toLowerCase()
    .trim();

Set<String> keywords(String text) {
  final words = normalizeArabic(text)
      .split(RegExp(r'[^\p{L}\p{N}]+', unicode: true))
      .where((w) => w.length >= 2 && !_normalizedStopWords.contains(w))
      .map((w) => w.length > 3 && w.startsWith('ال') ? w.substring(2) : w);
  return words.toSet();
}
