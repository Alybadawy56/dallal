import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'models.dart';

/// In-memory store with Najran sample data. Replace with a Supabase
/// repository later; screens only talk to this notifier.
class MarketState {
  const MarketState({
    required this.sellers,
    required this.requests,
    required this.offers,
    required this.reviews,
  });

  final Map<String, Seller> sellers;
  final List<BuyRequest> requests;
  final List<Offer> offers;
  final List<Review> reviews;

  BuyRequest request(String id) => requests.firstWhere((r) => r.id == id);
  List<Offer> offersFor(String requestId) =>
      offers.where((o) => o.requestId == requestId).toList();
  List<Review> reviewsFor(String sellerId) =>
      reviews.where((r) => r.sellerId == sellerId).toList();

  MarketState copyWith({
    Map<String, Seller>? sellers,
    List<BuyRequest>? requests,
    List<Offer>? offers,
    List<Review>? reviews,
  }) =>
      MarketState(
        sellers: sellers ?? this.sellers,
        requests: requests ?? this.requests,
        offers: offers ?? this.offers,
        reviews: reviews ?? this.reviews,
      );
}

class MarketStore extends Notifier<MarketState> {
  @override
  MarketState build() => _seed();

  int _counter = 100;
  String _id(String p) => '$p${_counter++}';

  String addRequest({
    required Sector sector,
    required String title,
    required String specs,
    required int budgetMin,
    required int budgetMax,
    required String city,
    required bool isGroup,
  }) {
    final req = BuyRequest(
      id: _id('r'),
      sector: sector,
      title: title,
      specs: specs,
      budgetMin: budgetMin,
      budgetMax: budgetMax,
      city: city,
      createdAt: DateTime.now(),
      isGroup: isGroup,
      mine: true,
    );
    state = state.copyWith(requests: [req, ...state.requests]);
    return req.id;
  }

  void acceptOffer(String requestId, String offerId) {
    final offer = state.offers.firstWhere((o) => o.id == offerId);
    final seller = state.sellers[offer.sellerId]!;
    state = state.copyWith(
      requests: _replace(requestId,
          (r) => r.copyWith(status: RequestStatus.matched, acceptedOfferId: offerId)),
      sellers: {
        ...state.sellers,
        seller.id: seller.copyWith(acceptedDeals: seller.acceptedDeals + 1),
      },
    );
  }

  void completeDeal(String requestId) {
    final req = state.request(requestId);
    final offer = state.offers.firstWhere((o) => o.id == req.acceptedOfferId);
    final seller = state.sellers[offer.sellerId]!;
    state = state.copyWith(
      requests:
          _replace(requestId, (r) => r.copyWith(status: RequestStatus.completed)),
      sellers: {
        ...state.sellers,
        seller.id: seller.copyWith(completedDeals: seller.completedDeals + 1),
      },
    );
  }

  /// Only allowed once per completed deal.
  void addReview({
    required String requestId,
    required int quality,
    required int accuracy,
    required int punctuality,
    required int conduct,
    required String comment,
  }) {
    final req = state.request(requestId);
    if (req.status != RequestStatus.completed || req.reviewed) return;
    final offer = state.offers.firstWhere((o) => o.id == req.acceptedOfferId);
    final review = Review(
      id: _id('v'),
      dealRequestId: requestId,
      sellerId: offer.sellerId,
      reviewerName: 'أنت',
      quality: quality,
      accuracy: accuracy,
      punctuality: punctuality,
      conduct: conduct,
      comment: comment,
      createdAt: DateTime.now(),
    );
    state = state.copyWith(
      reviews: [review, ...state.reviews],
      requests: _replace(requestId, (r) => r.copyWith(reviewed: true)),
    );
  }

  List<BuyRequest> _replace(String id, BuyRequest Function(BuyRequest) f) =>
      [for (final r in state.requests) r.id == id ? f(r) : r];
}

final marketProvider =
    NotifierProvider<MarketStore, MarketState>(MarketStore.new);

MarketState _seed() {
  final now = DateTime.now();
  DateTime ago(int days) => now.subtract(Duration(days: days));

  const sellers = {
    's1': Seller(
      id: 's1',
      name: 'معرض الأخدود للسيارات',
      city: 'نجران',
      verifications: {
        Verification.identity,
        Verification.commercialRegister,
        Verification.maroof,
      },
      completedDeals: 64,
      acceptedDeals: 68,
      avgResponseHours: 1.5,
    ),
    's2': Seller(
      id: 's2',
      name: 'مكتب الفيصلية العقاري',
      city: 'نجران',
      verifications: {
        Verification.identity,
        Verification.commercialRegister,
        Verification.falLicense,
      },
      completedDeals: 22,
      acceptedDeals: 25,
      avgResponseHours: 4,
    ),
    's3': Seller(
      id: 's3',
      name: 'مؤسسة شرورة للمعدات',
      city: 'شرورة',
      verifications: {Verification.identity},
      completedDeals: 9,
      acceptedDeals: 12,
      avgResponseHours: 10,
    ),
  };

  final requests = [
    BuyRequest(
      id: 'r1',
      sector: Sector.cars,
      title: 'كامري 2019 نظيفة',
      specs: 'ممشى أقل من 120 ألف كم، بدون حوادث، فحص دوري',
      budgetMin: 55000,
      budgetMax: 70000,
      city: 'نجران',
      createdAt: ago(1),
      mine: true,
    ),
    BuyRequest(
      id: 'r2',
      sector: Sector.realEstate,
      title: 'شقة إيجار 3 غرف',
      specs: 'حي الفيصلية أو الأمير مشعل، عائلية، مدخل مستقل',
      budgetMin: 18000,
      budgetMax: 25000,
      city: 'نجران',
      createdAt: ago(2),
    ),
    BuyRequest(
      id: 'r3',
      sector: Sector.b2b,
      title: 'سماد عضوي لمزارع (طلب جماعي)',
      specs: '30 مزارعاً — 200 كيس لكل مزرعة، توصيل لبدر الجنوب',
      budgetMin: 40000,
      budgetMax: 60000,
      city: 'بدر الجنوب',
      createdAt: ago(3),
      isGroup: true,
      groupCount: 30,
    ),
  ];

  final offers = [
    Offer(
        id: 'o1',
        requestId: 'r1',
        sellerId: 's1',
        price: 66000,
        notes: 'موديل 2019 فل كامل، ممشى 98 ألف، تقرير فحص مرفق',
        createdAt: ago(0)),
    Offer(
        id: 'o2',
        requestId: 'r1',
        sellerId: 's3',
        price: 61500,
        notes: 'ستاندر، ممشى 115 ألف، الشكل ممتاز',
        createdAt: ago(0)),
    Offer(
        id: 'o3',
        requestId: 'r2',
        sellerId: 's2',
        price: 22000,
        notes: 'الفيصلية، الدور الأول، مطبخ راكب',
        createdAt: ago(1)),
  ];

  final reviews = [
    Review(
        id: 'v1',
        dealRequestId: 'x1',
        sellerId: 's1',
        reviewerName: 'أبو فهد',
        quality: 5,
        accuracy: 5,
        punctuality: 4,
        conduct: 5,
        comment: 'السيارة مثل الوصف تماماً وتعامل راقٍ',
        createdAt: ago(20),
        sellerReply: 'حياك الله، نورتنا'),
    Review(
        id: 'v2',
        dealRequestId: 'x2',
        sellerId: 's1',
        reviewerName: 'سالم',
        quality: 5,
        accuracy: 4,
        punctuality: 5,
        conduct: 5,
        comment: 'سرعة في الرد والإجراءات',
        createdAt: ago(60)),
    Review(
        id: 'v3',
        dealRequestId: 'x3',
        sellerId: 's1',
        reviewerName: 'محمد',
        quality: 4,
        accuracy: 5,
        punctuality: 5,
        conduct: 5,
        comment: 'أنصح بالتعامل معهم',
        createdAt: ago(120)),
    Review(
        id: 'v4',
        dealRequestId: 'x4',
        sellerId: 's3',
        reviewerName: 'ناصر',
        quality: 3,
        accuracy: 3,
        punctuality: 2,
        conduct: 4,
        comment: 'تأخر في التسليم يومين',
        createdAt: ago(30)),
  ];

  return MarketState(
    sellers: sellers,
    requests: requests,
    offers: offers,
    reviews: reviews,
  );
}
