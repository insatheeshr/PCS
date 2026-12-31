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
  'activation_date': 'Activated on',
  'expiry_date': 'Expires on',
};

String labelFor(String key) => fieldLabels[key] ?? key;

const planTypeLabels = {
  'monthly': 'Monthly',
  'quarterly': 'Quarterly',
  'halfyearly': 'Half-yearly',
  'yearly': 'Yearly',
};

String planTypeText(String? type) => type == null || type.isEmpty ? '' : (planTypeLabels[type] ?? type);

String planText(Customer c) {
  final type = planTypeText(c.planType);
  if (c.plan == null) return type;
  if (type.isEmpty) return '${c.plan}';
  return '${c.plan} ($type)';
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
      return planTypeText(c.planType);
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
    case 'activation_date':
      return c.activationDate ?? '';
    case 'expiry_date':
      return c.expiryDate ?? '';
    default:
      return (c.custom[key] ?? '').toString();
  }
}

const List<String> defaultCardFields = ['name', 'nickname', 'mobile', 'plan'];
