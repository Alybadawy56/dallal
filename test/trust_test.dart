import 'package:dallal/core/trust.dart';
import 'package:dallal/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

Seller seller({
  Set<Verification> v = const {},
  int completed = 0,
  int accepted = 0,
  double hours = 24,
}) =>
    Seller(
      id: 's',
      name: 'x',
      city: 'نجران',
      verifications: v,
      completedDeals: completed,
      acceptedDeals: accepted,
      avgResponseHours: hours,
    );

Review review(int stars, DateTime at) => Review(
      id: 'r',
      dealRequestId: 'd',
      sellerId: 's',
      reviewerName: 'a',
      quality: stars,
      accuracy: stars,
      punctuality: stars,
      conduct: stars,
      comment: '',
      createdAt: at,
    );

void main() {
  final now = DateTime(2026, 11, 26);

  test('perfect seller scores 100', () {
    final s = seller(
        v: Verification.values.toSet(), completed: 10, accepted: 10, hours: 1);
    expect(trustScore(s, [review(5, now)], now: now), 100);
  });

  test('worst seller scores low', () {
    final s = seller(completed: 0, accepted: 10, hours: 48);
    expect(trustScore(s, [review(1, now)], now: now), 12);
  });

  test('new seller without reviews gets neutral rating', () {
    // 60*0.6 + 15*0.5 + 0 + 0 = 43.5 -> 44
    expect(trustScore(seller(), [], now: now), 44);
  });

  test('recent reviews weigh more than old ones', () {
    final s = seller();
    final recentGood = trustScore(
        s, [review(5, now), review(1, now.subtract(const Duration(days: 720)))],
        now: now);
    final recentBad = trustScore(
        s, [review(1, now), review(5, now.subtract(const Duration(days: 720)))],
        now: now);
    expect(recentGood, greaterThan(recentBad));
  });

  test('badges', () {
    final s = seller(
        v: {Verification.identity}, completed: 60, accepted: 60, hours: 1);
    final b = badgesFor(s, [review(5, now), review(5, now), review(4, now)]);
    expect(b, containsAll(Badge.values));
    expect(badgesFor(seller(), []), isEmpty);
  });
}
