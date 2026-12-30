import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
// Note: On Flutter <3.47, replace package:material_ui/material_ui.dart with package:flutter/material.dart.
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/manim_theme.dart';
import '../../../playground/presentation/providers/playground_notifier.dart';

class SceneTemplate {
  const SceneTemplate({
    required this.id,
    required this.category,
    required this.title,
    required this.description,
    required this.durationLabel,
    required this.aspectLabel,
    required this.hasVoiceover,
    required this.fileName,
    required this.accent,
    required this.code,
  });

  final String id;
  final String category;
  final String title;
  final String description;
  final String durationLabel;
  final String aspectLabel;
  final bool hasVoiceover;
  final String fileName;
  final Color accent;
  final String code;
}

const List<SceneTemplate> kSceneTemplates = [
  SceneTemplate(
    id: 'tpl_pythagoras',
    category: 'Математика',
    title: 'Теорема Пифагора (9:16)',
    description: 'Готовая вертикальная сцена для Reels/Shorts с озвучкой и MathTex.',
    durationLabel: '18s',
    aspectLabel: '9:16',
    hasVoiceover: true,
    fileName: 'PythagorasReels.py',
    accent: ManimPalette.cyan,
    code: '''
from manim import *
from manim_voiceover import VoiceoverScene


class PythagorasReels(VoiceoverScene):
    def construct(self):
        tri = Polygon([-2, -1, 0], [2, -1, 0], [-2, 1.5, 0], color=BLUE, stroke_width=4.0)
        formula = MathTex(r"a^2 + b^2 = c^2", color=YELLOW, font_size=56)
        formula.next_to(tri, DOWN, buff=0.6)

        with self.voiceover(text="Докажем теорему Пифагора за 20 секунд.") as tracker:
            self.play(Create(tri), run_time=tracker.duration)
        with self.voiceover(text="Сумма квадратов катетов равна квадрату гипотенузы.") as tracker:
            self.play(Write(formula), run_time=tracker.duration)
''',
  ),
  SceneTemplate(
    id: 'tpl_harmonic',
    category: 'Физика',
    title: 'Гармонические колебания',
    description: 'График sin(ωt) на координатных осях с плавной анимацией фазы.',
    durationLabel: '22s',
    aspectLabel: '16:9',
    hasVoiceover: true,
    fileName: 'HarmonicWave.py',
    accent: ManimPalette.emerald,
    code: '''
from manim import *
from manim_voiceover import VoiceoverScene


class HarmonicWave(VoiceoverScene):
    def construct(self):
        axes = Axes(x_range=[0, 6.28], y_range=[-1.5, 1.5])
        wave = axes.plot(lambda x: np.sin(x), color=GREEN, stroke_width=4.0)

        with self.voiceover(text="Посмотрим на график гармонического колебания синуса.") as tracker:
            self.play(Create(axes), Create(wave), run_time=tracker.duration)
''',
  ),
  SceneTemplate(
    id: 'tpl_bsearch',
    category: 'Алгоритмы',
    title: 'Бинарный поиск O(log n)',
    description: 'Визуализация сужения границ массива и подсветки центрального элемента.',
    durationLabel: '15s',
    aspectLabel: '1:1',
    hasVoiceover: true,
    fileName: 'BinarySearch.py',
    accent: ManimPalette.gold,
    code: '''
from manim import *
from manim_voiceover import VoiceoverScene


class BinarySearch(VoiceoverScene):
    def construct(self):
        boxes = VGroup(*[Square(side_length=0.8, color=BLUE) for _ in range(5)]).arrange(RIGHT, buff=0.15)
        label = MathTex(r"O(\\log n)", color=YELLOW, font_size=54)
        label.next_to(boxes, UP, buff=0.7)

        with self.voiceover(text="Бинарный поиск делит массив пополам на каждом шаге.") as tracker:
            self.play(Create(boxes), Write(label), run_time=tracker.duration)
''',
  ),
];

/// Gallery of pre-built Manim + Voiceover templates with 1-tap open in Playground.
class TemplatesScreen extends ConsumerStatefulWidget {
  const TemplatesScreen({super.key});

  @override
  ConsumerState<TemplatesScreen> createState() => _TemplatesScreenState();
}

class _TemplatesScreenState extends ConsumerState<TemplatesScreen> {
  String _selectedCategory = 'Все';
  static const List<String> _categories = [
    'Все',
    'Математика',
    'Физика',
    'Алгоритмы',
  ];

  @override
  Widget build(BuildContext context) {
    final visible = _selectedCategory == 'Все'
        ? kSceneTemplates
        : kSceneTemplates
            .where((t) => t.category == _selectedCategory)
            .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Галерея шаблонов'),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: ManimPalette.border),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        children: [
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _categories.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final cat = _categories[index];
                final isSelected = cat == _selectedCategory;
                return ChoiceChip(
                  visualDensity: VisualDensity.compact,
                  selected: isSelected,
                  label: Text(cat, style: const TextStyle(fontSize: 12)),
                  selectedColor: ManimPalette.cyan.withValues(alpha: 0.2),
                  onSelected: (_) => setState(() => _selectedCategory = cat),
                );
              },
            ),
          ),
          const SizedBox(height: 14),
          for (final tpl in visible)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: ManimPalette.bgCard,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: ManimPalette.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: tpl.accent.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          tpl.category,
                          style: TextStyle(
                            color: tpl.accent,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${tpl.aspectLabel} • ${tpl.durationLabel}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: ManimPalette.textMuted,
                        ),
                      ),
                      const Spacer(),
                      if (tpl.hasVoiceover)
                        const Icon(
                          Icons.record_voice_over_rounded,
                          size: 16,
                          color: ManimPalette.emerald,
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    tpl.title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: ManimPalette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    tpl.description,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: ManimPalette.textMuted,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () {
                        ref.read(playgroundProvider.notifier).loadLessonScene(
                              fileName: tpl.fileName,
                              code: tpl.code,
                            );
                        context.go('/playground');
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: tpl.accent,
                        foregroundColor: ManimPalette.bgDeep,
                      ),
                      icon: const Icon(Icons.edit_rounded, size: 17),
                      label: const Text('Открыть и изменить'),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
