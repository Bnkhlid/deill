import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:dill_app/main.dart';
import 'package:dill_app/state/app_controller.dart';

void main() {
  testWidgets('DillApp renders root widget', (WidgetTester tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AppController(),
        child: const DillApp(),
      ),
    );
    expect(find.byType(DillApp), findsOneWidget);
  });
}
