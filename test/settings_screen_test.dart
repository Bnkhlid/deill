import 'package:dill_app/models/app_models.dart';
import 'package:dill_app/screens/settings_screen.dart';
import 'package:dill_app/state/app_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('SettingsScreen renders notification, preferences, and updates sections cleanly',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final ctrl = AppController();
    ctrl.setLanguage(LanguageMode.ar);
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: SettingsScreen(
              ctrl: ctrl,
              onOpenNotifications: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('إعدادات الإشعارات والتنبيهات'), findsOneWidget);
    expect(find.text('تفضيلات المركبة والعرض'), findsOneWidget);
    expect(find.text('التحديثات والدعم الفني'), findsOneWidget);
    expect(find.text('فحص التحديثات'), findsOneWidget);
  });
}
