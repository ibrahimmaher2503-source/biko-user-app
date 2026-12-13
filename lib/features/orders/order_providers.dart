import 'package:app_core/app_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:user_app/features/orders/order_service.dart';
import 'package:user_app/features/orders/order_models.dart';

const orderHistoryLimit = 30;

final orderServiceProvider = Provider<OrderService>((ref) {
  return OrderService(Supabase.instance.client);
});

final activeOrderProvider = FutureProvider<CustomerOrder?>((ref) {
  return ref.watch(orderServiceProvider).loadActiveOrder();
});

final orderHistoryProvider = FutureProvider<List<CustomerOrder>>((ref) {
  return ref.watch(orderHistoryPageProvider.future).then((page) => page.orders);
});

final orderHistoryPageProvider = FutureProvider<OrderHistoryPage>((ref) {
  return ref.watch(orderServiceProvider).loadHistoryPage();
});

final orderDetailsProvider = FutureProvider.autoDispose
    .family<CustomerOrder, String>((ref, orderId) {
      return ref.watch(orderServiceProvider).loadOrder(orderId);
    });

final bookingRepositoryProvider = Provider<BookingRepository>(
  (ref) => ref.watch(orderServiceProvider),
);
final orderStatusRepositoryProvider = Provider<OrderStatusRepository>(
  (ref) => ref.watch(orderServiceProvider),
);

// Recheck each new booking independently of the home screen snapshot.
final serviceLoaderProvider = Provider<Future<Set<ServiceType>> Function()>(
  (ref) => ref.watch(orderServiceProvider).enabledServices,
);
final homeServicesProvider = FutureProvider.autoDispose<Set<ServiceType>>(
  (ref) => ref.watch(serviceLoaderProvider)(),
);
final bookingAllowedProvider = FutureProvider.autoDispose
    .family<bool, ServiceType>(
      (ref, type) async =>
          (await ref.watch(serviceLoaderProvider)()).contains(type),
    );
