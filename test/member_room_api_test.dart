import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toggle_me/features/onboarding/presentation/member_setup_screen.dart';
import 'package:toggle_me/core/network/member_api.dart';
import 'package:toggle_me/features/auth/data/token_storage.dart';
import 'package:toggle_me/features/auth/data/guest_session.dart';
import 'package:toggle_me/features/feed/data/feed_repository.dart';
import 'package:toggle_me/core/network/api_client.dart';
import 'package:toggle_me/features/room/data/room_repository.dart';
import 'package:toggle_me/features/room/data/room_weather_service.dart';
import 'package:toggle_me/features/room/data/weather_region_store.dart';
import 'package:toggle_me/features/room/domain/room_weather.dart';
import 'package:toggle_me/features/room/domain/room_data.dart';
import 'package:toggle_me/features/room/domain/room_visibility.dart';

class MemoryTokens extends TokenStorage {
  String? access = 'expired';
  String? refresh = 'refresh-old';
  void Function()? afterSave;
  @override
  Future<String?> getAccessToken() async => access;
  @override
  Future<String?> getRefreshToken() async => refresh;
  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    access = accessToken;
    refresh = refreshToken;
    afterSave?.call();
  }

  @override
  Future<void> clearTokens() async {
    access = null;
    refresh = null;
  }
}

class Adapter implements HttpClientAdapter {
  Adapter(this.handle);
  final FutureOr<(int, Object?)> Function(RequestOptions) handle;
  final requests = <RequestOptions>[];
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async {
    requests.add(options);
    final (status, body) = await handle(options);
    return ResponseBody.fromString(
      status == 204 ? '' : jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

MemberApi client(Adapter adapter, MemoryTokens tokens) => MemberApi(
  dio: Dio(BaseOptions(baseUrl: 'https://example.test'))
    ..httpClientAdapter = adapter,
  tokens: tokens,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('room weather', () {
    const WeatherRegion seoul = (
      province: '서울특별시',
      district: '중구',
      lat: 37.5665,
      lon: 126.978,
    );
    const WeatherRegion busan = (
      province: '부산광역시',
      district: '연제구',
      lat: 35.18,
      lon: 129.08,
    );
    test(
      'guest weather uses one guest account and rotates refresh token',
      () async {
        final tokens = MemoryTokens();
        await tokens.clearTokens();
        final adapter = Adapter((request) {
          switch (request.uri.path) {
            case '/api/v1/auth/guest':
              expect(request.method, 'POST');
              expect(request.data, isNull);
              expect(request.headers['Authorization'], isNull);
              return (
                200,
                {
                  'guest': true,
                  'accessToken': 'guest-access',
                  'refreshToken': 'guest-refresh',
                },
              );
            case '/api/v1/auth/token/refresh':
              expect(request.data, {'refreshToken': 'guest-refresh'});
              return (
                200,
                {'accessToken': 'guest-next', 'refreshToken': 'guest-rotated'},
              );
            case '/api/v1/weather':
              expect(request.uri.queryParameters, {
                'lat': '37.5665',
                'lon': '126.978',
              });
              return request.headers['Authorization'] == 'Bearer guest-next'
                  ? (200, {'condition': 'SNOW'})
                  : (401, {'code': 'UNAUTHORIZED'});
            default:
              throw StateError(request.uri.path);
          }
        });
        final session = GuestSession(
          dio: client(adapter, tokens).dio,
          tokens: tokens,
        );
        final weather = RoomWeatherService();
        expect(
          await weather.readGuest(
            session: session,
            region: null,
            isActive: () => true,
          ),
          isNull,
        );
        expect(adapter.requests, isEmpty);
        Future<RoomWeather?> read() => weather.readGuest(
          session: session,
          region: seoul,
          isActive: () => true,
        );
        expect(await Future.wait([read(), read()]), [
          RoomWeather.snow,
          RoomWeather.snow,
        ]);
        expect(tokens.access, 'guest-next');
        expect(tokens.refresh, 'guest-rotated');
        expect(adapter.requests.map((r) => r.uri.path), [
          '/api/v1/auth/guest',
          '/api/v1/weather',
          '/api/v1/auth/token/refresh',
          '/api/v1/weather',
        ]);
      },
    );

    test(
      'late weather response cannot replace the newer selected region',
      () async {
        final started = Completer<void>();
        final pending = Completer<(int, Object?)>();
        final api = client(
          Adapter((request) {
            if (request.uri.queryParameters['lat'] == seoul.lat.toString()) {
              started.complete();
              return pending.future;
            }
            return (200, {'condition': 'SNOW'});
          }),
          MemoryTokens(),
        );
        final weather = RoomWeatherService();
        Future<RoomWeather?> read(WeatherRegion region) => weather.read(
          api: api,
          memberId: 1,
          region: region,
          isActive: () => true,
        );
        final old = read(seoul);
        await started.future;
        expect(await read(busan), RoomWeather.snow);
        pending.complete((200, {'condition': 'RAIN'}));
        expect(await old, isNull);
        expect(await read(busan), RoomWeather.snow);
      },
    );

    test(
      'guest and member secure tokens survive each other clearing',
      () async {
        FlutterSecureStorage.setMockInitialValues({});
        final member = TokenStorage();
        final guest = TokenStorage.guest();
        await member.saveTokens(
          accessToken: 'member',
          refreshToken: 'member-refresh',
        );
        await guest.saveTokens(
          accessToken: 'guest',
          refreshToken: 'guest-refresh',
        );
        expect(await TokenStorage.guest().getAccessToken(), 'guest');
        await guest.clearTokens();
        expect(await member.getAccessToken(), 'member');
        await guest.saveTokens(
          accessToken: 'guest-2',
          refreshToken: 'guest-refresh-2',
        );
        await member.clearTokens();
        expect(await TokenStorage.guest().getRefreshToken(), 'guest-refresh-2');
      },
    );

    test(
      'transient guest refresh errors retain the account and back off',
      () async {
        final tokens = MemoryTokens();
        final adapter = Adapter((request) {
          if (request.uri.path.endsWith('/refresh')) {
            return (503, {'code': 'UNAVAILABLE'});
          }
          expect(request.uri.path, '/api/v1/weather');
          return (401, {'code': 'UNAUTHORIZED'});
        });
        final guest = GuestSession(
          dio: client(adapter, tokens).dio,
          tokens: tokens,
        );
        final service = RoomWeatherService();
        Future<RoomWeather?> read() => service.readGuest(
          session: guest,
          region: seoul,
          isActive: () => true,
        );
        expect(await read(), isNull);
        expect(await read(), isNull);
        expect(tokens.refresh, 'refresh-old');
        expect(adapter.requests.map((r) => r.uri.path), [
          '/api/v1/weather',
          '/api/v1/auth/token/refresh',
        ]);
      },
    );

    test('invalid refresh recreates guest and 429 backs off', () async {
      final tokens = MemoryTokens();
      var time = DateTime.utc(2026, 12, 17);
      var blocked = true;
      final adapter = Adapter(
        (request) => switch (request.uri.path) {
          '/api/v1/auth/guest' =>
            blocked
                ? (429, {'code': 'GUEST_SIGNUP_TOO_MANY_REQUESTS'})
                : (
                    200,
                    {
                      'guest': true,
                      'accessToken': 'new-guest',
                      'refreshToken': 'new-refresh',
                    },
                  ),
          '/api/v1/weather'
              when request.headers['Authorization'] == 'Bearer new-guest' =>
            (200, {'condition': 'RAIN'}),
          _ => (401, {'code': 'UNAUTHORIZED'}),
        },
      );
      final session = GuestSession(
        dio: client(adapter, tokens).dio,
        tokens: tokens,
        now: () => time,
      );
      final service = RoomWeatherService(now: () => time);
      Future<RoomWeather?> read() => service.readGuest(
        session: session,
        region: seoul,
        isActive: () => true,
      );
      expect(await read(), isNull);
      expect(tokens.refresh, isNull);
      expect(adapter.requests.map((r) => r.uri.path), [
        '/api/v1/weather',
        '/api/v1/auth/token/refresh',
        '/api/v1/auth/guest',
      ]);
      expect(await read(), isNull);
      expect(adapter.requests, hasLength(3));
      time = time.add(const Duration(minutes: 1));
      blocked = false;
      expect(await read(), RoomWeather.rain);
      expect(tokens.refresh, 'new-refresh');
    });

    for (final (sky, expected) in [
      ('CLEAR', RoomWeather.clear),
      ('PARTLY_CLOUDY', RoomWeather.partlyCloudy),
      ('CLOUDY', RoomWeather.cloudy),
    ]) {
      test('CLEAR condition uses sky $sky', () async {
        final adapter = Adapter(
          (_) => (200, {'condition': 'CLEAR', 'sky': sky}),
        );
        final service = RoomWeatherService();
        final result = await service.read(
          api: client(adapter, MemoryTokens()),
          memberId: 1,
          region: seoul,
          isActive: () => true,
        );
        expect(result, expected);
        expect(result?.precipitation, isNull);
      });
    }

    test(
      'uses the authenticated GET and reuses the reading for 30 minutes',
      () async {
        var time = DateTime.utc(2026, 12, 16);
        var condition = 'RAIN';
        final adapter = Adapter(
          (options) => (200, {'condition': condition, 'sky': 'CLOUDY'}),
        );
        final api = client(adapter, MemoryTokens());
        final weather = RoomWeatherService(now: () => time);
        Future<RoomWeather?> read() => weather.read(
          api: api,
          memberId: 1,
          region: seoul,
          isActive: () => true,
        );

        expect(await read(), RoomWeather.rain);
        condition = 'SNOW';
        time = time.add(const Duration(minutes: 29));
        expect(await read(), RoomWeather.rain);
        expect(adapter.requests, hasLength(1));
        final request = adapter.requests.single;
        expect(request.method, 'GET');
        expect(request.uri.path, '/api/v1/weather');
        expect(request.uri.queryParameters, {
          'lat': '37.5665',
          'lon': '126.978',
        });
        expect(request.headers['Authorization'], 'Bearer expired');
        time = time.add(const Duration(minutes: 1));
        expect(await read(), RoomWeather.snow);
        expect(adapter.requests, hasLength(2));
      },
    );

    test(
      'missing or invalid region and inactive room skip weather lookup',
      () async {
        final adapter = Adapter((_) => (200, {'condition': 'RAIN'}));
        final api = client(adapter, MemoryTokens());
        final service = RoomWeatherService();
        expect(
          await service.read(
            api: api,
            memberId: 1,
            region: null,
            isActive: () => true,
          ),
          isNull,
        );
        expect(
          await service.read(
            api: api,
            memberId: 1,
            region: seoul,
            isActive: () => false,
          ),
          isNull,
        );
        for (final (lat, lon) in [
          (32.99, 127.0),
          (39.01, 127.0),
          (36.0, 123.99),
          (36.0, 132.01),
        ]) {
          expect(
            await service.read(
              api: api,
              memberId: 1,
              region: (
                province: seoul.province,
                district: seoul.district,
                lat: lat,
                lon: lon,
              ),
              isActive: () => true,
            ),
            isNull,
          );
        }
        expect(adapter.requests, isEmpty);
      },
    );

    test(
      'a different selected region bypasses the previous 30-minute cache',
      () async {
        final adapter = Adapter(
          (request) => (
            200,
            {
              'condition': request.uri.queryParameters['lat'] == '37.5665'
                  ? 'RAIN'
                  : 'SNOW',
            },
          ),
        );
        final api = client(adapter, MemoryTokens());
        final service = RoomWeatherService();
        Future<RoomWeather?> read(WeatherRegion? region) => service.read(
          api: api,
          memberId: 1,
          region: region,
          isActive: () => true,
        );
        expect(await read(seoul), RoomWeather.rain);
        expect(await read(busan), RoomWeather.snow);
        expect(await read(busan), RoomWeather.snow);
        expect(adapter.requests.map((r) => r.uri.queryParameters['lat']), [
          '37.5665',
          '35.18',
        ]);
        expect(await read(null), isNull);
      },
    );

    test(
      'region settings are local and isolated by member and guest',
      () async {
        SharedPreferences.setMockInitialValues({});
        const store = WeatherRegionStore();
        await store.save(seoul, memberId: 1);
        await store.save(busan, memberId: null);
        expect(await store.read(memberId: 1), seoul);
        expect(await store.read(memberId: 2), isNull);
        expect(await store.read(memberId: null), busan);
        await store.save(null, memberId: 1);
        expect(await store.read(memberId: 1), isNull);
        expect(await store.read(memberId: null), busan);
      },
    );

    for (final (status, body) in [
      (200, {'condition': 'CLEAR', 'sky': null}),
      (200, {'condition': 'CLEAR', 'sky': 'UNKNOWN'}),
      (200, {'condition': null, 'sky': 'CLEAR'}),
      (200, {'condition': null, 'sky': null}),
      (200, {'condition': 'UNKNOWN'}),
      (400, {'code': 'INVALID_INPUT_VALUE'}),
    ]) {
      test('no effect for $status $body', () async {
        final adapter = Adapter((_) => (status, body));
        final api = client(adapter, MemoryTokens());
        final weather = RoomWeatherService();
        Future<RoomWeather?> read() => weather.read(
          api: api,
          memberId: 1,
          region: seoul,
          isActive: () => true,
        );
        expect(await Future.wait([read(), read()]), [null, null]);
        expect(await read(), isNull);
        expect(adapter.requests, hasLength(1));
      });
    }
  });

  test(
    'server saves pose and failed PUT preserves previous placement',
    () async {
      SharedPreferences.setMockInitialValues({});
      final row = {
        'furnitureTypeId': 33,
        'variantId': 201,
        'objectNodeName': 'desk',
        'furnitureTypeCode': 'bookshelf',
        'hidden': false,
        'position': {'x': -1, 'y': .4, 'z': .5},
        'scale': {'x': 1, 'y': 1, 'z': 1},
        'rotationQuaternion': {'x': 0, 'y': 0, 'z': 0, 'w': 1},
      };
      var reject = false;
      var showTv = false;
      final tv = {
        ...row,
        'furnitureTypeId': 52,
        'objectNodeName': 'tv',
        'furnitureTypeCode': 'tv',
        'variantId': 252,
        'hidden': true,
      };
      final adapter = Adapter((request) {
        switch (request.path) {
          case '/api/v1/rooms':
            return (
              200,
              [
                {'id': 83, 'visibility': 'SOCIAL_ON'},
              ],
            );
          case '/api/v1/rooms/83/floors':
            return (
              200,
              [
                {'floorNumber': 1, 'id': 51},
              ],
            );
          case '/api/v1/rooms/83/tags':
            return (200, []);
          case '/api/v1/rooms/83/floors/51/furniture':
            if (request.method == 'GET') return (200, [row, if (showTv) tv]);
            expect(request.method, 'PUT');
            final rows = (request.data as Map)['furniture'] as List;
            final item = rows.first as Map;
            if (showTv) {
              expect(rows.last, {
                'furnitureTypeId': 52,
                'variantId': 252,
                'hidden': true,
              });
            } else {
              expect(rows, hasLength(1));
            }
            expect(item['furnitureTypeId'], 33);
            expect(item['variantId'], 201);
            expect(item.containsKey('scale'), isFalse);
            expect(item['position']['y'], .4);
            if ((row['rotationQuaternion'] as Map)['y'] == 0) {
              expect(item['rotationQuaternion']['y'], .70710678);
            } else {
              expect(item.containsKey('rotationQuaternion'), isFalse);
            }
            if (reject) return (400, {'code': 'INVALID_FURNITURE_PLACEMENT'});
            row['hidden'] = item['hidden'] as bool;
            row['position'] = item['position'] as Map;
            if (item.containsKey('rotationQuaternion')) {
              row['rotationQuaternion'] = item['rotationQuaternion'] as Map;
            }
            return (200, [row]);
          default:
            throw StateError(request.path);
        }
      });
      final repo = RoomRepository(client(adapter, MemoryTokens()));
      final session = await repo.api.captureSession();
      Future<RoomData> load() async => (await repo.load(memberId: 7))!;
      final initial = await load();
      expect(initial.floorId, 51);
      RoomPose pose(double x) => RoomPose.parse({
        ...row,
        'position': {'x': x, 'y': .5, 'z': .5},
        'rotationQuaternion': {'x': 0, 'y': .70710678, 'z': 0, 'w': .70710678},
      })!;
      await repo.saveEdits(7, initial, [
        initial.furniture.first.copyWith(pose: pose(.25)),
        initial.furniture.last.copyWith(pose: pose(1.25), hidden: true),
      ], session: session);
      expect(adapter.requests.where((r) => r.method == 'PUT'), hasLength(1));
      final saved = await load();
      expect(saved.furniture.first.scene['position']['x'], .25);
      expect(saved.furniture.first.localPose, isNull);
      reject = true;
      final draft = [
        saved.furniture.first.copyWith(pose: pose(.8), hidden: true),
        saved.furniture.last.copyWith(hidden: false),
      ];
      await expectLater(
        repo.saveEdits(7, saved, draft, session: session),
        throwsA(isA<MemberApiException>()),
      );
      expect((await load()).furniture.first.scene['position']['x'], .25);
      expect(saved.furniture.last.isLocalBox, isTrue);
      expect(saved.furniture.last.hidden, isTrue);
      expect(saved.furniture.last.scene['position']['x'], 1.25);
      reject = false;
      showTv = true;
      final prefs = await SharedPreferences.getInstance();
      const key = 'room.layout.v1.7.83.51';
      await prefs.setBool(key, false);
      final partialFailure = throwsA(
        isA<LocalBoxSaveException>().having(
          (e) => e.serverSaved,
          'serverSaved',
          true,
        ),
      );
      await expectLater(
        repo.saveEdits(7, saved, draft, session: session),
        partialFailure,
      );
      expect((row['position'] as Map)['x'], .8);
      final count = adapter.requests.where((r) => r.method == 'PUT').length;
      // This also covers a retry after the first PUT's response was lost.
      await expectLater(
        repo.saveEdits(7, saved, draft, session: session),
        partialFailure,
      );
      expect(
        adapter.requests.where((r) => r.method == 'PUT'),
        hasLength(count),
      );
      await prefs.remove(key);
      final beforeBoxRetry = adapter.requests.length;
      await repo.saveEdits(7, saved, [draft.last], session: session);
      expect(adapter.requests, hasLength(beforeBoxRetry));
      final updated = await load();
      expect(updated.furniture.last.hidden, isFalse);
      final restored = updated.furniture.first;
      expect(restored.scene['position']['x'], .8);
      expect(restored.hidden, isTrue);
      expect(restored.scene['rotationQuaternion']['y'], .70710678);
      expect(restored.code, 'desk');
      final unchanged = restored.copyWith(pose: RoomPose.parse(restored.scene));
      await repo.saveEdits(7, updated, [
        unchanged,
        ...updated.furniture.skip(1),
      ], session: session);
      await expectLater(
        repo.saveEdits(7, saved, [
          saved.furniture.first.copyWith(pose: pose(1)),
          ...saved.furniture.skip(1),
        ], session: session),
        throwsA(
          isA<MemberApiException>().having(
            (e) => e.code,
            'code',
            'ROOM_EDIT_OUTDATED',
          ),
        ),
      );
      expect(
        adapter.requests.where((r) => r.method == 'PUT'),
        hasLength(count),
      );
    },
  );

  test(
    'room edit can hide every furniture item and keeps server variant IDs',
    () async {
      final adapter = Adapter((request) {
        if (request.path == '/api/v1/rooms/83/floors') {
          expect(request.method, 'GET');
          return (
            200,
            [
              {'id': 12, 'floorNumber': 2},
              {'id': 51, 'floorNumber': 1},
            ],
          );
        }
        expect(request.method, 'PUT');
        expect(request.path, '/api/v1/rooms/83/floors/51/furniture');
        expect(request.headers['Authorization'], 'Bearer expired');
        expect(request.data, {
          'furniture': [
            {'furnitureTypeId': 71, 'variantId': 107, 'hidden': true},
            {'furnitureTypeId': 82, 'variantId': 203, 'hidden': true},
          ],
        });
        return (200, []);
      });
      final repo = RoomRepository(client(adapter, MemoryTokens()));
      final session = await repo.api.captureSession();
      final furniture = [
        RoomFurniture.fromJson({
          'furnitureTypeId': 71,
          'furnitureTypeCode': 'mirror',
          'variantId': 107,
          'hidden': true,
        }),
        RoomFurniture.fromJson({
          'furnitureTypeId': 82,
          'furnitureTypeCode': 'fridge',
          'variantId': 203,
          'hidden': true,
        }),
      ];
      await repo.updateFurniture(83, furniture, session: session);
      expect(adapter.requests, hasLength(2));
    },
  );

  for (final autoStart in [false, true]) {
    for (final failCreation in [false, true]) {
      testWidgets(
        'setup auto=$autoStart ${failCreation ? 'retains screen on failed creation' : 'opens room without saving visibility'}',
        (tester) async {
          final save = Completer<(int, Object?)>();
          var creates = 0;
          final adapter = Adapter((o) async {
            switch (o.path) {
              case '/api/v1/members/me':
                return (200, {'profileCompleted': true});
              case '/api/v1/members/onboarding':
                creates++;
                expect(o.data, isNull);
                return save.future;
            }
            return (404, {'code': 'RESOURCE_NOT_FOUND'});
          });
          final router = GoRouter(
            initialLocation: '/setup',
            routes: [
              GoRoute(
                path: '/setup',
                builder: (_, _) => MemberSetupScreen(
                  repository: RoomRepository(client(adapter, MemoryTokens())),
                  autoStart: autoStart,
                ),
              ),
              GoRoute(
                path: '/room',
                builder: (_, _) => const Scaffold(body: Text('saved-room')),
              ),
            ],
          );
          addTearDown(router.dispose);
          await tester.pumpWidget(MaterialApp.router(routerConfig: router));
          if (autoStart) {
            for (var i = 0; i < 30 && creates == 0; i++) {
              await tester.pump(const Duration(milliseconds: 100));
            }
          } else {
            await tester.pumpAndSettle();
          }
          if (!autoStart) {
            await tester.tap(find.text('완료'));
            await tester.pumpAndSettle();
          }
          if (!autoStart) {
            expect(find.text('저장 중…'), findsOneWidget);
            await tester.tap(find.byType(FilledButton));
          } else {
            expect(find.text('완료'), findsNothing);
            expect(find.text('거울과 냉장고로 방을 시작해요.'), findsNothing);
          }
          await tester.pump();
          expect(creates, 1);
          save.complete(
            failCreation
                ? (500, {'code': 'INTERNAL_SERVER_ERROR', 'message': '방 생성 실패'})
                : (200, {'roomId': 83}),
          );
          await tester.pumpAndSettle();
          expect(
            adapter.requests.map((request) => request.method),
            isNot(contains('PATCH')),
          );
          expect(
            find.text('saved-room'),
            failCreation ? findsNothing : findsOneWidget,
          );
          if (failCreation) {
            expect(find.text('방 생성 실패'), findsOneWidget);
            expect(find.text(autoStart ? '다시 시도' : '완료'), findsOneWidget);
          }
        },
      );
    }
  }
  for (final scenario in [
    'success',
    'duplicate',
    'network',
    'room-failure',
    'exhausted',
    'account-switch',
    'switch-before-profile',
    'refresh-on-me',
    'refresh-on-profile',
    'refresh-on-room',
  ]) {
    testWidgets('automatic first profile: $scenario', (tester) async {
      final tokens = MemoryTokens();
      var profileSaved = false, failed = false;
      var checks = 0, patches = 0, creates = 0;
      var rotations = 0;
      final handles = <String>{};
      final adapter = Adapter((o) {
        if (o.uri.path.endsWith('/refresh')) {
          rotations++;
          return (
            200,
            {'accessToken': 'fresh-a', 'refreshToken': 'fresh-refresh-a'},
          );
        }
        final refreshPath = switch (scenario) {
          'refresh-on-me' => '/api/v1/members/me',
          'refresh-on-profile' => '/api/v1/members/me/profile',
          'refresh-on-room' => '/api/v1/members/onboarding',
          _ => '',
        };
        if (o.uri.path == refreshPath && rotations == 0) {
          return (401, {'code': 'UNAUTHORIZED'});
        }
        switch (o.uri.path) {
          case '/api/v1/members/me':
            if (scenario == 'switch-before-profile') {
              tokens.access = 'other-account';
              tokens.refresh = 'other-refresh';
            }
            return (
              200,
              {'profileCompleted': profileSaved, 'nickname': '기존 닉네임'},
            );
          case '/api/v1/members/handle-availability':
            checks++;
            final handle = o.uri.queryParameters['handle']!;
            expect(handle, matches(RegExp(r'^tm_[a-z0-9]{12}$')));
            expect(handles.add(handle), isTrue);
            if (scenario == 'account-switch') {
              tokens.access = 'other-account';
              tokens.refresh = 'other-refresh';
            }
            return (
              200,
              {
                'available':
                    !(scenario == 'exhausted' ||
                        (scenario == 'duplicate' && checks == 1)),
                'reason': 'DUPLICATED',
              },
            );
          case '/api/v1/members/me/profile':
            patches++;
            expect(o.data['nickname'], '기존 닉네임');
            expect(handles, contains(o.data['handle']));
            if (scenario == 'duplicate' && patches == 1) {
              return (409, {'code': 'HANDLE_ALREADY_EXISTS'});
            }
            if (scenario == 'network' && !failed) {
              failed = true;
              return (500, {'code': 'INTERNAL_SERVER_ERROR'});
            }
            profileSaved = true;
            return (200, {'profileCompleted': true});
          case '/api/v1/members/onboarding':
            creates++;
            expect(profileSaved, isTrue);
            if (scenario == 'room-failure' && !failed) {
              failed = true;
              return (500, {'code': 'INTERNAL_SERVER_ERROR'});
            }
            return (200, {'roomId': 83});
          default:
            return (404, {'code': 'RESOURCE_NOT_FOUND'});
        }
      });
      final router = GoRouter(
        initialLocation: '/setup',
        routes: [
          GoRoute(
            path: '/setup',
            builder: (_, _) => MemberSetupScreen(
              repository: RoomRepository(client(adapter, tokens)),
              autoStart: true,
            ),
          ),
          GoRoute(
            path: '/room',
            builder: (_, _) => const Scaffold(body: Text('saved-room')),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      for (
        var i = 0;
        i < 30 &&
            find.text('saved-room').evaluate().isEmpty &&
            find.text('다시 시도').evaluate().isEmpty;
        i++
      ) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byType(TextField), findsNothing);
      expect(find.text('내 방 시작하기'), findsNothing);
      if (scenario == 'network' || scenario == 'room-failure') {
        expect(find.text('다시 시도'), findsOneWidget);
        await tester.tap(find.text('다시 시도'));
        for (
          var i = 0;
          i < 30 && find.text('saved-room').evaluate().isEmpty;
          i++
        ) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }
      if (scenario == 'exhausted' ||
          scenario == 'account-switch' ||
          scenario == 'switch-before-profile') {
        expect(find.text('다시 시도'), findsOneWidget);
        expect(patches, 0);
        expect(creates, 0);
        expect(
          checks,
          scenario == 'exhausted'
              ? 5
              : scenario == 'switch-before-profile'
              ? 0
              : 1,
        );
      } else {
        expect(find.text('saved-room'), findsOneWidget);
        expect(
          checks,
          scenario == 'duplicate'
              ? 3
              : scenario == 'network'
              ? 2
              : 1,
        );
        expect(
          patches,
          scenario == 'duplicate' || scenario == 'network' ? 2 : 1,
        );
      }
    });
  }

  test(
    'concurrent 401 responses rotate once and replay with the new token',
    () async {
      var rotations = 0;
      final tokens = MemoryTokens();
      final adapter = Adapter((o) async {
        if (o.path.endsWith('/refresh')) {
          rotations++;
          await Future<void>.delayed(const Duration(milliseconds: 20));
          return (200, {'accessToken': 'fresh', 'refreshToken': 'refresh-new'});
        }
        if (o.headers['Authorization'] == 'Bearer expired') {
          return (401, {'code': 'UNAUTHORIZED'});
        }
        return (200, []);
      });
      final api = client(adapter, tokens);
      await Future.wait([api.request('GET', '/a'), api.request('GET', '/b')]);
      expect(rotations, 1);
      expect(tokens.refresh, 'refresh-new');
      expect(
        adapter.requests
            .where((o) => o.headers['Authorization'] == 'Bearer fresh')
            .length,
        2,
      );
    },
  );

  test('invalid refresh clears the session and does not loop', () async {
    final tokens = MemoryTokens();
    final adapter = Adapter(
      (o) => (
        401,
        {
          'code': o.path.endsWith('/refresh')
              ? 'INVALID_REFRESH_TOKEN'
              : 'UNAUTHORIZED',
          'message': '다시 로그인',
        },
      ),
    );
    await expectLater(
      client(adapter, tokens).request('GET', '/a'),
      throwsA(isA<MemberApiException>()),
    );
    expect(tokens.access, isNull);
    expect(adapter.requests.length, 2);
  });

  test(
    'temporary refresh failure retains stored credentials for retry',
    () async {
      final tokens = MemoryTokens();
      final adapter = Adapter(
        (o) => o.path.endsWith('/refresh')
            ? (503, {'code': 'INTERNAL_SERVER_ERROR'})
            : (401, {'code': 'UNAUTHORIZED'}),
      );
      await expectLater(
        client(adapter, tokens).request('GET', '/a'),
        throwsA(isA<MemberApiException>()),
      );
      expect(tokens.refresh, 'refresh-old');
    },
  );

  test(
    'logout after refresh sends the rotated refresh token then clears storage',
    () async {
      final tokens = MemoryTokens();
      final adapter = Adapter((o) {
        if (o.path.endsWith('/refresh')) {
          return (200, {'accessToken': 'fresh', 'refreshToken': 'refresh-new'});
        }
        if (o.headers['Authorization'] == 'Bearer expired') {
          return (401, {'code': 'UNAUTHORIZED'});
        }
        expect(o.data['refreshToken'], 'refresh-new');
        return (204, null);
      });
      await client(adapter, tokens).logout();
      expect(tokens.refresh, isNull);
    },
  );

  test('an in-flight refresh never restores a replaced session', () async {
    final tokens = MemoryTokens();
    final started = Completer<void>();
    final release = Completer<void>();
    final adapter = Adapter((o) async {
      if (o.path.endsWith('/refresh')) {
        started.complete();
        await release.future;
        return (200, {'accessToken': 'stale', 'refreshToken': 'stale-refresh'});
      }
      return (401, {'code': 'UNAUTHORIZED'});
    });
    final request = client(adapter, tokens).request('GET', '/a');
    final expectation = expectLater(
      request,
      throwsA(isA<MemberApiException>()),
    );
    await started.future;
    tokens.access = 'other-account';
    tokens.refresh = 'other-refresh';
    release.complete();
    await expectation;
    expect(tokens.access, 'other-account');
  });

  for (final logout in [false, true]) {
    test(
      'session ${logout ? 'logout' : 'switch'} after refresh save cancels replay',
      () async {
        final tokens = MemoryTokens();
        tokens.afterSave = () {
          tokens.access = logout ? null : 'account-b';
          tokens.refresh = logout ? null : 'refresh-b';
        };
        final adapter = Adapter((options) {
          if (options.path.endsWith('/refresh')) {
            return (
              200,
              {'accessToken': 'fresh-a', 'refreshToken': 'refresh-a'},
            );
          }
          return options.headers['Authorization'] == 'Bearer expired'
              ? (401, {'code': 'UNAUTHORIZED'})
              : (200, []);
        });
        await expectLater(
          client(adapter, tokens).request('GET', '/a'),
          throwsA(isA<MemberApiException>()),
        );
        expect(tokens.access, logout ? isNull : 'account-b');
        expect(tokens.refresh, logout ? isNull : 'refresh-b');
        expect(adapter.requests.length, 2);
        expect(
          adapter.requests.where(
            (o) => o.headers['Authorization'] == 'Bearer account-b',
          ),
          isEmpty,
        );
      },
    );
  }

  for (final refreshStatus in [200, 401]) {
    test(
      'changed access during refresh $refreshStatus is neither overwritten nor cleared',
      () async {
        final tokens = MemoryTokens();
        final adapter = Adapter((options) {
          if (options.path.endsWith('/refresh')) {
            // Login writes access before refresh; observe that intermediate state.
            tokens.access = 'account-b';
            return refreshStatus == 200
                ? (200, {'accessToken': 'fresh-a', 'refreshToken': 'refresh-a'})
                : (401, {'code': 'INVALID_REFRESH_TOKEN'});
          }
          return (401, {'code': 'UNAUTHORIZED'});
        });
        await expectLater(
          client(adapter, tokens).request('GET', '/a'),
          throwsA(isA<MemberApiException>()),
        );
        expect(tokens.access, 'account-b');
        expect(tokens.refresh, 'refresh-old');
        expect(adapter.requests.length, 2);
      },
    );
  }

  test('room uses returned room and floor IDs, preserves hidden furniture and empty tags', () async {
    final tokens = MemoryTokens();
    final adapter = Adapter(
      (o) => switch (o.path) {
        '/api/v1/rooms' => (
          200,
          [
            {'id': 83, 'visibility': 'SOCIAL_OFF'},
          ],
        ),
        '/api/v1/rooms/83/floors' => (
          200,
          [
            {'id': 91, 'floorNumber': 1},
          ],
        ),
        '/api/v1/rooms/83/floors/91/furniture' => (
          200,
          [
            {
              'furnitureTypeId': 12,
              'furnitureTypeCode': 'fridge',
              'hidden': true,
              'objectNodeName': 'body',
              'position': {'x': 1, 'y': 2, 'z': 3},
              'scale': {'x': 1, 'y': 1, 'z': 1},
            },
          ],
        ),
        '/api/v1/rooms/83/tags' => (200, []),
        _ => (404, {'code': 'RESOURCE_NOT_FOUND'}),
      },
    );
    final room = (await RoomRepository(client(adapter, tokens)).load())!;
    expect(room.id, 83);
    expect(room.visibility, RoomVisibility.socialOff);
    expect(room.furniture.single.hidden, isTrue);
    expect(room.tags, isEmpty);
    expect(room.furniture.single.scene['position'], {'x': 1, 'y': 2, 'z': 3});
  });

  test(
    'missing room remains empty rather than displaying a demo room',
    () async {
      final adapter = Adapter((o) => (200, []));
      expect(
        await RoomRepository(client(adapter, MemoryTokens())).load(),
        isNull,
      );
      expect(adapter.requests.length, 1);
    },
  );

  test('onboarding uses the server default without a body', () async {
    final adapter = Adapter((o) {
      expect(o.method, 'POST');
      expect(o.path, '/api/v1/members/onboarding');
      expect(o.data, isNull);
      return (200, {'roomId': 83});
    });
    final repo = RoomRepository(client(adapter, MemoryTokens()));
    expect(await repo.create(), 83);
  });

  test('furniture feed requests its actual type ID, while full feed stays separate', () async {
    final adapter = Adapter((o) => (200, []));
    final api = ApiClient();
    api.dio.options.baseUrl = 'https://example.test';
    api.dio.httpClientAdapter = adapter;
    final repo = FeedRepository(api);
    await repo.getAllItems(furnitureTypeId: 42, sort: 'OLDEST', cursor: 11);
    expect(adapter.requests.last.path, '/api/v1/items/feed');
    expect(adapter.requests.last.uri.queryParameters, {
      'sort': 'OLDEST',
      'floorNumber': '1',
      'furnitureTypeId': '42',
      'cursor': '11',
    });
    await repo.getAllItems();
    expect(adapter.requests.last.path, '/api/v1/items/all');
  });
}
