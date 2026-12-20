import 'models.dart';

const Map<String, String> fieldLabels = {
  'name': 'Name',
  'nickname': 'Nickname',
  'isp_user_id': 'User ID',
  'mobile': 'Mobile',
  'plan': 'Plan',
  'plan_type': 'Plan type',
  'pon_id': 'PON ID',
  'email': 'Email',
  'address': 'Address',
  'mac': 'MAC address',
  'device_owned_by': 'Modem owned by',
  'status': 'Status',
  'install_date': 'Installed on',
  'installation_status': 'Installation',
};

String labelFor(String key) => fieldLabels[key] ?? key;

String planText(Customer c) {
  if (c.plan == null) return '';
  final type = c.planType;
  if (type == null || type.isEmpty) return '${c.plan}';
  return '${c.plan} (${type[0].toUpperCase()}${type.substring(1)})';
}

String fieldValue(Customer c, String key) {
  switch (key) {
    case 'name':
      return c.name;
    case 'nickname':
      return c.nickname ?? '';
    case 'isp_user_id':
      return c.ispUserId;
    case 'mobile':
      return c.mobile ?? '';
    case 'plan':
      return planText(c);
    case 'plan_type':
      return c.planType ?? '';
    case 'pon_id':
      return c.ponId ?? '';
    case 'email':
      return c.email ?? '';
    case 'address':
      return c.address ?? '';
    case 'mac':
      return c.mac ?? '';
    case 'device_owned_by':
      return c.deviceOwnedBy ?? '';
    case 'status':
      return c.status ?? '';
    case 'install_date':
      return c.installDate ?? '';
    case 'installation_status':
      return c.installationStatus ? 'Installed' : 'Pending';
    default:
      return (c.custom[key] ?? '').toString();
  }
}

const List<String> defaultCardFields = ['name', 'nickname', 'mobile', 'plan'];
