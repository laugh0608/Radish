import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:radish_flutter/core/config/app_environment.dart';
import 'package:radish_flutter/core/network/native_instance_discovery.dart';
import 'package:radish_flutter/core/storage/string_preference_store.dart';
import 'package:radish_flutter/core/theme/radish_theme.dart';
import 'package:radish_flutter/features/connection/server_selection_controller.dart';
import 'package:radish_flutter/features/connection/server_selector.dart';

part 'server_selection_cases.dart';

const _local = 'https://localhost:5443';
const _development = NativeInstanceDiscovery(AppEnvironment.development());
final _production = NativeInstanceDiscovery(
  AppEnvironment.fromDartDefines(defines: const {
    'RADISH_ENVIRONMENT': 'production',
    'RADISH_GATEWAY_BASE_URL': 'https://original.radishx.com',
  }),
);

void main() {
  final fixture =
      File('test/fixtures/native_instance_v1.json').readAsStringSync();
  final document = jsonDecode(fixture) as Map<String, dynamic>;
  registerServerSelectionCases(document);

  test(
      'reads the Auth fixture without credentials, redirects or TLS exceptions',
      () async {
    final client = _Client(_Response.text(fixture));
    final instance = await client.discover();
    expect(instance.gateway.toString(), '$_local/');
    expect(instance.instanceId, document['voInstanceId']);
    expect(instance.issuer, document['voIssuer']);
    expect(client.requests, [Uri.parse('$_local/connect/radish-instance')]);
    expect(client.request.followRedirects, isFalse);
    expect(client.request.headers.values, {
      'accept': ['application/json'],
      'accept-encoding': ['identity'],
    });
    expect(client.autoUncompress, isFalse);
    expect(client.connectionTimeout, const Duration(seconds: 5));
    expect(client.forceClosed, isTrue);
  });

  test(
      'normalizes origin and accepts a compatible range without adopting foreign endpoints',
      () async {
    final client = _Client(_Response.json({
      ...document,
      'voIssuer': 'https://community.radishx.com/',
      'voProtocolMax': 2,
      'voCapabilities': [
        ...document['voCapabilities'] as List,
        'new-capability'
      ],
      'token_endpoint': 'https://other.radishx.com/connect/token',
    }));
    final instance = await client.discover(
      address: 'HTTPS://Community.RadishX.com:443/',
      discovery: _production,
    );
    expect(instance.gateway.toString(), 'https://community.radishx.com/');
    expect(client.requests.single.host, 'community.radishx.com');
    expect(
        _production.environment.gatewayBaseUrl, 'https://original.radishx.com');
  });

  test('rejects non-origin input and unsafe distribution targets before any IO',
      () async {
    for (final address in [
      '',
      'http://community.radishx.com',
      'https://user:pass@community.radishx.com',
      'https://@community.radishx.com',
      'https://community.radishx.com/api/..',
      'https://community.radishx.com?',
      'https://community.radishx.com/#',
      'https://community.radishx.com:',
      'https://community.radishx.com:0',
      'https://community.radishx.com:65536',
      'https://community.radishx.com.',
      'https://community.radishx.com%2f',
      'https://community.radishx.com//',
      'https://invalid..name',
      'https://example.com',
      'https://demo.invalid',
      'https://gateway.local',
      'https://gateway',
      'https://127.0.0.1',
      'https://127.1',
      'https://0x7f.0x1',
      'https://[::1]',
      _local,
    ]) {
      final future = HttpOverrides.runZoned(
        () => _production.discover(address),
        createHttpClient: (_) => fail('unexpected HTTP client for $address'),
      );
      await expectLater(
          future, throwsA(InstanceDiscoveryFailure.invalidAddress),
          reason: address);
    }
  });

  test(
      'never follows redirects, retries or decodes an error as a valid instance',
      () async {
    for (final (status, reason) in [
      (301, InstanceDiscoveryFailure.redirect),
      (307, InstanceDiscoveryFailure.redirect),
      (404, InstanceDiscoveryFailure.unsupported),
      (401, InstanceDiscoveryFailure.unavailable),
      (503, InstanceDiscoveryFailure.unavailable),
    ]) {
      final response = _Response.text(fixture, status: status);
      response.headers.set(
          'location', status == 301 ? '/other' : 'https://other.radishx.com');
      final client = _Client(response);
      await expectLater(client.discover(), throwsA(reason));
      expect(client.requests, hasLength(1));
      expect(client.request.followRedirects, isFalse);
      expect(client.forceClosed, isTrue);
    }
  });

  test('distinguishes transport and TLS failures without exposing their detail',
      () async {
    for (final (error, reason) in [
      (
        const HandshakeException('certificate'),
        InstanceDiscoveryFailure.untrustedCertificate
      ),
      (const SocketException('network'), InstanceDiscoveryFailure.network),
    ]) {
      final client = _Client(_Response.text(fixture), error: error);
      await expectLater(client.discover(), throwsA(reason));
      expect(client.forceClosed, isTrue);
    }
  });

  testWidgets('the total deadline includes a stalled body', (tester) async {
    final client =
        _Client(_Response(Stream.fromFuture(Completer<List<int>>().future)));
    final check = expectLater(
        client.discover(), throwsA(InstanceDiscoveryFailure.timeout));
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));
    await check;
    expect(client.forceClosed, isTrue);
  });

  test('bounds both declared and streamed bytes even without Content-Length',
      () async {
    for (final response in [
      _Response.text(fixture)..contentLength = 8193,
      _Response(Stream.fromIterable([
        List.filled(8192, 32),
        [32]
      ])),
    ]) {
      final client = _Client(response);
      await expectLater(client.discover(),
          throwsA(InstanceDiscoveryFailure.responseTooLarge));
      expect(client.forceClosed, isTrue);
    }
    final padded = fixture.padRight(8192);
    expect((await _Client(_Response.text(padded)).discover()).issuer,
        document['voIssuer']);
  });

  test(
      'rejects HTML, malformed or compressed bodies and invalid response shapes',
      () async {
    for (final response in [
      _Response.text(fixture)..headers.set('content-type', 'text/html'),
      _Response.text(fixture)
        ..headers.set('content-type', 'application/json; charset=latin1'),
      _Response.text(fixture)..headers.set('content-encoding', 'gzip'),
      _Response(Stream.value([255])),
      _Response.text('{'),
      _Response.text('[]'),
      _Response.json({}),
      for (final invalid in [
        {'voProduct': 'other'},
        {'voInstanceId': 'other'},
        {'voInstanceId': '00000000-0000-0000-0000-000000000000'},
        {'voIssuer': null},
        {'voProtocolMin': '1'},
        {'voProtocolMax': 1.0},
        {'voProtocolMin': 0},
        {'voProtocolMin': 2},
        {
          'voCapabilities': [true]
        },
        {'voCapabilities': {}},
      ])
        _Response.json({...document, ...invalid}),
    ]) {
      await expectLater(_Client(response).discover(),
          throwsA(InstanceDiscoveryFailure.invalidResponse));
    }
  });

  test('compares the exact expected issuer and rejects incompatible servers',
      () async {
    for (final issuer in [
      'https://other.radishx.com/',
      'https://localhost:5444/',
      '$_local/auth',
      _local,
      'https://LOCALHOST:5443/',
      'http://localhost:5443/',
    ]) {
      final client = _Client(_Response.json({...document, 'voIssuer': issuer}));
      await expectLater(
          client.discover(), throwsA(InstanceDiscoveryFailure.issuerMismatch));
    }
    final newer =
        _Response.json({...document, 'voProtocolMin': 2, 'voProtocolMax': 3});
    await expectLater(_Client(newer).discover(),
        throwsA(InstanceDiscoveryFailure.incompatibleProtocol));
    for (final missing in ['oidc-code-s256', 'authorization-response-iss']) {
      final capabilities = List.of(document['voCapabilities'] as List)
        ..remove(missing);
      final response =
          _Response.json({...document, 'voCapabilities': capabilities});
      await expectLater(_Client(response).discover(),
          throwsA(InstanceDiscoveryFailure.missingCapability));
    }
  });
}

class _Client extends Fake implements HttpClient {
  _Client(_Response response, {this.error}) : request = _Request(response);
  final _Request request;
  final Exception? error;
  final requests = <Uri>[];
  bool forceClosed = false;
  @override
  bool autoUncompress = true;
  @override
  Duration? connectionTimeout;

  Future<DiscoveredNativeInstance> discover({
    String address = _local,
    NativeInstanceDiscovery discovery = _development,
  }) {
    return HttpOverrides.runZoned(
      () => discovery.discover(address),
      createHttpClient: (_) => this,
    );
  }

  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    requests.add(url);
    if (error != null) throw error!;
    return request;
  }

  @override
  void close({bool force = false}) => forceClosed = force;
}

class _Request extends Fake implements HttpClientRequest {
  _Request(this.response);
  final _Response response;
  @override
  final _Headers headers = _Headers();
  @override
  bool followRedirects = true;

  @override
  Future<HttpClientResponse> close() async => response;
}

class _Headers extends Fake implements HttpHeaders {
  final values = <String, List<String>>{};
  @override
  List<String>? operator [](String name) => values[name];
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    values[name] = [value.toString()];
  }
}

class _Response extends StreamView<List<int>> implements HttpClientResponse {
  _Response(super.stream, {this.statusCode = 200});
  _Response.text(String body, {int status = 200})
      : this(Stream.value(utf8.encode(body)), statusCode: status);
  _Response.json(Map<String, dynamic> value) : this.text(jsonEncode(value));
  @override
  final int statusCode;
  @override
  final _Headers headers = _Headers()
    ..set('content-type', 'application/json; charset=utf-8');
  @override
  int contentLength = -1;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
