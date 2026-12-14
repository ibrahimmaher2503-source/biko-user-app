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
    'receipt',
    'both',
    'offers',
    'confirm',
    'history',
    'login',
    'book',
    'profile',
    'completed',
    'chat',
    'rating',
    'saved',
    'expired',
    'edit',
    'signin',
    'signup',
    'cancelled',
    'timeout',
  ]) {
    testWidgets('RTL phone preview $page', (tester) async {
      tester.view.devicePixelRatio = 1;
      final banner = WidgetsApp.debugAllowBannerOverride;
      WidgetsApp.debugAllowBannerOverride = false;
      addTearDown(() => WidgetsApp.debugAllowBannerOverride = banner);
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues({
        'user_onboarding_seen_v1': ['login', 'signin', 'signup'].contains(page),
      });
      await tester.pumpWidget(
        testApp(
          ['chat', 'rating', 'saved', 'expired'].contains(page)
              ? TripRoomPage(
                  orderId: 'sample',
                  driverName: 'أحمد',
                  destination: 'مول سيتي ستارز، مدينة نصر',
                  request: (_) async => {
                    'can_rate': true,
                    'stars': page == 'saved' ? 5 : null,
                    'open': page != 'expired',
                    'phone': page == 'expired' ? null : '+201000000000',
                    'messages': [
                      for (final (i, line) in [
                        'أنا عند المدخل الرئيسي',
                        'تمام، أنا قدام الصيدلية على الناحية التانية',
                        'شايفك، جاي لحضرتك',
                        'شكرًا على الرحلة',
                      ].indexed)
                        {
                          'id': 'm$i',
                          'at': DateTime(
                            2026,
                            12,
                            1,
                            14,
                            30 + i,
                          ).toUtc().toIso8601String(),
                          'mine': i.isOdd,
                          'text': line,
                        },
                    ],
                  },
                )
              : page == 'edit' || page == 'profile'
              ? const Scaffold(
                  appBar: AppTopBar(title: 'حسابي'),
                  body: ProfileView(),
                )
              : page == 'cancelled' || page == 'timeout'
              ? OrderStatusPage(
                  initialOrder: testOrder(
                    status: page == 'cancelled'
                        ? OrderStatus.cancelled
                        : OrderStatus.expired,
                  ),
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
              : ['intro', 'login', 'signup', 'signin'].contains(page)
              ? const UserAuthEntry()
              : page == 'order' || page == 'receipt'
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
            orderDetailsProvider.overrideWith(
              (ref, id) async => page == 'receipt'
                  ? testOrder(status: OrderStatus.completed)
                  : testOrder(),
            ),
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

      if (page == 'signin' || page == 'signup') {
        await tester.tap(
          find.text(page == 'signin' ? 'تسجيل الدخول' : 'إنشاء حساب'),
        );
        await tester.pumpAndSettle();
      }
      if (page == 'chat' || page == 'edit' || page == 'rating') {
        await tester.tap(
          page == 'chat'
              ? find.text('المحادثة')
              : page == 'rating'
              ? find.byTooltip('5 من 5')
              : find.byKey(const Key('edit-profile')),
        );
        await tester.pumpAndSettle();
      }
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
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
