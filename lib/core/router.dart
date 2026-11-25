import 'package:go_router/go_router.dart';

import '../features/home/home_screen.dart';
import '../features/requests/create_request_screen.dart';
import '../features/requests/request_details_screen.dart';
import '../features/reviews/review_screen.dart';
import '../features/reviews/seller_screen.dart';

final appRouter = GoRouter(
  routes: [
    GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
    GoRoute(
      path: '/request/new',
      builder: (_, _) => const CreateRequestScreen(),
    ),
    GoRoute(
      path: '/request/:id',
      builder: (_, s) => RequestDetailsScreen(requestId: s.pathParameters['id']!),
      routes: [
        GoRoute(
          path: 'review',
          builder: (_, s) => ReviewScreen(requestId: s.pathParameters['id']!),
        ),
      ],
    ),
    GoRoute(
      path: '/seller/:id',
      builder: (_, s) => SellerScreen(sellerId: s.pathParameters['id']!),
    ),
  ],
);
