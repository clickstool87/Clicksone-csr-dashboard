import 'package:clicksone_csr_dashboard/csr/data/csr_auth.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  bool allowed(Map<String, dynamic>? team, {bool verified = true}) =>
      canOpenCsrDashboard(emailVerified: verified, team: team);

  test('A verified, active admin opens the dashboard', () {
    expect(allowed({'role': 'admin', 'active': true}), isTrue);
  });

  test('Everyone else is refused', () {
    expect(allowed(null), isFalse, reason: 'not on the team');
    expect(allowed({'role': 'admin', 'active': false}), isFalse);
    expect(allowed({'role': 'admin'}), isFalse, reason: 'active not set');
    expect(allowed({'role': 'admin', 'active': 'true'}), isFalse);
    expect(allowed({'role': 'csr', 'active': true}), isFalse);
    expect(
      allowed({'role': 'admin', 'active': true}, verified: false),
      isFalse,
      reason: 'email not verified',
    );
  });

  test('The staff session has its own Firebase app, not the default one', () {
    expect(csrFirebaseAppName, 'clicksone-csr');
  });
}
