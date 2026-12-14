import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app_core/app_core.dart';
import 'package:user_app/features/home/home_view.dart';

import 'package:user_app/features/orders/order_details_page.dart';
import 'package:user_app/features/orders/order_providers.dart';
import 'package:user_app/features/onboarding/user_auth_entry.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'widget_test.dart' show testApp, testOrder, testOffer, FakeOrderService;
import 'package:user_app/features/orders/order_status_page.dart';
import 'package:user_app/features/orders/order_history_view.dart';
import 'package:user_app/features/orders/create_order_page.dart';
import 'package:user_app/features/orders/order_models.dart';
import 'package:user_app/features/profile/profile_model.dart';
import 'package:user_app/features/profile/profile_provider.dart';
import 'package:user_app/features/profile/profile_view.dart';

class _Offers extends FakeOrderService {
  @override
  Future<List<DriverOffer>> loadOffers(String orderId) async => [
    testOffer('1', 'أحمد', 75),
    testOffer('2', 'كريم', 65),
    testOffer('3', 'محمد', 80),
  ];
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final font in {
      'packages/app_core/Cairo': 'packages/app_core/fonts/Cairo.ttf',
      'MaterialIcons': 'fonts/MaterialIcons-Regular.otf',
    }.entries) {
      await (FontLoader(font.key)..addFont(rootBundle.load(font.value))).load();
    }
  });
  for (final page in [
    'home',
    'intro',
    'order',
    'both',
    'offers',
    'confirm',
    'history',
    'login',
    'book',
    'profile',
    'completed',
  ]) {
    testWidgets('RTL phone preview $page', (tester) async {
      tester.view.devicePixelRatio = 1;
      final banner = WidgetsApp.debugAllowBannerOverride;
      WidgetsApp.debugAllowBannerOverride = false;
      addTearDown(() => WidgetsApp.debugAllowBannerOverride = banner);
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues({
        'user_onboarding_seen_v1': page == 'login',
      });
      await tester.pumpWidget(
        testApp(
          page == 'profile'
              ? const Scaffold(
                  appBar: AppTopBar(title: 'حسابي'),
                  body: ProfileView(),
                )
              : page == 'completed'
              ? OrderStatusPage(
                  initialOrder: testOrder(status: OrderStatus.completed),
                )
              : page == 'offers' || page == 'confirm'
              ? OrderStatusPage(initialOrder: testOrder())
              : page == 'book'
              ? const CreateOrderPage(service: ServiceType.ride)
              : page == 'history'
              ? const Scaffold(
                  appBar: AppTopBar(title: 'طلباتي'),
                  body: OrderHistoryView(),
                )
              : page == 'intro' || page == 'login'
              ? const UserAuthEntry()
              : page == 'order'
              ? OrderDetailsPage(orderId: testOrder().id)
              : Scaffold(
                  backgroundColor: Colors.white,
                  appBar: HomeBar(onAccount: () {}),
                  bottomNavigationBar: AppBottomNavigation(
                    currentIndex: 0,
                    onDestinationSelected: (_) {},
                    destinations: const [
                      NavigationDestination(
                        icon: Icon(Icons.near_me_rounded),
                        label: 'الرئيسية',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.receipt_long_outlined),
                        label: 'طلباتي',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.person_outline_rounded),
                        label: 'الحساب',
                      ),
                    ],
                  ),
                  body: HomeView(
                    onRide: () {},
                    onDelivery: () {},
                    onHistory: () {},
                    onBookAgain: (_) {},
                  ),
                ),
          overrides: [
            profileProvider.overrideWith(
              (_) async => const CustomerProfile(
                email: 'client@example.com',
                fullName: 'عميل بيكو',
              ),
            ),
            orderServiceProvider.overrideWithValue(
              _Offers()
                ..history = [
                  testOrder(status: OrderStatus.completed),
                  testOrder(
                    status: OrderStatus.expired,
                    service: ServiceType.delivery,
                  ),
                ],
            ),
            orderDetailsProvider.overrideWith((ref, id) async => testOrder()),
            serviceLoaderProvider.overrideWithValue(
              () async => page == 'both'
                  ? ServiceType.values.toSet()
                  : {ServiceType.delivery},
            ),
            orderHistoryProvider.overrideWith((_) async => const []),
          ],
        ),
      );
      await tester.pumpAndSettle();

      if (page == 'confirm') {
        await tester.tap(find.text('اختيار').first);
        await tester.pumpAndSettle();
      }
      final ctx = tester.element(find.byType(Scaffold).first);
      for (final image in tester.widgetList<Image>(find.byType(Image))) {
        await tester.runAsync(() => precacheImage(image.image, ctx));
      }
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('renders/${page.replaceAll("/", "-")}.png'),
      );
    });
  }
}
