import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
// Note: On Flutter <3.47, replace package:material_ui/material_ui.dart with package:flutter/material.dart.
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/manim_theme.dart';
import '../../../playground/presentation/providers/playground_notifier.dart';
import '../../domain/lesson_models.dart';
import '../providers/learn_notifier.dart';

/// Duolingo/Mimo-style interactive micro-lessons with audio explanations
/// and direct Live Challenge handoff to Pocket Playground.
class LearnPathScreen extends ConsumerWidget {
  const LearnPathScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(learnProvider);
    final notifier = ref.read(learnProvider.notifier);
    final lesson = state.activeLesson;
    final isAudioPlaying = state.playingAudioLessonId == lesson.id;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Микро-уроки Manim'),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 8),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: ManimPalette.gold.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.local_fire_department_rounded,
                  size: 15,
                  color: ManimPalette.gold,
                ),
                const SizedBox(width: 4),
                Text(
                  '${state.streakDays} дн.',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: ManimPalette.gold,
                  ),
                ),
              ],
            ),
          ),
          Container(
            margin: const EdgeInsets.only(right: 12),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: ManimPalette.emerald.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              '${state.totalXp} XP',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: ManimPalette.emerald,
              ),
            ),
          ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: ManimPalette.border),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        children: [
          // Horizontal lesson selector pills (Levels 1-3)
          SizedBox(
            height: 76,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: state.lessons.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final item = state.lessons[index];
                final isSelected = index == state.activeLessonIndex;
                final isDone = state.completedLessonIds.contains(item.id);
                return InkWell(
                  onTap: () => notifier.selectLesson(index),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    width: 164,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? ManimPalette.cyan.withValues(alpha: 0.16)
                          : ManimPalette.bgCard,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isDone
                            ? ManimPalette.emerald
                            : (isSelected
                                ? ManimPalette.cyan
                                : ManimPalette.border),
                        width: isSelected ? 1.5 : 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Text(
                              'Урок ${item.levelNumber}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: isDone
                                    ? ManimPalette.emerald
                                    : ManimPalette.cyan,
                              ),
                            ),
                            const Spacer(),
                            if (isDone)
                              const Icon(
                                Icons.check_circle_rounded,
                                size: 15,
                                color: ManimPalette.emerald,
                              )
                            else
                              Text(
                                '${item.durationMin} мин',
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  color: ManimPalette.textMuted,
                                ),
                              ),
                          ],
                        ),
                        Text(
                          item.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: ManimPalette.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 14),

          // Main lesson card
          Container(
            padding: const EdgeInsets.all(16),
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
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: ManimPalette.cyan.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          lesson.levelTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: ManimPalette.cyan,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      lesson.exerciseType.label,
                      style: const TextStyle(
                        fontSize: 11,
                        color: ManimPalette.gold,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  lesson.title,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    color: ManimPalette.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  lesson.summary,
                  style: const TextStyle(
                    fontSize: 13.5,
                    height: 1.48,
                    color: ManimPalette.textMuted,
                  ),
                ),
                const SizedBox(height: 12),

                // Audio explanation card ("Слушать урок")
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: ManimPalette.bgDeep,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isAudioPlaying
                          ? ManimPalette.emerald
                          : ManimPalette.border,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          IconButton(
                            onPressed: () => notifier.toggleLessonAudio(lesson),
                            icon: Icon(
                              isAudioPlaying
                                  ? Icons.pause_circle_filled_rounded
                                  : Icons.play_circle_filled_rounded,
                              color: ManimPalette.emerald,
                              size: 32,
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Слушать урок (аудио-объяснение)',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: ManimPalette.textPrimary,
                                  ),
                                ),
                                Text(
                                  lesson.audioScript,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: ManimPalette.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (isAudioPlaying) ...[
                        const SizedBox(height: 6),
                        LinearProgressIndicator(
                          value: state.audioProgress,
                          color: ManimPalette.emerald,
                          backgroundColor: ManimPalette.border,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Styled LaTeX / formula card
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A0F18),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: ManimPalette.gold.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    lesson.formulaDisplay,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'serif',
                      fontSize: 15.5,
                      fontWeight: FontWeight.w600,
                      color: ManimPalette.gold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Interactive Exercise Card
          _ExerciseCard(
            lesson: lesson,
            state: state,
            notifier: notifier,
            onOpenPlayground: (fileName, code) {
              ref.read(playgroundProvider.notifier).loadLessonScene(
                    fileName: fileName,
                    code: code,
                  );
              notifier.markLiveChallengeOpened();
              context.go('/playground');
            },
          ),

          if (state.feedbackMessage != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: (state.isFeedbackSuccess ?? false)
                    ? ManimPalette.emerald.withValues(alpha: 0.14)
                    : ManimPalette.coral.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: (state.isFeedbackSuccess ?? false)
                      ? ManimPalette.emerald
                      : ManimPalette.coral,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    (state.isFeedbackSuccess ?? false)
                        ? Icons.check_circle_rounded
                        : Icons.info_outline_rounded,
                    color: (state.isFeedbackSuccess ?? false)
                        ? ManimPalette.emerald
                        : ManimPalette.coral,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      state.feedbackMessage!,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: ManimPalette.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ExerciseCard extends StatelessWidget {
  const _ExerciseCard({
    required this.lesson,
    required this.state,
    required this.notifier,
    required this.onOpenPlayground,
  });

  final MicroLesson lesson;
  final LearnState state;
  final LearnNotifier notifier;
  final void Function(String fileName, String code) onOpenPlayground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ManimPalette.bgCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ManimPalette.border),
      ),
      child: switch (lesson.exerciseType) {
        LessonExerciseType.fillInTheBlank => _buildFillInTheBlank(),
        LessonExerciseType.codeBlocks => _buildCodeBlocks(),
        LessonExerciseType.liveChallenge => _buildLiveChallenge(),
      },
    );
  }

  Widget _buildFillInTheBlank() {
    final preview = lesson.codeTemplate.replaceFirst(
      '_____',
      state.selectedBlankOption ?? '_____',
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Заполните пропуск в коде',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: ManimPalette.bgDeep,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: ManimPalette.border),
          ),
          child: Text(
            preview,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 12.5,
              height: 1.45,
              color: ManimPalette.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final option in lesson.blankOptions)
              ChoiceChip(
                selected: state.selectedBlankOption == option,
                label: Text(
                  option,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5),
                ),
                selectedColor: ManimPalette.cyan.withValues(alpha: 0.22),
                onSelected: (_) => notifier.pickBlankOption(option),
              ),
          ],
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: state.selectedBlankOption == null
                ? null
                : notifier.checkBlankAnswer,
            icon: const Icon(Icons.check_rounded),
            label: const Text('Проверить ответ'),
          ),
        ),
      ],
    );
  }

  Widget _buildCodeBlocks() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Соберите строки по порядку (тапните)',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
            ),
            TextButton(
              onPressed: notifier.clearCodeBlocks,
              child: const Text('Сброс'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 84),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: ManimPalette.bgDeep,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: ManimPalette.border),
          ),
          child: state.assembledBlocks.isEmpty
              ? const Text(
                  'Нажимайте на блоки ниже, чтобы собрать construct(self)…',
                  style: TextStyle(fontSize: 12, color: ManimPalette.textMuted),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < state.assembledBlocks.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          '${i + 1}. ${state.assembledBlocks[i]}',
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12,
                            color: ManimPalette.emerald,
                          ),
                        ),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final block in lesson.codeBlockOptions)
              ActionChip(
                backgroundColor: state.assembledBlocks.contains(block)
                    ? ManimPalette.emerald.withValues(alpha: 0.16)
                    : ManimPalette.bgElevated,
                side: BorderSide(
                  color: state.assembledBlocks.contains(block)
                      ? ManimPalette.emerald
                      : ManimPalette.border,
                ),
                label: Text(
                  block,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 11.5),
                ),
                onPressed: () => notifier.toggleCodeBlock(block),
              ),
          ],
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: state.assembledBlocks.length <
                    lesson.correctBlockOrder.length
                ? null
                : notifier.checkCodeBlocks,
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('Проверить сборку'),
          ),
        ),
      ],
    );
  }

  Widget _buildLiveChallenge() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Live Challenge: запуск с озвучкой',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: ManimPalette.bgDeep,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: ManimPalette.border),
          ),
          child: Text(
            lesson.codeTemplate,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 12,
              color: ManimPalette.cyan,
            ),
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: () => onOpenPlayground(
              lesson.sandboxFileName ?? 'LessonScene.py',
              lesson.sandboxCode ?? '',
            ),
            style: FilledButton.styleFrom(
              backgroundColor: ManimPalette.emerald,
              foregroundColor: ManimPalette.bgDeep,
            ),
            icon: const Icon(Icons.rocket_launch_rounded),
            label: const Text('Открыть в Песочнице'),
          ),
        ),
      ],
    );
  }
}
