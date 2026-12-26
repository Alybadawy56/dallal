import 'dart:math';

import '../data/models.dart';

/// Trust score 0–100 (DESIGN.md section 4):
/// 60% recency-weighted rating + 15% completion rate
/// + 10% response speed + 15% verification.
int trustScore(Seller seller, List<Review> reviews, {DateTime? now}) {
  final at = now ?? DateTime.now();

  double rating;
  if (reviews.isEmpty) {
    rating = 0.6; // neutral start for new sellers
  } else {
    var weighted = 0.0, weights = 0.0;
    for (final r in reviews) {
      final ageDays = at.difference(r.createdAt).inDays.clamp(0, 3650);
      final w = pow(0.5, ageDays / 180).toDouble(); // half-life 6 months
      weighted += w * r.average / 5;
      weights += w;
    }
    rating = weighted / weights;
  }

  final completion = seller.acceptedDeals == 0
      ? 0.5
      : seller.completedDeals / seller.acceptedDeals;

  // <=1h -> 1.0, >=24h -> 0.0, linear between.
  final speed = 1 - ((seller.avgResponseHours - 1) / 23).clamp(0.0, 1.0);

  final verified = seller.verifications.length / Verification.values.length;

  final score = 60 * rating + 15 * completion + 10 * speed + 15 * verified;
  return score.round().clamp(0, 100);
}

/// Escalating sanctions for contact-sharing violations (DESIGN.md 10.4).
enum Sanction {
  none(''),
  warning('تحذير: مشاركة بيانات التواصل خارج التطبيق مخالفة'),
  demoted('تم خفض ترتيبك في القوائم بسبب تكرار المخالفة'),
  suspended('الحساب موقوف 7 أيام بسبب تكرار المخالفات'),
  banned('الحساب موقوف نهائياً');

  const Sanction(this.messageAr);
  final String messageAr;
}

Sanction sanctionFor(int violations) => switch (violations) {
  0 => Sanction.none,
  1 || 2 => Sanction.warning,
  3 || 4 => Sanction.demoted,
  >= 5 && < 8 => Sanction.suspended,
  _ => Sanction.banned,
};

enum Badge {
  verified('✅ موثّق'),
  fastResponder('⚡ سريع الرد'),
  topRated('🏆 الأعلى تقييماً'),
  dealsPro('🤝 +50 صفقة');

  const Badge(this.labelAr);
  final String labelAr;
}

List<Badge> badgesFor(Seller seller, List<Review> reviews) {
  final avg = reviews.isEmpty
      ? 0.0
      : reviews.map((r) => r.average).reduce((a, b) => a + b) / reviews.length;
  return [
    if (seller.verifications.contains(Verification.identity)) Badge.verified,
    if (seller.avgResponseHours <= 2) Badge.fastResponder,
    if (reviews.length >= 3 && avg >= 4.5) Badge.topRated,
    if (seller.completedDeals >= 50) Badge.dealsPro,
  ];
}
