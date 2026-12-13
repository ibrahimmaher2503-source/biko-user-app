import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:user_app/features/orders/order_providers.dart';
import 'package:app_core/app_core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:user_app/app/user_shell.dart';
import 'package:user_app/features/onboarding/user_auth_entry.dart';
import 'package:user_app/features/orders/order_models.dart';
import 'package:user_app/features/orders/create_order_page.dart';
import 'package:user_app/features/orders/order_details_page.dart';

GoRouter createUserRouter({
  required AuthService authService,
  required Listenable refreshListenable,
}) {
  return createAuthRouter(
    authService: authService,
    refreshListenable: refreshListenable,
    authBuilder: (_) => const UserAuthEntry(),
    homeBuilder: (_) => const UserRootPage(),
    authenticatedRoutes: [
      GoRoute(
        path: '/trip-chat/:id',
        builder: (context, state) =>
            TripRoomPage(orderId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/orders/:id',
        builder: (context, state) =>
            OrderDetailsPage(orderId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/book/:service',
        builder: (context, state) => _BookingEntry(
          service: switch (state.pathParameters['service']) {
            'delivery' => ServiceType.delivery,
            'ride' => ServiceType.ride,
            _ => null,
          },
          draft: state.extra is OrderDraft ? state.extra! as OrderDraft : null,
        ),
      ),
    ],
  );
}

class _BookingEntry extends ConsumerWidget {
  const _BookingEntry({required this.service, required this.draft});
  final ServiceType? service;
  final OrderDraft? draft;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Widget notice(String message, {VoidCallback? retry}) => Scaffold(
      appBar: AppBar(title: const Text('الحجز')),
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(message),
              if (retry != null)
                TextButton(
                  onPressed: retry,
                  child: const Text('إعادة المحاولة'),
                ),
              FilledButton(
                onPressed: () => context.go('/home'),
                child: const Text('العودة للرئيسية'),
              ),
            ],
          ),
        ),
      ),
    );
    final type = service;
    if (type == null || (draft != null && draft!.service != type)) {
      return notice('رابط الحجز غير صالح.');
    }
    final check = bookingAllowedProvider(type);
    return ref
        .watch(check)
        .when(
          loading: () =>
              const Scaffold(body: Center(child: CircularProgressIndicator())),
          error: (_, _) => notice(
            'تعذر التحقق من الخدمة.',
            retry: () => ref.invalidate(check),
          ),
          data: (allowed) => allowed
              ? CreateOrderPage(service: type, prefill: draft)
              : notice('الخدمة غير متاحة حاليًا.'),
        );
  }
}
