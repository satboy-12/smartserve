import 'package:flutter_test/flutter_test.dart';
import 'package:smartserve_customer/config/supabase_config.dart';
import 'package:smartserve_customer/main.dart';

void main() {
  testWidgets('SmartServeApp renders Sprint 1 foundation screen', (tester) async {
    await tester.pumpWidget(const SmartServeApp());
    expect(find.text('SmartServe Customer App'), findsOneWidget);
  });

  test('SupabaseConfig reports unconfigured when dart-defines are empty', () {
    expect(SupabaseConfig.isConfigured, isFalse);
  });
}
