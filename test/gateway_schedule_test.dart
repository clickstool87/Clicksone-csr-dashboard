import 'package:clicksone_csr_dashboard/csr/data/gateway_schedule.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('No payment deadline or final warning', () {
    final start = DateTime.utc(2026);
    final first = start.add(const Duration(hours: 24));
    expect(const GatewaySchedule().dates(start), {
      'firstReminderDueAt': first,
      'paymentNextActionAt': first,
    });
  });
}
