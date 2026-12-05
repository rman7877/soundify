import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:soundify/data/api.dart';
import 'package:soundify/data/models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // These tests use a real local server instead of the widget-test HTTP stub.
  HttpOverrides.global = null;

  late ApiClient client;
  late HttpServer server;
  late int refreshes;
  late bool rejectRefresh;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    refreshes = 0;
    rejectRefresh = false;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final response = request.response;
      response.headers.contentType = ContentType.json;
      if (request.uri.path == '/api/v1/auth/token/refresh') {
        refreshes++;
        final body =
            jsonDecode(await utf8.decoder.bind(request).join()) as Json;
        if (rejectRefresh || body['refresh'] != 'old-refresh') {
          response.statusCode = 401;
          response.write('{}');
        } else {
          await Future<void>.delayed(const Duration(milliseconds: 60));
          response.write('{"access":"new-access","refresh":"new-refresh"}');
        }
      } else if (request.headers.value('authorization') ==
          'Bearer new-access') {
        response.write('{"ok":true}');
      } else {
        response.statusCode = 401;
        response.write('{}');
      }
      await response.close();
    });
    client = ApiClient(baseUrl: 'http://127.0.0.1:${server.port}/api/v1');
    await client.saveTokens(const Tokens('old-access', 'old-refresh'));
  });

  tearDown(() async {
    client.close();
    await server.close(force: true);
  });

  Future<Response<Json>> privateRequest() =>
      client.dio.get<Json>('/users/me', options: ApiClient.private());

  test('parallel 401 responses rotate the refresh token only once', () async {
    final results = await Future.wait(
      List.generate(3, (_) => privateRequest()),
    );
    expect(
      results.map((response) => response.data?['ok']),
      everyElement(isTrue),
    );
    expect(refreshes, 1);
    final stored = await const FlutterSecureStorage().read(
      key: 'soundify.session',
    );
    expect((jsonDecode(stored!) as Json)['refresh'], 'new-refresh');
  });

  test('a rejected refresh clears both tokens and signals expiry', () async {
    rejectRefresh = true;
    var expired = 0;
    client.onExpired = () => expired++;
    await expectLater(privateRequest(), throwsA(isA<DioException>()));
    expect(refreshes, 1);
    expect(expired, 1);
    expect(
      await const FlutterSecureStorage().read(key: 'soundify.session'),
      isNull,
    );
  });

  test('a biometric session blocks private requests until unlocked', () async {
    await client.setBiometric(true);
    expect(await client.restore(), isTrue);
    expect(client.biometricEnabled, isTrue);
    await expectLater(privateRequest(), throwsA(isA<DioException>()));
    expect(refreshes, 0);
    client.unlock();
    expect((await privateRequest()).data?['ok'], isTrue);
  });
}
