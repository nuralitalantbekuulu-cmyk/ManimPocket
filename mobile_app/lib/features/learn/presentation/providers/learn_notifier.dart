import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/storage/local_prefs.dart';
import '../../domain/lesson_models.dart';

class LearnState {
  const LearnState({
    required this.lessons,
    required this.completedLessonIds,
    required this.streakDays,
    required this.totalXp,
    required this.activeLessonIndex,
    required this.playingAudioLessonId,
    required this.audioProgress,
    required this.selectedBlankOption,
    required this.assembledBlocks,
    this.feedbackMessage,
    this.isFeedbackSuccess,
  });

  final List<MicroLesson> lessons;
  final Set<String> completedLessonIds;
  final int streakDays;
  final int totalXp;
  final int activeLessonIndex;
  final String? playingAudioLessonId;
  final double audioProgress;
  final String? selectedBlankOption;
  final List<String> assembledBlocks;
  final String? feedbackMessage;
  final bool? isFeedbackSuccess;

  MicroLesson get activeLesson => lessons[activeLessonIndex];

  LearnState copyWith({
    List<MicroLesson>? lessons,
    Set<String>? completedLessonIds,
    int? streakDays,
    int? totalXp,
    int? activeLessonIndex,
    String? playingAudioLessonId,
    bool clearPlayingAudio = false,
    double? audioProgress,
    String? selectedBlankOption,
    bool clearSelectedBlank = false,
    List<String>? assembledBlocks,
    String? feedbackMessage,
    bool? isFeedbackSuccess,
    bool clearFeedback = false,
  }) {
    return LearnState(
      lessons: lessons ?? this.lessons,
      completedLessonIds: completedLessonIds ?? this.completedLessonIds,
      streakDays: streakDays ?? this.streakDays,
      totalXp: totalXp ?? this.totalXp,
      activeLessonIndex: activeLessonIndex ?? this.activeLessonIndex,
      playingAudioLessonId: clearPlayingAudio
          ? null
          : (playingAudioLessonId ?? this.playingAudioLessonId),
      audioProgress: audioProgress ?? this.audioProgress,
      selectedBlankOption: clearSelectedBlank
          ? null
          : (selectedBlankOption ?? this.selectedBlankOption),
      assembledBlocks: assembledBlocks ?? this.assembledBlocks,
      feedbackMessage: clearFeedback
          ? null
          : (feedbackMessage ?? this.feedbackMessage),
      isFeedbackSuccess: clearFeedback
          ? null
          : (isFeedbackSuccess ?? this.isFeedbackSuccess),
    );
  }
}

final NotifierProvider<LearnNotifier, LearnState> learnProvider =
    NotifierProvider<LearnNotifier, LearnState>(LearnNotifier.new);

class LearnNotifier extends Notifier<LearnState> {
  Timer? _audioTimer;

  @override
  LearnState build() {
    ref.onDispose(() {
      _audioTimer?.cancel();
      _audioTimer = null;
    });
    _restoreProgress();

    return const LearnState(
      lessons: kInitialMicroLessons,
      completedLessonIds: {},
      streakDays: 3,
      totalXp: 120,
      activeLessonIndex: 0,
      playingAudioLessonId: null,
      audioProgress: 0.0,
      selectedBlankOption: null,
      assembledBlocks: [],
    );
  }

  Future<void> _restoreProgress() async {
    final saved = await LocalPrefs.loadProgress();
    if (saved == null || !ref.mounted) return;
    state = state.copyWith(
      completedLessonIds: saved.completedIds,
      totalXp: saved.totalXp,
      streakDays: saved.streakDays,
    );
  }

  void selectLesson(int index) {
    HapticFeedback.selectionClick();
    _stopAudio();
    state = state.copyWith(
      activeLessonIndex: index.clamp(0, state.lessons.length - 1),
      clearPlayingAudio: true,
      audioProgress: 0.0,
      clearSelectedBlank: true,
      assembledBlocks: const [],
      clearFeedback: true,
    );
  }

  void toggleLessonAudio(MicroLesson lesson) {
    HapticFeedback.selectionClick();
    if (state.playingAudioLessonId == lesson.id) {
      _stopAudio();
      state = state.copyWith(clearPlayingAudio: true);
      return;
    }

    _stopAudio();
    state = state.copyWith(
      playingAudioLessonId: lesson.id,
      audioProgress: 0.0,
    );

    _audioTimer = Timer.periodic(const Duration(milliseconds: 120), (timer) {
      final next = state.audioProgress + (0.12 / lesson.audioDurationSec);
      if (next >= 1.0) {
        timer.cancel();
        _audioTimer = null;
        state = state.copyWith(
          clearPlayingAudio: true,
          audioProgress: 0.0,
        );
      } else {
        state = state.copyWith(audioProgress: next);
      }
    });
  }

  void _stopAudio() {
    _audioTimer?.cancel();
    _audioTimer = null;
  }

  void pickBlankOption(String option) {
    HapticFeedback.selectionClick();
    state = state.copyWith(
      selectedBlankOption: option,
      clearFeedback: true,
    );
  }

  void checkBlankAnswer() {
    final lesson = state.activeLesson;
    final answer = state.selectedBlankOption;
    if (answer == null) return;

    if (answer == lesson.correctBlankAnswer) {
      HapticFeedback.mediumImpact();
      _markCompleted(
        lesson,
        'Отлично! Create(circle) рисует фигуру по контуру. +${lesson.xpReward} XP',
      );
    } else {
      HapticFeedback.lightImpact();
      state = state.copyWith(
        feedbackMessage:
            'Почти! Для отрисовки фигуры нужна анимация Create(), а не "$answer".',
        isFeedbackSuccess: false,
      );
    }
  }

  void toggleCodeBlock(String line) {
    HapticFeedback.selectionClick();
    final next = List<String>.from(state.assembledBlocks);
    if (!next.remove(line)) {
      next.add(line);
    }
    state = state.copyWith(assembledBlocks: next, clearFeedback: true);
  }

  void clearCodeBlocks() {
    HapticFeedback.selectionClick();
    state = state.copyWith(assembledBlocks: const [], clearFeedback: true);
  }

  void checkCodeBlocks() {
    final lesson = state.activeLesson;
    final expected = lesson.correctBlockOrder;
    final actual = state.assembledBlocks;

    final matches = actual.length == expected.length &&
        List.generate(expected.length, (i) => actual[i] == expected[i])
            .every((ok) => ok);

    if (matches) {
      HapticFeedback.mediumImpact();
      _markCompleted(
        lesson,
        'Идеальная последовательность! +${lesson.xpReward} XP',
      );
    } else {
      HapticFeedback.lightImpact();
      state = state.copyWith(
        feedbackMessage:
            'Сначала объявите circle и square, затем Transform, а в конце self.wait(0.5).',
        isFeedbackSuccess: false,
      );
    }
  }

  void markLiveChallengeOpened() {
    final lesson = state.activeLesson;
    HapticFeedback.mediumImpact();
    _markCompleted(
      lesson,
      'Сцена открыта в Песочнице! Попробуйте поменять формулу или голос.',
    );
  }

  void _markCompleted(MicroLesson lesson, String message) {
    final alreadyDone = state.completedLessonIds.contains(lesson.id);
    final nextCompleted = Set<String>.from(state.completedLessonIds)
      ..add(lesson.id);
    final nextXp = alreadyDone ? state.totalXp : state.totalXp + lesson.xpReward;
    state = state.copyWith(
      completedLessonIds: nextCompleted,
      totalXp: nextXp,
      feedbackMessage: message,
      isFeedbackSuccess: true,
    );
    LocalPrefs.saveProgress(
      completedIds: nextCompleted,
      totalXp: nextXp,
      streakDays: state.streakDays,
    );
  }
}
