import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import 'platform/storage.dart';

import 'models.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.status});
  final String message;
  final int? status;

  @override
  String toString() => message;
}

/// All talking to the PCS backend happens here.
class Api {
  Api._();
  static final Api instance = Api._();

  late Dio _dio;
  String serverUrl = '';
  String? token;

  /// Called when the server says the login has expired.
  void Function()? onUnauthorized;

  Future<void> init() async {
    // The web app is served by the PCS server itself, so it always talks to that same address.
    serverUrl = kIsWeb ? Uri.base.origin : (await AppStorage.read('server_url') ?? '');
    token = await AppStorage.read('token');
    _build();
  }

  void _build() {
    _dio = Dio(BaseOptions(
      baseUrl: serverUrl.isEmpty ? 'http://localhost' : serverUrl,
      connectTimeout: const Duration(seconds: 10),
      sendTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 30),
    ));
    _dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
      final t = token;
      if (t != null) options.headers['Authorization'] = 'Bearer $t';
      handler.next(options);
    }));
  }

  Future<void> setServer(String input) async {
    var url = input.trim();
    while (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    if (url.isNotEmpty && !url.startsWith('http://') && !url.startsWith('https://')) {
      url = 'http://$url';
    }
    serverUrl = url;
    if (!kIsWeb) await AppStorage.write('server_url', url);
    _build();
  }

  Future<void> clearToken() async {
    token = null;
    await AppStorage.delete('token');
  }

  ApiException _toException(DioException e, {required bool auth}) {
    final code = e.response?.statusCode;
    if (code == 401 && auth && token != null) {
      onUnauthorized?.call();
      return ApiException('Your session has ended. Please sign in again.', status: 401);
    }
    if (code != null) {
      final data = e.response?.data;
      if (data is Map && data['detail'] != null) {
        final d = data['detail'];
        if (d is String) return ApiException(d, status: code);
        if (d is List) {
          final msgs = d
              .map((x) => x is Map ? (x['msg'] ?? '').toString() : x.toString())
              .map((m) => m.replaceFirst('Value error, ', ''))
              .where((m) => m.isNotEmpty)
              .join('\n');
          if (msgs.isNotEmpty) return ApiException(msgs, status: code);
        }
      }
      return ApiException('The server returned an error ($code).', status: code);
    }
    return ApiException(
        'Cannot reach the server. Check the server address, and that the phone is on the same Wi-Fi.');
  }

  Future<T> _run<T>(Future<Response<dynamic>> Function() request, T Function(dynamic) parse,
      {bool auth = true}) async {
    try {
      final r = await request();
      return parse(r.data);
    } on DioException catch (e) {
      throw _toException(e, auth: auth);
    }
  }

  /// Quick check used by the "Test connection" button on the sign-in screen.
  Future<void> health() => _run(() => _dio.get('/api/health'), (_) {}, auth: false);

  // ---- sign in -------------------------------------------------------------

  Future<void> login(String username, String password) async {
    final t = await _run<String>(
      () => _dio.post('/api/auth/login', data: {'username': username, 'password': password}),
      (d) => (d as Map)['access_token'] as String,
      auth: false,
    );
    token = t;
    await AppStorage.write('token', t);
  }

  Future<User> me() =>
      _run(() => _dio.get('/api/me'), (d) => User.fromJson(Map<String, dynamic>.from(d as Map)));

  Future<User> updateMe(Map<String, dynamic> body) => _run(
        () => _dio.patch('/api/me', data: body),
        (d) => User.fromJson(Map<String, dynamic>.from(d as Map)),
      );

  Future<void> changePassword(String current, String next) => _run(
        () => _dio.post('/api/me/password', data: {'current_password': current, 'new_password': next}),
        (_) {},
      );

  // ---- admin: staff ---------------------------------------------------------

  Future<List<User>> users() => _run(
        () => _dio.get('/api/users'),
        (d) => (d as List).map((e) => User.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
      );

  Future<User> createUser(Map<String, dynamic> body) => _run(
        () => _dio.post('/api/users', data: body),
        (d) => User.fromJson(Map<String, dynamic>.from(d as Map)),
      );

  Future<User> updateUser(int id, Map<String, dynamic> body) => _run(
        () => _dio.patch('/api/users/$id', data: body),
        (d) => User.fromJson(Map<String, dynamic>.from(d as Map)),
      );

  /// Returns the temporary password. The old password can never be read back.
  Future<String> resetPassword(int id) => _run(
        () => _dio.post('/api/users/$id/reset-password'),
        (d) => (d as Map)['temporary_password'] as String,
      );

  // ---- admin: services ------------------------------------------------------

  Future<Service> createService(Map<String, dynamic> body) => _run(
        () => _dio.post('/api/services', data: body),
        (d) => Service.fromJson(Map<String, dynamic>.from(d as Map)),
      );

  Future<Service> updateService(int id, Map<String, dynamic> body) => _run(
        () => _dio.patch('/api/services/$id', data: body),
        (d) => Service.fromJson(Map<String, dynamic>.from(d as Map)),
      );

  Future<Service> setCardFields(int id, List<String> fields) => _run(
        () => _dio.put('/api/services/$id/card-fields', data: {'fields': fields}),
        (d) => Service.fromJson(Map<String, dynamic>.from(d as Map)),
      );

  // ---- services and dashboard ----------------------------------------------

  Future<List<Service>> services() => _run(
        () => _dio.get('/api/services'),
        (d) => (d as List).map((e) => Service.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
      );

  Future<Map<String, dynamic>> dashboard({int? serviceId}) => _run(
        () => _dio.get('/api/dashboard',
            queryParameters: {if (serviceId != null) 'service_id': serviceId}),
        (d) => Map<String, dynamic>.from(d as Map),
      );

  // ---- customers -----------------------------------------------------------

  Future<CustomerPage> customers({
    int? serviceId,
    String? q,
    String? status,
    String? installation,
    String? location,
    String? renewal, // 'expired' | 'today' | 'soon' | 'missing'
    int limit = 40,
    int offset = 0,
  }) =>
      _run(
        () => _dio.get('/api/customers', queryParameters: {
          if (serviceId != null) 'service_id': serviceId,
          if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
          if (status != null) 'status': status,
          if (installation != null) 'installation': installation,
          if (location != null) 'location': location,
          if (renewal != null) 'renewal': renewal,
          'limit': limit,
          'offset': offset,
        }),
        (d) {
          final m = Map<String, dynamic>.from(d as Map);
          final items = (m['items'] as List)
              .map((e) => Customer.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList();
          return CustomerPage(items, (m['total'] as num).toInt());
        },
      );

  // ---- renewals (prepaid services) ----
  Future<Map<String, dynamic>> renewalSummary({int? serviceId}) => _run(
        () => _dio.get('/api/renewals/summary', queryParameters: {if (serviceId != null) 'service_id': serviceId}),
        (d) => Map<String, dynamic>.from(d as Map),
      );

  Future<Map<String, dynamic>> renewalSync(int serviceId, List<int> bytes, String filename, {bool apply = false}) {
    final form = FormData.fromMap({'file': MultipartFile.fromBytes(bytes, filename: filename)});
    return _run(
      () => _dio.post('/api/renewals/sync',
          queryParameters: {'service_id': serviceId, 'apply': apply},
          data: form,
          options: Options(sendTimeout: const Duration(minutes: 2), receiveTimeout: const Duration(minutes: 2))),
      (d) => Map<String, dynamic>.from(d as Map),
    );
  }

  Future<Customer> addRenewalNote(int id, String note) => _run(
        () => _dio.post('/api/customers/$id/renewal-note', data: {'note': note}),
        (d) => Customer.fromJson(Map<String, dynamic>.from(d as Map)),
      );

  Future<Customer> customer(int id, {bool revealPassword = false}) => _run(
        () => _dio.get('/api/customers/$id',
            queryParameters: {if (revealPassword) 'reveal_password': true}),
        (d) => Customer.fromJson(Map<String, dynamic>.from(d as Map)),
      );

  Future<Customer> createCustomer(Map<String, dynamic> body) => _run(
        () => _dio.post('/api/customers', data: body),
        (d) => Customer.fromJson(Map<String, dynamic>.from(d as Map)),
      );

  Future<Customer> updateCustomer(int id, Map<String, dynamic> body) => _run(
        () => _dio.patch('/api/customers/$id', data: body),
        (d) => Customer.fromJson(Map<String, dynamic>.from(d as Map)),
      );

  Future<void> deleteCustomer(int id) =>
      _run(() => _dio.delete('/api/customers/$id'), (_) {});

  // ---- Excel import and export (admin) ----
  Future<Map<String, dynamic>> importPreview(int serviceId, List<int> bytes, String filename,
          {bool swapDates = false}) =>
      _importCall('preview', serviceId, bytes, filename, swapDates);

  Future<Map<String, dynamic>> importCommit(int serviceId, List<int> bytes, String filename,
          {bool swapDates = false}) =>
      _importCall('commit', serviceId, bytes, filename, swapDates);

  Future<Map<String, dynamic>> _importCall(
      String action, int serviceId, List<int> bytes, String filename, bool swapDates) {
    final form = FormData.fromMap({'file': MultipartFile.fromBytes(bytes, filename: filename)});
    return _run(
      () => _dio.post('/api/imports/$action',
          queryParameters: {'service_id': serviceId, 'swap_ambiguous_dates': swapDates},
          data: form,
          options: Options(sendTimeout: const Duration(minutes: 2), receiveTimeout: const Duration(minutes: 2))),
      (d) => Map<String, dynamic>.from(d as Map),
    );
  }

  Future<List<int>> exportService(int serviceId, {bool includePasswords = false}) => _run(
        () => _dio.get<List<int>>('/api/export/$serviceId.xlsx',
            queryParameters: {'include_passwords': includePasswords},
            options: Options(responseType: ResponseType.bytes, receiveTimeout: const Duration(minutes: 2))),
        (d) => List<int>.from(d as List),
      );

  Future<Customer> completeInstallation(int id, LocationReading reading, {String? ponId}) => _run(
        () => _dio.post('/api/customers/$id/installation', data: {
          'location': reading.toJson(),
          if (ponId != null && ponId.isNotEmpty) 'pon_id': ponId,
        }),
        (d) => Customer.fromJson(Map<String, dynamic>.from(d as Map)),
      );

  Future<Customer> captureLocation(int id, LocationReading reading) => _run(
        () => _dio.post('/api/customers/$id/location', data: reading.toJson()),
        (d) => Customer.fromJson(Map<String, dynamic>.from(d as Map)),
      );
}
