import 'package:clicksone_csr_dashboard/csr/screens/config_error_app.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('A build without Firebase settings says so', (tester) async {
    await tester.pumpWidget(const ConfigErrorApp());
    expect(find.byKey(const ValueKey('csr-config-error')), findsOneWidget);
  });
}
