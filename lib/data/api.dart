import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:synchronized/synchronized.dart';

import 'models.dart';

const apiBaseUrl = 'https://soundify.easyfound.ir/api/v1';

class ApiClient {
  ApiClient({String baseUrl = apiBaseUrl})
    : dio = _makeDio(baseUrl),
      _auth = _makeDio(baseUrl) {
    dio.interceptors.add(
      InterceptorsWrapper(onRequest: _authorize, onError: _retryUnauthorized),
    );
  }

  static Dio _makeDio(String url) => Dio(
    BaseOptions(
      baseUrl: url,
      connectTimeout: const Duration(seconds: 12),
      sendTimeout: const Duration(seconds: 12),
      receiveTimeout: const Duration(seconds: 15),
      headers: {'Accept': 'application/json'},
      contentType: Headers.jsonContentType,
    ),
  );

  static const _sessionKey = 'soundify.session';
  static Options private() => Options(extra: {'private': true});

  final Dio dio;
  // The separate client prevents a failed refresh from re-entering the interceptor.
  final Dio _auth;
  final _storage = const FlutterSecureStorage();
  final Lock _storageLock = Lock();
  Tokens? _tokens;
  Object _session = Object();
  bool biometricEnabled = false;
  // Email of the saved account, so biometric can stay on for the same user.
  String? _email;
  bool _locked = false;
  Future<void>? _refreshing;
  void Function()? onExpired;

  Future<bool> restore() async {
    final value = await _storage.read(key: _sessionKey);
    if (value == null) return false;
    final data = jsonDecode(value) as Json;
    biometricEnabled = data['biometric'] == true;
    _email = data['email'] as String?;
    _locked = biometricEnabled;
    _tokens = Tokens.fromJson(data);
    return true;
  }

  void unlock() => _locked = false;

  Future<void> setBiometric(bool enabled) =>
      _storageLock.synchronized(() async {
        final tokens = _tokens;
        if (tokens == null) return;
        await _writeTokens(tokens, enabled);
        biometricEnabled = enabled;
      });

  Future<void> saveTokens(Tokens tokens, {String? email}) =>
      _storageLock.synchronized(() async {
        // Signing in again with the password keeps biometric on only if it
        // is the same account that turned it on.
        final keepBiometric =
            biometricEnabled && email != null && email == _email;
        _email = email;
        await _writeTokens(tokens, keepBiometric);
        _session = Object();
        _refreshing = null;
        _tokens = tokens;
        _locked = false;
        biometricEnabled = keepBiometric;
      });

  Future<void> _writeTokens(Tokens tokens, bool biometric) => _storage.write(
    key: _sessionKey,
    value: jsonEncode({
      ...tokens.toJson(),
      'biometric': biometric,
      'email': ?_email,
    }),
  );

  void _authorize(RequestOptions request, RequestInterceptorHandler handler) {
    if (request.extra['private'] == true) {
      request.extra['session'] ??= _session;
      if (_locked ||
          _tokens == null ||
          !identical(request.extra['session'], _session)) {
        handler.reject(
          DioException(
            requestOptions: request,
            response: Response(requestOptions: request, statusCode: 401),
            type: DioExceptionType.badResponse,
          ),
        );
        return;
      }
      request.headers['Authorization'] = 'Bearer ${_tokens!.access}';
    }
    handler.next(request);
  }

  Future<void> _retryUnauthorized(
    DioException error,
    ErrorInterceptorHandler handler,
  ) async {
    final request = error.requestOptions;
    final before = _tokens;
    if (error.response?.statusCode != 401 ||
        request.extra['private'] != true ||
        request.extra['retry'] == false ||
        _locked ||
        !identical(request.extra['session'], _session) ||
        before == null) {
      handler.next(error);
      return;
    }

    try {
      // A request sent before another request rotated the token can reuse the new token.
      if (request.headers['Authorization'] == 'Bearer ${before.access}') {
        final refresh = _refreshing ??= _refresh(before);
        try {
          await refresh;
        } finally {
          if (identical(_refreshing, refresh)) _refreshing = null;
        }
      }
      if (_tokens == null || !identical(request.extra['session'], _session)) {
        handler.next(error);
        return;
      }
      request.extra['retry'] = false;
      handler.resolve(await dio.fetch<dynamic>(request));
    } on DioException catch (failure) {
      handler.next(failure);
    } catch (_) {
      handler.next(error);
    }
  }

  Future<void> _refresh(Tokens before) async {
    try {
      final response = await _auth.post<Json>(
        '/auth/token/refresh',
        data: {'refresh': before.refresh},
      );
      final updated = Tokens.fromJson(response.data!);
      await _storageLock.synchronized(() async {
        if (!identical(_tokens, before)) return;
        // Refresh tokens rotate on the server, so store the pair together.
        await _writeTokens(updated, biometricEnabled);
        _tokens = updated;
      });
    } on DioException catch (error) {
      if ({400, 401, 403}.contains(error.response?.statusCode)) {
        // Leaving the app offline should not clear a valid session.
        final expired = await _storageLock.synchronized(() async {
          if (!identical(_tokens, before)) return false;
          await _clearLocked();
          return true;
        });
        if (expired) onExpired?.call();
      }
      rethrow;
    }
  }

  Future<void> signOut() async {
    final tokens = _tokens;
    await _storageLock.synchronized(_clearLocked);
    if (tokens == null) return;
    try {
      await _auth.post<void>(
        '/auth/logout',
        data: {'refresh': tokens.refresh},
        options: Options(headers: {'Authorization': 'Bearer ${tokens.access}'}),
      );
    } on DioException {
      // The local session is already gone. Logout is still possible while offline.
    }
  }

  Future<void> _clearLocked() async {
    await _storage.delete(key: _sessionKey);
    _tokens = null;
    _session = Object();
    _refreshing = null;
    _locked = false;
    biometricEnabled = false;
    _email = null;
  }

  void close() {
    dio.close(force: true);
    _auth.close(force: true);
  }
}

String? apiErrorCode(Object error) {
  if (error is! DioException) return null;
  final data = error.response?.data;
  final body = data is Map ? data['error'] : null;
  return body is Map && body['code'] is String ? body['code'] as String : null;
}

String errorText(Object error) {
  if (error is! DioException) return 'مشکلی پیش آمد. دوباره تلاش کنید.';
  final response = error.response;
  if (response == null) return 'ارتباط با سرور برقرار نشد. دوباره تلاش کنید.';
  if (response.statusCode == 429) return 'کمی صبر کنید و دوباره تلاش کنید.';
  return switch (apiErrorCode(error)) {
    'invalid_credentials' => 'ایمیل یا رمز عبور درست نیست.',
    'account_not_verified' => 'ابتدا ایمیل حساب را تأیید کنید.',
    'account_disabled' => 'این حساب غیرفعال است.',
    'email_already_exists' => 'این ایمیل قبلاً ثبت شده است.',
    'username_already_exists' => 'این نام کاربری قبلاً استفاده شده است.',
    'invalid_otp' => 'کد تأیید درست نیست.',
    'otp_expired' => 'کد منقضی شده. کد تازه بگیرید.',
    'otp_attempts_exceeded' => 'تعداد تلاش‌ها تمام شد. کد تازه بگیرید.',
    'weak_password' => 'رمز عبور باید حداقل ۸ نویسه داشته باشد.',
    'user_not_found' => 'حسابی با این ایمیل پیدا نشد.',
    'invalid_email' => 'ایمیل معتبر نیست.',
    'missing_fields' => 'همهٔ فیلدهای لازم را پر کنید.',
    _ when response.statusCode == 401 => 'برای ادامه دوباره وارد حساب شوید.',
    _ when response.statusCode == 409 => 'این مورد از قبل ثبت شده است.',
    _ when (response.statusCode ?? 0) >= 500 => 'سرور موقتاً در دسترس نیست.',
    _ => 'درخواست انجام نشد. دوباره تلاش کنید.',
  };
}
