import 'package:dallal/core/matching.dart';
import 'package:dallal/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 26);

  BuyRequest request({Sector sector = Sector.equipment, int max = 500}) =>
      BuyRequest(
        id: 'r',
        sector: sector,
        title: 'مولد كهرباء للإيجار',
        specs: 'مولد ديزل 20 كيلو واط لمدة أسبوع',
        budgetMin: 200,
        budgetMax: max,
        city: 'نجران',
        createdAt: now,
      );

  Listing listing({int price = 450, String city = 'نجران'}) => Listing(
    id: 'l',
    sellerId: 's',
    sector: Sector.equipment,
    title: 'مولد ديزل للإيجار',
    specs: 'مولد كهرباء 20 كيلو واط، الإيجار بالأسبوع',
    price: price,
    negotiable: true,
    city: city,
    createdAt: now,
    expiresAt: now.add(Listing.lifetime),
  );

  test('close match scores above threshold', () {
    expect(
      matchScore(request(), listing(), 80),
      greaterThanOrEqualTo(matchThreshold),
    );
  });

  test('different sector never matches', () {
    expect(matchScore(request(sector: Sector.cars), listing(), 100), 0);
  });

  test('price far above budget lowers score below threshold', () {
    expect(
      matchScore(request(), listing(price: 900), 80),
      lessThan(matchThreshold),
    );
  });

  test('other city scores lower', () {
    expect(
      matchScore(request(), listing(city: 'شرورة'), 80),
      lessThan(matchScore(request(), listing(), 80)),
    );
  });

  test('keywords normalize Arabic spelling', () {
    expect(keywords('الإيجار'), keywords('ايجار'));
    expect(normalizeArabic('مُوَلِّد'), 'مولد');
  });
}
