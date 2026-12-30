import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:manim_pocket/features/playground/data/manim_api_client.dart';
import 'package:manim_pocket/features/playground/domain/playground_models.dart';
import 'package:manim_pocket/features/playground/presentation/providers/playground_notifier.dart';
import 'package:manim_pocket/main.dart';
// Note: On Flutter <3.47, replace package:material_ui/material_ui.dart with package:flutter/material.dart.
import 'package:material_ui/material_ui.dart';

void main() {
  test(
    'PlaygroundNotifier completes instantly on API SHA-256 cache_hit',
    () async {
      final mockClient = MockClient((request) async {
        expect(request.url.path, '/api/v1/renders');
        return http.Response(
          jsonEncode({
            'job_id': 'rnd_cached_1',
            'cache_key': 'sha256:abcdef1234',
            'cache_hit': true,
            'status': 'completed',
            'ws_url': '/ws/renders/rnd_cached_1',
            'video_url': 'https://cdn.manimpocket.dev/renders/rnd_cached_1.mp4',
            'srt_url': 'https://cdn.manimpocket.dev/renders/rnd_cached_1.srt',
          }),
          202,
          headers: {'content-type': 'application/json'},
        );
      });

      final container = ProviderContainer(
        overrides: [
          manimApiClientProvider.overrideWithValue(
            ManimApiClient(httpClient: mockClient, baseUrl: 'http://test.local'),
          ),
        ],
      );
      addTearDown(container.dispose);

      await container.read(playgroundProvider.notifier).startCloudRender();
      final state = container.read(playgroundProvider);

      expect(state.renderStage, RenderStage.completed);
      expect(state.renderProgress, 1.0);
      expect(state.isCacheHit, isTrue);
      expect(state.logs.last, contains('CACHE HIT'));
    },
  );

  testWidgets(
    'AST error banner appears on 400 AST_VALIDATION_FAILED and 1-Tap AI Fix repairs code',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final fixedCode = kStarterManimCode;
      final mockClient = MockClient((request) async {
        if (request.url.path == '/api/v1/renders') {
          return http.Response(
            jsonEncode({
              'detail': {
                'code': 'AST_VALIDATION_FAILED',
                'errors': ["Line 1: запрещённый импорт 'os'."],
              },
            }),
            400,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (request.url.path == '/api/v1/copilot/fix-error') {
          return http.Response(
            jsonEncode({
              'fixed_code': fixedCode,
              'summary': "Удалён запрещённый импорт 'os'",
              'is_valid': true,
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('', 404);
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            manimApiClientProvider.overrideWithValue(
              ManimApiClient(
                httpClient: mockClient,
                baseUrl: 'http://test.local',
              ),
            ),
          ],
          child: const ManimPocketApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Рендер со звуком (9:16)'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('ast_error_banner')), findsOneWidget);
      expect(find.textContaining("запрещённый импорт 'os'"), findsOneWidget);

      await tester.tap(find.text('1-Tap AI Fix'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('ast_error_banner')), findsNothing);
    },
  );

  testWidgets(
    'Switching language to Kyrgyz updates Bottom Navigation labels live with no overflow',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const ProviderScope(child: ManimPocketApp()),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Профиль'));
      await tester.pumpAndSettle();

      await Scrollable.ensureVisible(
        tester.element(find.text('Кыргызча')),
        alignment: 0.5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Кыргызча'));
      await tester.pumpAndSettle();

      expect(find.text('Сабактар'), findsOneWidget);
      expect(find.text('Кумкоргон'), findsOneWidget);
      expect(find.text('Үлгүлөр'), findsOneWidget);
      expect(find.text('Профиль'), findsOneWidget);
      expect(find.text('Профиль жана оффлайн'), findsOneWidget);
    },
  );
}
