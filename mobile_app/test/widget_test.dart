import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:manim_pocket/features/playground/presentation/widgets/manim_code_editor.dart';
import 'package:manim_pocket/main.dart';
// Note: On Flutter <3.47, replace package:material_ui/material_ui.dart with package:flutter/material.dart.
import 'package:material_ui/material_ui.dart';

Finder _verticalScrollable() {
  return find.byWidgetPredicate(
    (widget) =>
        widget is Scrollable && widget.axisDirection == AxisDirection.down,
  );
}

void main() {
  testWidgets(
    'PocketPlaygroundScreen boots with 3 tabs and collapsible player',
    (tester) async {
      await tester.pumpWidget(
        const ProviderScope(child: ManimPocketApp()),
      );
      await tester.pumpAndSettle();

      expect(find.text('PythagorasPocket.py'), findsOneWidget);
      expect(find.text('Код'), findsOneWidget);
      expect(find.text('Озвучка'), findsOneWidget);
      expect(find.text('Параметры'), findsOneWidget);
      expect(find.byType(ManimAccessoryBar), findsOneWidget);
    },
  );

  testWidgets(
    'Accessory bar snippet chip inserts Manim code into editor',
    (tester) async {
      await tester.pumpWidget(
        const ProviderScope(child: ManimPocketApp()),
      );
      await tester.pumpAndSettle();

      final textField = tester.widget<TextField>(
        find.byKey(const Key('manim_code_textfield')),
      );
      final beforeLength = textField.controller!.text.length;

      await tester.tap(find.text('MathTex(r"")'));
      await tester.pumpAndSettle();

      expect(textField.controller!.text.length, greaterThan(beforeLength));
      expect(textField.controller!.text, contains('MathTex(r"")'));
    },
  );

  testWidgets(
    'Voiceover tab displays parsed replicas, RU/EN/KY TTS voices, and switches to Mic mode',
    (tester) async {
      await tester.pumpWidget(
        const ProviderScope(child: ManimPocketApp()),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Озвучка'));
      await tester.pumpAndSettle();

      expect(find.text('Реплики сцены (manim-voiceover)'), findsOneWidget);

      final listScrollable = _verticalScrollable().first;
      await tester.scrollUntilVisible(
        find.textContaining('RU • Дмитрий'),
        180,
        scrollable: listScrollable,
      );
      expect(find.textContaining('RU • Дмитрий'), findsOneWidget);
      expect(find.textContaining('EN • Brian'), findsOneWidget);
      expect(find.textContaining('KY • Нурлан'), findsOneWidget);

      await tester.drag(listScrollable, const Offset(0, 600));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Микрофон'));
      await tester.pumpAndSettle();

      expect(find.text('Запись'), findsWidgets);
    },
  );

  testWidgets(
    'Params tab shows auto-parsed Visual Tweaker and switches aspect preset',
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

      await tester.tap(find.text('Параметры'));
      await tester.pumpAndSettle();

      expect(find.text('Visual Tweaker (парсится из кода)'), findsOneWidget);
      expect(find.text('radius'), findsOneWidget);
      expect(find.text('font_size'), findsOneWidget);

      final listScrollable = _verticalScrollable().first;
      await tester.scrollUntilVisible(
        find.text('16:9'),
        120,
        scrollable: listScrollable,
      );
      await Scrollable.ensureVisible(
        tester.element(find.text('16:9')),
        alignment: 0.5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('16:9'));
      await tester.pumpAndSettle();

      expect(find.text('Рендер со звуком (16:9)'), findsOneWidget);
    },
  );

  testWidgets(
    'Learn tab renders 3 micro-lessons and hands off Live Challenge to Playground',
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

      // Navigate to Learn tab
      await tester.tap(find.text('Уроки'));
      await tester.pumpAndSettle();

      expect(find.text('Микро-уроки Manim'), findsOneWidget);
      expect(find.text('Первая сцена и фигуры'), findsWidgets);

      // Complete Lesson 1 fill-in-the-blank
      await Scrollable.ensureVisible(
        tester.element(find.text('Create')),
        alignment: 0.5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();
      await Scrollable.ensureVisible(
        tester.element(find.text('Проверить ответ')),
        alignment: 0.5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Проверить ответ'));
      await tester.pumpAndSettle();

      expect(find.textContaining('+25 XP'), findsOneWidget);

      // Scroll back to top and horizontally reveal Lesson 3 pill
      final listScrollable = _verticalScrollable().first;
      await tester.drag(listScrollable, const Offset(0, 600));
      await tester.pumpAndSettle();
      final horizontalScrollable = find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.right,
      );
      await tester.scrollUntilVisible(
        find.text('Урок 3'),
        180,
        scrollable: horizontalScrollable.first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Урок 3'));
      await tester.pumpAndSettle();

      await Scrollable.ensureVisible(
        tester.element(find.text('Открыть в Песочнице')),
        alignment: 0.5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Открыть в Песочнице'));
      await tester.pumpAndSettle();

      expect(find.text('Lesson3_VoiceMath.py'), findsOneWidget);
    },
  );
}
