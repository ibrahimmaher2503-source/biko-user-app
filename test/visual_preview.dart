import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app_core/app_core.dart';
import 'package:user_app/features/home/home_view.dart';

import 'package:user_app/features/orders/order_providers.dart';
import 'package:user_app/features/onboarding/user_auth_entry.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'widget_test.dart' show testApp;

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
  for (final page in ['home', 'intro']) {
    testWidgets('RTL phone preview $page', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        testApp(
          page == 'intro'
              ? const UserAuthEntry()
              : Scaffold(
                  appBar: const AppTopBar(title: 'بيكو'),
                  body: HomeView(
                    onRide: () {},
                    onDelivery: () {},
                    onHistory: () {},
                    onBookAgain: (_) {},
                  ),
                ),
          overrides: [
            serviceLoaderProvider.overrideWithValue(
              () async => {ServiceType.delivery},
            ),
            orderHistoryProvider.overrideWith((_) async => const []),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(
        find.byType(Scaffold).first,
        matchesGoldenFile('renders/${page.replaceAll("/", "-")}.png'),
      );
    });
  }
}
