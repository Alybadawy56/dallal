import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/contact_filter.dart';
import '../core/matching.dart';
import '../core/trust.dart';
import 'models.dart';

/// Who the demo user is acting as. On the server this comes from the
/// signed-in account's role, never from the client.
enum Role { buyer, seller }

class RoleNotifier extends Notifier<Role> {
  @override
  Role build() => Role.buyer;
  void toggle() => state = state == Role.buyer ? Role.seller : Role.buyer;
}

final roleProvider = NotifierProvider<RoleNotifier, Role>(RoleNotifier.new);

/// The demo seller account used in seller mode.
const demoSellerId = 's3';
const buyerId = 'me';
const _buyerPhone = '0500000000';

/// In-memory store with Najran sample data. Replace with a Supabase
/// repository later; screens only talk to this notifier. Every rule here
/// (contact gate, filter, review eligibility) is also enforced in
/// supabase/migrations, because the client can't be trusted.
class MarketState {
  const MarketState({
    required this.sellers,
    required this.requests,
    required this.offers,
    required this.reviews,
    this.listings = const [],
    this.bids = const [],
    this.notices = const [],
    this.messages = const [],
    this.unlocks = const {},
    this.violations = const {},
    this.paymentsSar = 0,
  });

  final Map<String, Seller> sellers;
  final List<BuyRequest> requests;
  final List<Offer> offers;
  final List<Review> reviews;
  final List<Listing> listings;
  final List<Bid> bids;
  final List<MatchNotice> notices;
  final List<ChatMessage> messages;

  /// "requestId|sellerId" pairs whose contact fee was paid.
  final Set<String> unlocks;

  /// userId → contact-sharing violations.
  final Map<String, int> violations;

  /// Total demo payments collected (unlock fees).
  final int paymentsSar;

  BuyRequest request(String id) => requests.firstWhere((r) => r.id == id);
  Listing listing(String id) => listings.firstWhere((l) => l.id == id);
  List<Offer> offersFor(String requestId) =>
      offers.where((o) => o.requestId == requestId).toList();
  List<Review> reviewsFor(String sellerId) =>
      reviews.where((r) => r.sellerId == sellerId).toList();
  List<Bid> bidsFor(String listingId) =>
      bids.where((b) => b.listingId == listingId).toList();
  List<ChatMessage> chatFor(String requestId) =>
      messages.where((m) => m.requestId == requestId).toList();

  Offer? acceptedOffer(String requestId) {
    final id = request(requestId).acceptedOfferId;
    if (id == null) return null;
    return offers.firstWhere((o) => o.id == id);
  }

  int trustOf(String sellerId) =>
      trustScore(sellers[sellerId]!, reviewsFor(sellerId));

  /// Contact is shared only when the buyer picked this seller's offer AND
  /// the seller paid the unlock fee or has an active plan (DESIGN.md 10.2).
  bool contactOpen(String requestId) {
    final offer = acceptedOffer(requestId);
    if (offer == null) return false;
    final seller = sellers[offer.sellerId]!;
    return seller.subscribed || unlocks.contains('$requestId|${seller.id}');
  }

  String? sellerPhoneFor(String requestId) => contactOpen(requestId)
      ? sellers[acceptedOffer(requestId)!.sellerId]!.phone
      : null;

  String? buyerPhoneFor(String requestId, String sellerId) =>
      contactOpen(requestId) && acceptedOffer(requestId)!.sellerId == sellerId
      ? _buyerPhone
      : null;

  MarketState copyWith({
    Map<String, Seller>? sellers,
    List<BuyRequest>? requests,
    List<Offer>? offers,
    List<Review>? reviews,
    List<Listing>? listings,
    List<Bid>? bids,
    List<MatchNotice>? notices,
    List<ChatMessage>? messages,
    Set<String>? unlocks,
    Map<String, int>? violations,
    int? paymentsSar,
  }) => MarketState(
    sellers: sellers ?? this.sellers,
    requests: requests ?? this.requests,
    offers: offers ?? this.offers,
    reviews: reviews ?? this.reviews,
    listings: listings ?? this.listings,
    bids: bids ?? this.bids,
    notices: notices ?? this.notices,
    messages: messages ?? this.messages,
    unlocks: unlocks ?? this.unlocks,
    violations: violations ?? this.violations,
    paymentsSar: paymentsSar ?? this.paymentsSar,
  );
}

class MarketStore extends Notifier<MarketState> {
  @override
  MarketState build() {
    final seeded = _seed();
    return seeded.copyWith(notices: _matchesFor(seeded));
  }

  int _counter = 100;
  String _id(String p) => '$p${_counter++}';

  // ---------------------------------------------------------------- requests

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
      title: filterContacts(title).text,
      specs: filterContacts(specs).text,
      budgetMin: budgetMin,
      budgetMax: budgetMax,
      city: city,
      createdAt: DateTime.now(),
      isGroup: isGroup,
      mine: true,
    );
    final next = state.copyWith(requests: [req, ...state.requests]);
    state = next.copyWith(notices: _matchesFor(next));
    return req.id;
  }

  /// A seller offers on an open request, once. Returns null when not
  /// allowed: own request, closed, missing verification, or suspended.
  String? sendOffer({
    required String requestId,
    required String sellerId,
    required int price,
    required String notes,
  }) {
    final req = state.request(requestId);
    final seller = state.sellers[sellerId];
    if (seller == null ||
        req.mine && sellerId == buyerId ||
        req.status != RequestStatus.open ||
        price <= 0 ||
        !seller.canWorkIn(req.sector) ||
        sanctionOf(sellerId).index >= Sanction.suspended.index ||
        state.offersFor(requestId).any((o) => o.sellerId == sellerId)) {
      return null;
    }
    final offer = Offer(
      id: _id('o'),
      requestId: requestId,
      sellerId: sellerId,
      price: price,
      notes: filterContacts(notes).text,
      createdAt: DateTime.now(),
    );
    state = state.copyWith(offers: [...state.offers, offer]);
    return offer.id;
  }

  void acceptOffer(String requestId, String offerId) {
    final req = state.request(requestId);
    if (req.status != RequestStatus.open) return;
    final offer = state.offers.firstWhere((o) => o.id == offerId);
    final seller = state.sellers[offer.sellerId]!;
    state = state.copyWith(
      requests: _replace(
        requestId,
        (r) =>
            r.copyWith(status: RequestStatus.matched, acceptedOfferId: offerId),
      ),
      sellers: {
        ...state.sellers,
        seller.id: seller.copyWith(acceptedDeals: seller.acceptedDeals + 1),
      },
    );
  }

  void completeDeal(String requestId) {
    final req = state.request(requestId);
    if (req.status != RequestStatus.matched) return;
    final seller = state.sellers[state.acceptedOffer(requestId)!.sellerId]!;
    state = state.copyWith(
      requests: _replace(
        requestId,
        (r) => r.copyWith(status: RequestStatus.completed),
      ),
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
    final offer = state.acceptedOffer(requestId)!;
    final review = Review(
      id: _id('v'),
      dealRequestId: requestId,
      sellerId: offer.sellerId,
      reviewerName: 'أنت',
      quality: quality,
      accuracy: accuracy,
      punctuality: punctuality,
      conduct: conduct,
      comment: filterContacts(comment).text,
      createdAt: DateTime.now(),
    );
    state = state.copyWith(
      reviews: [review, ...state.reviews],
      requests: _replace(requestId, (r) => r.copyWith(reviewed: true)),
    );
  }

  // ---------------------------------------------------------- contact gate

  /// The seller pays the sector's fee to open contact after the buyer picked
  /// their offer. Demo payment always succeeds; real payments go through the
  /// gateway and the unlock row is written by its verified webhook.
  bool unlockContact(String requestId, String sellerId) {
    final offer = state.acceptedOffer(requestId);
    if (offer == null || offer.sellerId != sellerId) return false;
    final key = '$requestId|$sellerId';
    if (state.unlocks.contains(key)) return true;
    state = state.copyWith(
      unlocks: {...state.unlocks, key},
      paymentsSar:
          state.paymentsSar + state.request(requestId).sector.offerFeeSar,
    );
    return true;
  }

  // ------------------------------------------------------------------ chat

  /// Masks contact details before storing and counts a violation for the
  /// sender. Chat exists only between the buyer and the chosen seller.
  FilterResult? sendMessage(
    String requestId, {
    required bool fromBuyer,
    required String text,
  }) {
    final offer = state.acceptedOffer(requestId);
    if (offer == null || text.trim().isEmpty) return null;
    final senderId = fromBuyer ? buyerId : offer.sellerId;
    if (sanctionOf(senderId).index >= Sanction.suspended.index) return null;
    final result = filterContacts(text.trim());
    state = state.copyWith(
      messages: [
        ...state.messages,
        ChatMessage(
          id: _id('m'),
          requestId: requestId,
          fromBuyer: fromBuyer,
          text: result.text,
          flagged: result.flagged,
          createdAt: DateTime.now(),
        ),
      ],
      violations: result.flagged
          ? {
              ...state.violations,
              senderId: (state.violations[senderId] ?? 0) + 1,
            }
          : null,
    );
    return result;
  }

  Sanction sanctionOf(String userId) =>
      sanctionFor(state.violations[userId] ?? 0);

  // -------------------------------------------------------------- listings

  /// Returns null when the sector isn't open for listings yet or the seller
  /// lacks the sector's required verification.
  String? addListing({
    required String sellerId,
    required Sector sector,
    required String title,
    required String specs,
    required int price,
    required bool negotiable,
    required String city,
  }) {
    final seller = state.sellers[sellerId];
    if (seller == null ||
        !sector.listingsEnabled ||
        !seller.canWorkIn(sector)) {
      return null;
    }
    if (sanctionFor(state.violations[sellerId] ?? 0).index >=
        Sanction.suspended.index) {
      return null;
    }
    final now = DateTime.now();
    final listing = Listing(
      id: _id('l'),
      sellerId: sellerId,
      sector: sector,
      title: filterContacts(title).text,
      specs: filterContacts(specs).text,
      price: price,
      negotiable: negotiable,
      city: city,
      createdAt: now,
      expiresAt: now.add(Listing.lifetime),
    );
    final next = state.copyWith(listings: [listing, ...state.listings]);
    state = next.copyWith(notices: _matchesFor(next));
    return listing.id;
  }

  void renewListing(String id) => state = state.copyWith(
    listings: [
      for (final l in state.listings)
        l.id == id
            ? l.copyWith(expiresAt: DateTime.now().add(Listing.lifetime))
            : l,
    ],
  );

  void dismissNotice(MatchNotice n) => state = state.copyWith(
    notices: state.notices.where((x) => x != n).toList(),
  );

  // ------------------------------------------------------------------ bids

  /// Returns null when bidding is closed: not negotiable, a bid is pending,
  /// a price was already agreed, or the buyer used all rounds.
  String? placeBid(String listingId, int amount) {
    final listing = state.listing(listingId);
    final previous = state.bidsFor(listingId);
    if (!listing.negotiable ||
        listing.statusAt(DateTime.now()) != ListingStatus.active ||
        previous.any(
          (b) =>
              b.status == BidStatus.pending || b.status == BidStatus.accepted,
        ) ||
        previous.length >= Bid.maxRounds ||
        amount <= 0) {
      return null;
    }
    final bid = Bid(
      id: _id('b'),
      listingId: listingId,
      amount: amount,
      round: previous.length + 1,
      status: BidStatus.pending,
    );
    state = state.copyWith(bids: [...state.bids, bid]);
    return bid.id;
  }

  void rejectBid(String bidId) =>
      _updateBid(bidId, (b) => b.copyWith(status: BidStatus.rejected));

  void counterBid(String bidId, int amount) => _updateBid(
    bidId,
    (b) => b.copyWith(status: BidStatus.countered, counterAmount: amount),
  );

  /// Seller accepts the bid, or buyer accepts the seller's counter. The
  /// agreement becomes a matched deal so chat, contact gate and reviews
  /// work exactly like requests. Returns the new deal's request id.
  String? agreeBid(String bidId) {
    final bid = state.bids.firstWhere((b) => b.id == bidId);
    final price = switch (bid.status) {
      BidStatus.pending => bid.amount,
      BidStatus.countered => bid.counterAmount!,
      _ => null,
    };
    if (price == null) return null;
    final listing = state.listing(bid.listingId);
    final reqId = _id('r');
    final offerId = _id('o');
    final now = DateTime.now();
    final seller = state.sellers[listing.sellerId]!;
    state = state.copyWith(
      bids: [
        for (final b in state.bids)
          b.id == bidId ? b.copyWith(status: BidStatus.accepted) : b,
      ],
      listings: [
        for (final l in state.listings)
          l.id == listing.id ? l.copyWith(sold: true) : l,
      ],
      requests: [
        BuyRequest(
          id: reqId,
          sector: listing.sector,
          title: listing.title,
          specs: listing.specs,
          budgetMin: price,
          budgetMax: price,
          city: listing.city,
          createdAt: now,
          status: RequestStatus.matched,
          acceptedOfferId: offerId,
          mine: true,
        ),
        ...state.requests,
      ],
      offers: [
        ...state.offers,
        Offer(
          id: offerId,
          requestId: reqId,
          sellerId: listing.sellerId,
          price: price,
          notes: 'سعر متفق عليه بالسَّوْم على العرض',
          createdAt: now,
        ),
      ],
      sellers: {
        ...state.sellers,
        seller.id: seller.copyWith(acceptedDeals: seller.acceptedDeals + 1),
      },
    );
    return reqId;
  }

  // --------------------------------------------------------------- helpers

  void _updateBid(String id, Bid Function(Bid) f) => state = state.copyWith(
    bids: [for (final b in state.bids) b.id == id ? f(b) : b],
  );

  List<BuyRequest> _replace(String id, BuyRequest Function(BuyRequest) f) => [
    for (final r in state.requests) r.id == id ? f(r) : r,
  ];

  /// Every (open own request × active listing) pair above the threshold.
  static List<MatchNotice> _matchesFor(MarketState s) {
    final now = DateTime.now();
    return [
      for (final r in s.requests.where(
        (r) => r.mine && r.status == RequestStatus.open,
      ))
        for (final l in s.listings.where(
          (l) => l.statusAt(now) == ListingStatus.active,
        ))
          if (matchScore(r, l, s.trustOf(l.sellerId)) case final score
              when score >= matchThreshold)
            MatchNotice(r.id, l.id, score),
    ]..sort((a, b) => b.score.compareTo(a.score));
  }
}

final marketProvider = NotifierProvider<MarketStore, MarketState>(
  MarketStore.new,
);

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
      phone: '0551110001',
      subscribed: true,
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
      phone: '0551110002',
    ),
    's3': Seller(
      id: 's3',
      name: 'مؤسسة شرورة للمعدات',
      city: 'نجران',
      verifications: {Verification.identity},
      completedDeals: 9,
      acceptedDeals: 12,
      avgResponseHours: 10,
      phone: '0551110003',
    ),
    's4': Seller(
      id: 's4',
      name: 'مزارع وادي نجران',
      city: 'نجران',
      verifications: {Verification.identity, Verification.maroof},
      completedDeals: 31,
      acceptedDeals: 33,
      avgResponseHours: 3,
      phone: '0551110004',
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
      id: 'r4',
      sector: Sector.equipment,
      title: 'مولد كهرباء للإيجار',
      specs: 'مولد ديزل 20 كيلو واط لمدة أسبوع لمناسبة',
      budgetMin: 300,
      budgetMax: 500,
      city: 'نجران',
      createdAt: ago(0),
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
      createdAt: ago(0),
    ),
    Offer(
      id: 'o2',
      requestId: 'r1',
      sellerId: 's3',
      price: 61500,
      notes: 'ستاندر، ممشى 115 ألف، الشكل ممتاز',
      createdAt: ago(0),
    ),
    Offer(
      id: 'o3',
      requestId: 'r2',
      sellerId: 's2',
      price: 22000,
      notes: 'الفيصلية، الدور الأول، مطبخ راكب',
      createdAt: ago(1),
    ),
  ];

  final listings = [
    Listing(
      id: 'l1',
      sellerId: 's3',
      sector: Sector.equipment,
      title: 'مولد ديزل للإيجار 20 كيلو واط',
      specs: 'مولد كهرباء ديزل، الإيجار بالأسبوع، التوصيل داخل نجران مجاناً',
      price: 450,
      negotiable: true,
      city: 'نجران',
      createdAt: ago(2),
      expiresAt: ago(2).add(Listing.lifetime),
    ),
    Listing(
      id: 'l2',
      sellerId: 's4',
      sector: Sector.agriculture,
      title: 'رمان نجراني — حجز الموسم',
      specs: 'رمان طائفي من مزارع الوادي، الكرتون 8 كيلو، التسليم بعد الحصاد',
      price: 45,
      negotiable: true,
      city: 'نجران',
      createdAt: ago(5),
      expiresAt: ago(5).add(Listing.lifetime),
    ),
    Listing(
      id: 'l3',
      sellerId: 's3',
      sector: Sector.equipment,
      title: 'رافعة شوكية 3 طن',
      specs: 'إيجار يومي مع السائق',
      price: 600,
      negotiable: false,
      city: 'شرورة',
      createdAt: ago(40),
      expiresAt: ago(10), // expired: shows renewal flow
    ),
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
      sellerReply: 'حياك الله، نورتنا',
    ),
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
      createdAt: ago(60),
    ),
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
      createdAt: ago(120),
    ),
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
      createdAt: ago(30),
    ),
  ];

  return MarketState(
    sellers: sellers,
    requests: requests,
    offers: offers,
    reviews: reviews,
    listings: listings,
  );
}
