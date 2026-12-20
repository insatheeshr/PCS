import 'package:flutter_test/flutter_test.dart';
import 'package:pcs_app/models.dart';

void main() {
  test('Customer parses plan and plan type', () {
    final c = Customer.fromJson({
      'id': 1,
      'service_id': 2,
      'name': 'Ravi',
      'isp_user_id': 'u1',
      'plan': 399,
      'plan_type': 'yearly',
      'has_password': true,
      'installation_status': true,
      'location_missing': false,
    });
    expect(c.plan, 399);
    expect(c.planType, 'yearly');
    expect(c.hasPassword, true);
  });
}
