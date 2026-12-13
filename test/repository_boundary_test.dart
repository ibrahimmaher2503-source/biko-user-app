import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:user_app/features/orders/order_models.dart';
import 'package:user_app/features/orders/order_providers.dart';
import 'package:user_app/features/orders/order_service.dart';
import 'package:user_app/features/orders/order_status_page.dart';
import 'widget_test.dart' show testOrder;

class _Offers extends Fake implements OrderStatusRepository {
  final calls = <String>[];
  @override
  Future<List<DriverOffer>> loadOffers(String orderId) async {
    calls.add(orderId);
    return const [];
  }
}

void main() {
  test(
    'bidding controller needs only status reads and ignores late completion after disposal',
    () async {
      final status = _Offers();
      final scope = ProviderContainer(
        overrides: [
          orderStatusRepositoryProvider.overrideWithValue(status),
          orderServiceProvider.overrideWith(
            (_) => throw StateError('unexpected SDK access'),
          ),
        ],
      );
      addTearDown(scope.dispose);
      final order = testOrder();
      final controller = OrderStatusController(scope, order);
      controller.dispose();
      await Future<void>.delayed(Duration.zero);
      expect(status.calls, [order.id]);
    },
  );
}
