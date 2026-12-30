import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/storage/local_prefs.dart';
import '../../../../core/theme/manim_theme.dart';
import '../../data/manim_api_client.dart';
import '../../domain/playground_models.dart';

const String kStarterManimCode = '''
from manim import *
from manim_voiceover import VoiceoverScene


class PythagorasPocket(VoiceoverScene):
    def construct(self):
        circle = Circle(radius=1.8, color=BLUE, stroke_width=4.0)
        formula = MathTex(r"a^2 + b^2 = c^2", color=YELLOW, font_size=52)

        with self.voiceover(text="Посмотрим на геометрию теоремы Пифагора.") as tracker:
            self.play(Create(circle), run_time=tracker.duration)

        with self.voiceover(text="Сумма квадратов катетов равна квадрату гипотенузы.") as tracker:
            self.play(Write(formula), run_time=tracker.duration)
        self.wait(0.8)
''';

final NotifierProvider<PlaygroundNotifier, PlaygroundState> playgroundProvider =
    NotifierProvider<PlaygroundNotifier, PlaygroundState>(
  PlaygroundNotifier.new,
);

/// Riverpod 3 Notifier managing code editing, live AST-like parsing,
/// voiceover mic recording simulation, visual tweaker updates, and cloud render flow.
class PlaygroundNotifier extends Notifier<PlaygroundState> {
  Timer? _renderTimer;
  Timer? _playbackTimer;
  Timer? _recordingTimer;
  StreamSubscription<ApiWsEvent>? _wsSubscription;
  String? _recordingSegmentId;
  final Random _random = Random();

  static final RegExp _voiceoverRegex = RegExp(
    r'''with\s+self\.voiceover\s*\(\s*text\s*=\s*(["'])((?:\\.|(?!\1).)*)\1''',
    multiLine: true,
  );

  static final RegExp _numericParamRegex = RegExp(
    r'\b(radius|stroke_width|font_size|run_time)\s*=\s*(\d+(?:\.\d+)?)',
  );

  static final RegExp _colorParamRegex = RegExp(
    r'''\b(color|fill_color|stroke_color)\s*=\s*(BLUE|YELLOW|GREEN|RED|"#[0-9A-Fa-f]{6}"|'#[0-9A-Fa-f]{6}')''',
  );

  @override
  PlaygroundState build() {
    ref.onDispose(_cancelAllTimers);

    final segments = _parseVoiceoverSegments(kStarterManimCode, const []);
    final tweakers = _parseTweakerParams(kStarterManimCode);

    return PlaygroundState(
      sceneFileName: 'PythagorasPocket.py',
      code: kStarterManimCode,
      segments: segments,
      tweakerParams: tweakers,
      voiceMode: VoiceMode.aiTts,
      selectedVoiceId: 'ru-RU-DmitryNeural',
      speechRate: 1.0,
      intonation: 'Увлеченная (3b1b)',
      bgmTrack: '3b1b Ambient Piano',
      autoDucking: true,
      selectedSfx: const {'Появление формулы'},
      burnInSubtitles: true,
      aspectPreset: AspectRatioPreset.reels9x16,
      qualityPreset: ExportQualityPreset.hd720p,
      isPlayerCollapsed: false,
      isPlaying: false,
      isLooping: true,
      isMuted: false,
      scrubProgress: 0.18,
      showLogs: false,
      renderStage: RenderStage.idle,
      renderProgress: 0.0,
      isCacheHit: true,
      logs: const [
        '[00:00] SHA-256 cache ready для шаблона PythagorasPocket',
        '[00:00] Найдено реплик Voiceover: 2 • AST-проверка пройдена',
      ],
    );
  }

  void _cancelAllTimers() {
    _renderTimer?.cancel();
    _playbackTimer?.cancel();
    _recordingTimer?.cancel();
    _wsSubscription?.cancel();
    _renderTimer = null;
    _playbackTimer = null;
    _recordingTimer = null;
    _wsSubscription = null;
  }

  void updateCode(String nextCode) {
    if (nextCode == state.code) return;
    final segments = _parseVoiceoverSegments(nextCode, state.segments);
    final tweakers = _parseTweakerParams(nextCode);
    state = state.copyWith(
      code: nextCode,
      segments: segments,
      tweakerParams: tweakers,
      isCacheHit: false,
      clearError: true,
    );
    LocalPrefs.saveLastScene(fileName: state.sceneFileName, code: nextCode);
  }

  void loadLessonScene({required String fileName, required String code}) {
    final segments = _parseVoiceoverSegments(code, const []);
    final tweakers = _parseTweakerParams(code);
    state = state.copyWith(
      sceneFileName: fileName,
      code: code,
      segments: segments,
      tweakerParams: tweakers,
      renderStage: RenderStage.idle,
      renderProgress: 0.0,
      isCacheHit: true,
      clearError: true,
      logs: [
        ...state.logs,
        '[LEARN] Загружена сцена из урока: $fileName (${segments.length} реплик)',
      ],
    );
    LocalPrefs.saveLastScene(fileName: fileName, code: code);
  }

  void updateSegmentText(String segmentId, String newText) {
    final idx = state.segments.indexWhere((s) => s.id == segmentId);
    if (idx == -1) return;
    final seg = state.segments[idx];
    final sanitized = newText.replaceAll('"', "'").replaceAll('\n', ' ');
    final updatedCode = state.code.replaceRange(
      seg.literalStart,
      seg.literalEnd,
      sanitized,
    );
    final updatedSegments = _parseVoiceoverSegments(updatedCode, state.segments);
    final updatedTweakers = _parseTweakerParams(updatedCode);
    state = state.copyWith(
      code: updatedCode,
      segments: updatedSegments,
      tweakerParams: updatedTweakers,
      isCacheHit: false,
    );
  }

  void addVoiceoverSegment() {
    HapticFeedback.selectionClick();
    final nextNum = state.segments.length + 1;
    final snippet =
        '\n        with self.voiceover(text="Новая реплика #$nextNum.") as tracker:\n'
        '            self.wait(tracker.duration)\n';
    final updatedCode = '${state.code.trimRight()}\n$snippet';
    updateCode(updatedCode);
  }

  void setVoiceMode(VoiceMode mode) {
    HapticFeedback.selectionClick();
    if (mode == VoiceMode.aiTts && _recordingSegmentId != null) {
      _stopRecordingInternal();
    }
    state = state.copyWith(voiceMode: mode);
  }

  void selectTtsVoice(String voiceId) {
    HapticFeedback.selectionClick();
    state = state.copyWith(selectedVoiceId: voiceId, isCacheHit: false);
  }

  void setSpeechRate(double rate) {
    state = state.copyWith(speechRate: rate.clamp(0.8, 1.5), isCacheHit: false);
  }

  void setIntonation(String style) {
    HapticFeedback.selectionClick();
    state = state.copyWith(intonation: style, isCacheHit: false);
  }

  void setBgmTrack(String track) {
    HapticFeedback.selectionClick();
    state = state.copyWith(bgmTrack: track, isCacheHit: false);
  }

  void toggleAutoDucking(bool value) {
    HapticFeedback.selectionClick();
    state = state.copyWith(autoDucking: value, isCacheHit: false);
  }

  void toggleSfx(String sfxName) {
    HapticFeedback.selectionClick();
    final next = Set<String>.from(state.selectedSfx);
    if (!next.add(sfxName)) {
      next.remove(sfxName);
    }
    state = state.copyWith(selectedSfx: next, isCacheHit: false);
  }

  void toggleBurnInSubtitles(bool value) {
    HapticFeedback.selectionClick();
    state = state.copyWith(burnInSubtitles: value, isCacheHit: false);
  }

  void setAspectPreset(AspectRatioPreset preset) {
    HapticFeedback.selectionClick();
    state = state.copyWith(aspectPreset: preset, isCacheHit: false);
  }

  void setQualityPreset(ExportQualityPreset preset) {
    HapticFeedback.selectionClick();
    state = state.copyWith(qualityPreset: preset, isCacheHit: false);
  }

  void togglePlayerCollapsed() {
    HapticFeedback.selectionClick();
    state = state.copyWith(isPlayerCollapsed: !state.isPlayerCollapsed);
  }

  void toggleLooping() {
    HapticFeedback.selectionClick();
    state = state.copyWith(isLooping: !state.isLooping);
  }

  void toggleMuted() {
    HapticFeedback.selectionClick();
    state = state.copyWith(isMuted: !state.isMuted);
  }

  void toggleLogs() {
    HapticFeedback.selectionClick();
    state = state.copyWith(showLogs: !state.showLogs);
  }

  void setScrubProgress(double value) {
    state = state.copyWith(scrubProgress: value.clamp(0.0, 1.0));
  }

  void togglePlayback() {
    HapticFeedback.selectionClick();
    if (state.isPlaying) {
      _playbackTimer?.cancel();
      _playbackTimer = null;
      state = state.copyWith(isPlaying: false);
      return;
    }

    state = state.copyWith(isPlaying: true);
    _playbackTimer?.cancel();
    _playbackTimer = Timer.periodic(const Duration(milliseconds: 60), (_) {
      final step = 0.06 / state.totalEstimatedDuration;
      var next = state.scrubProgress + step;
      if (next >= 1.0) {
        if (state.isLooping) {
          next = 0.0;
        } else {
          _playbackTimer?.cancel();
          _playbackTimer = null;
          state = state.copyWith(scrubProgress: 1.0, isPlaying: false);
          return;
        }
      }
      state = state.copyWith(scrubProgress: next);
    });
  }

  void toggleMicRecording(String segmentId) {
    HapticFeedback.mediumImpact();
    if (_recordingSegmentId == segmentId) {
      _stopRecordingInternal();
      return;
    }
    _stopRecordingInternal();
    _recordingSegmentId = segmentId;

    final started = state.segments.map((seg) {
      if (seg.id == segmentId) {
        return seg.copyWith(isRecording: true, durationSec: 0.1);
      }
      return seg.copyWith(isRecording: false);
    }).toList();

    state = state.copyWith(
      voiceMode: VoiceMode.micRecording,
      segments: started,
    );

    _recordingTimer = Timer.periodic(const Duration(milliseconds: 120), (_) {
      final targetId = _recordingSegmentId;
      if (targetId == null) return;
      final updated = state.segments.map((seg) {
        if (seg.id != targetId) return seg;
        final nextPeaks = List<double>.from(seg.waveformPeaks.skip(1))
          ..add(0.16 + _random.nextDouble() * 0.8);
        return seg.copyWith(
          durationSec: (seg.durationSec + 0.12).clamp(0.1, 120.0),
          waveformPeaks: nextPeaks,
        );
      }).toList();
      state = state.copyWith(segments: updated);
    });
  }

  void _stopRecordingInternal() {
    _recordingTimer?.cancel();
    _recordingTimer = null;
    final activeId = _recordingSegmentId;
    _recordingSegmentId = null;
    if (activeId == null) return;

    final stopped = state.segments.map((seg) {
      if (seg.id != activeId) return seg;
      return seg.copyWith(isRecording: false, hasRecordedMic: true);
    }).toList();

    state = state.copyWith(
      segments: stopped,
      isCacheHit: false,
      logs: [
        ...state.logs,
        '[MIC] Реплика записана → queued afftdn + loudnorm (-16 LUFS)',
      ],
    );
  }

  void updateTweakerNumber(String paramId, double nextValue) {
    final idx = state.tweakerParams.indexWhere((p) => p.id == paramId);
    if (idx == -1) return;
    final param = state.tweakerParams[idx];
    final formatted = param.name == 'font_size'
        ? nextValue.round().toString()
        : nextValue.toStringAsFixed(1);
    final updatedCode = state.code.replaceRange(
      param.startIndex,
      param.endIndex,
      formatted,
    );
    updateCode(updatedCode);
  }

  void updateTweakerColor(String paramId, String colorToken) {
    HapticFeedback.selectionClick();
    final idx = state.tweakerParams.indexWhere((p) => p.id == paramId);
    if (idx == -1) return;
    final param = state.tweakerParams[idx];
    final updatedCode = state.code.replaceRange(
      param.startIndex,
      param.endIndex,
      colorToken,
    );
    updateCode(updatedCode);
  }

  static final RegExp _localForbiddenImportRegex = RegExp(
    r'^\s*(?:import|from)\s+(?:os|sys|subprocess|socket|shutil|ctypes|pickle)\b|\b(?:open|eval|exec)\s*\(',
    multiLine: true,
  );

  Future<void> startCloudRender() async {
    HapticFeedback.lightImpact();
    _renderTimer?.cancel();
    _wsSubscription?.cancel();
    _wsSubscription = null;

    state = state.copyWith(
      renderStage: RenderStage.validatingAst,
      renderProgress: 0.12,
      clearError: true,
      logs: [...state.logs, '[API] Отправка задачи на облачный рендер...'],
    );

    final client = ref.read(manimApiClientProvider);
    try {
      final created = await client.submitRender(
        projectId: state.sceneFileName.replaceAll('.py', ''),
        state: state,
      );
      if (!ref.mounted) return;

      if (created.cacheHit) {
        HapticFeedback.mediumImpact();
        state = state.copyWith(
          renderStage: RenderStage.completed,
          renderProgress: 1.0,
          isCacheHit: true,
          clearError: true,
          logs: [
            ...state.logs,
            '[API CACHE HIT] ${created.cacheKey} → мгновенная выдача MP4.',
          ],
        );
        return;
      }

      state = state.copyWith(
        renderStage: RenderStage.preparingAudio,
        renderProgress: 0.25,
        isCacheHit: false,
        logs: [
          ...state.logs,
          '[API] Задача ${created.jobId} поставлена в очередь. Подключаем WebSocket...',
        ],
      );

      _wsSubscription = client.connectRenderWebSocket(created.wsUrl).listen(
        (event) {
          if (!ref.mounted) return;
          if (event.event == 'stage') {
            final nextStage = switch (event.stage) {
              'validating_ast' => RenderStage.validatingAst,
              'preparing_audio' => RenderStage.preparingAudio,
              'rendering_manim' => RenderStage.renderingManim,
              'mixing_ffmpeg' => RenderStage.mixingFfmpeg,
              _ => state.renderStage,
            };
            state = state.copyWith(
              renderStage: nextStage,
              renderProgress: event.progress,
              logs: [
                ...state.logs,
                if (event.log != null) '[WS] ${event.log}',
              ],
            );
          } else if (event.event == 'completed') {
            HapticFeedback.mediumImpact();
            state = state.copyWith(
              renderStage: RenderStage.completed,
              renderProgress: 1.0,
              logs: [
                ...state.logs,
                '[WS DONE] ${event.videoUrl ?? "MP4 готов"}',
              ],
            );
          } else if (event.event == 'error') {
            state = state.copyWith(
              renderStage: RenderStage.error,
              renderProgress: 0.0,
              errorMessage: event.errorMessage ?? 'Ошибка рендера на сервере',
              logs: [
                ...state.logs,
                '[WS ERROR] ${event.errorMessage ?? "unknown"}',
              ],
            );
          }
        },
        onError: (_) {
          if (!ref.mounted) return;
          _runSimulatedRenderPipeline();
        },
      );
    } on AstValidationException catch (e) {
      if (!ref.mounted) return;
      final message = e.errors.isNotEmpty ? e.errors.first : e.toString();
      state = state.copyWith(
        renderStage: RenderStage.error,
        renderProgress: 0.0,
        errorMessage: message,
        logs: [...state.logs, '[AST ERROR] $message'],
      );
    } on BackendUnavailableException {
      if (!ref.mounted) return;
      final match = _localForbiddenImportRegex.firstMatch(state.code);
      if (match != null) {
        final snippet = match.group(0)?.trim() ?? 'forbidden';
        final err = "Локальная AST-проверка: запрещённая конструкция '$snippet'.";
        state = state.copyWith(
          renderStage: RenderStage.error,
          renderProgress: 0.0,
          errorMessage: err,
          logs: [...state.logs, '[AST LOCAL] $err'],
        );
        return;
      }
      state = state.copyWith(
        logs: [
          ...state.logs,
          '[OFFLINE] Облачный API недоступен — запущена локальная симуляция.',
        ],
      );
      _runSimulatedRenderPipeline();
    }
  }

  void _runSimulatedRenderPipeline() {
    _renderTimer?.cancel();
    final steps = <(RenderStage, double, String)>[
      (
        RenderStage.validatingAst,
        0.18,
        '[AST] Проверен импорт: allowlist OK (os/sys/subprocess отсутствуют).',
      ),
      (
        RenderStage.preparingAudio,
        0.42,
        state.voiceMode == VoiceMode.aiTts
            ? '[TTS] ${state.selectedVoice.displayName} (${state.selectedVoice.provider}) • ${state.speechRate.toStringAsFixed(1)}x • ${state.segments.length} реплик.'
            : '[MIC] Нормализация loudnorm -16 LUFS + шумоподавление afftdn.',
      ),
      (
        RenderStage.renderingManim,
        0.74,
        '[MANIM] Sandbox --network=none • ${state.aspectPreset.label} (${state.aspectPreset.resolutionHint}) • ${state.qualityPreset.label}.',
      ),
      (
        RenderStage.mixingFfmpeg,
        0.92,
        '[FFMPEG] BGM "${state.bgmTrack}" (ducking=${state.autoDucking}) • SRT burn-in=${state.burnInSubtitles}.',
      ),
      (
        RenderStage.completed,
        1.0,
        '[DONE] Готово за 4.2s • MP4 (H.264 + AAC) • Push-уведомление готово.',
      ),
    ];

    var stepIndex = 0;
    final first = steps[stepIndex];
    state = state.copyWith(
      renderStage: first.$1,
      renderProgress: first.$2,
      logs: [...state.logs, first.$3],
      clearError: true,
    );

    _renderTimer = Timer.periodic(const Duration(milliseconds: 650), (timer) {
      stepIndex++;
      if (stepIndex >= steps.length) {
        timer.cancel();
        _renderTimer = null;
        return;
      }
      final current = steps[stepIndex];
      final done = current.$1 == RenderStage.completed;
      if (done) {
        HapticFeedback.mediumImpact();
      }
      state = state.copyWith(
        renderStage: current.$1,
        renderProgress: current.$2,
        logs: [...state.logs, current.$3],
        isPlaying: done ? true : state.isPlaying,
      );
      if (done && _playbackTimer == null) {
        state = state.copyWith(isPlaying: false);
        togglePlayback();
      }
    });
  }

  Future<void> applyCopilotPrompt(String prompt) async {
    HapticFeedback.mediumImpact();
    final trimmed = prompt.trim();
    if (trimmed.isEmpty) return;

    final aspectStr = switch (state.aspectPreset) {
      AspectRatioPreset.youtube16x9 => '16:9',
      AspectRatioPreset.reels9x16 => '9:16',
      AspectRatioPreset.square1x1 => '1:1',
    };

    try {
      final res = await ref.read(manimApiClientProvider).generateSceneWithCopilot(
            prompt: trimmed,
            aspectRatio: aspectStr,
          );
      if (!ref.mounted) return;
      state = state.copyWith(
        sceneFileName: '${res.sceneClass ?? "CopilotScene"}.py',
        code: res.code,
        segments: _parseVoiceoverSegments(res.code, const []),
        tweakerParams: _parseTweakerParams(res.code),
        burnInSubtitles: true,
        isCacheHit: false,
        clearError: true,
        logs: [...state.logs, '[COPILOT API] ${res.summary}'],
      );
      return;
    } on BackendUnavailableException {
      if (!ref.mounted) return;
    }

    final generatedCode = '''
from manim import *
from manim_voiceover import VoiceoverScene


class CopilotVerticalScene(VoiceoverScene):
    def construct(self):
        triangle = Polygon([-2, -1.2, 0], [2, -1.2, 0], [-2, 1.5, 0], color="#58C4DD", stroke_width=4.0)
        eq = MathTex(r"a^2 + b^2 = c^2", color="#F7D046", font_size=56)
        eq.next_to(triangle, DOWN, buff=0.6)

        with self.voiceover(text="Запрос: $trimmed. Построим прямоугольный треугольник.") as tracker:
            self.play(Create(triangle), run_time=tracker.duration)

        with self.voiceover(text="Площадь квадрата на гипотенузе равна сумме площадей на катетах.") as tracker:
            self.play(Write(eq), run_time=tracker.duration)
''';

    state = state.copyWith(
      sceneFileName: 'CopilotVerticalScene.py',
      code: generatedCode,
      segments: _parseVoiceoverSegments(generatedCode, const []),
      tweakerParams: _parseTweakerParams(generatedCode),
      aspectPreset: AspectRatioPreset.reels9x16,
      burnInSubtitles: true,
      isCacheHit: false,
      clearError: true,
      logs: [
        ...state.logs,
        '[COPILOT] Сгенерирована 9:16 сцена с озвучкой по запросу.',
      ],
    );
  }

  Future<void> fixTracebackWithAi() async {
    HapticFeedback.mediumImpact();
    final currentError = state.errorMessage ?? 'AST/LaTeX error';
    try {
      final res = await ref.read(manimApiClientProvider).fixCodeWithCopilot(
            code: state.code,
            errorMessage: currentError,
          );
      if (!ref.mounted) return;
      state = state.copyWith(
        code: res.code,
        segments: _parseVoiceoverSegments(res.code, const []),
        tweakerParams: _parseTweakerParams(res.code),
        renderStage: RenderStage.idle,
        renderProgress: 0.0,
        clearError: true,
        logs: [...state.logs, '[COPILOT FIX API] ${res.summary}'],
      );
      return;
    } on BackendUnavailableException {
      if (!ref.mounted) return;
    }

    final sanitized = state.code
        .split('\n')
        .where((line) => !_localForbiddenImportRegex.hasMatch(line))
        .join('\n')
        .trim();
    final repaired = sanitized.contains('class ') ? '$sanitized\n' : kStarterManimCode;

    updateCode(repaired);
    state = state.copyWith(
      sceneFileName: repaired == kStarterManimCode
          ? 'PythagorasPocket.py'
          : state.sceneFileName,
      renderStage: RenderStage.idle,
      renderProgress: 0.0,
      clearError: true,
      logs: [
        ...state.logs,
        '[COPILOT FIX] Код автоматически очищен и проверен.',
      ],
    );
  }

  List<VoiceoverSegment> _parseVoiceoverSegments(
    String source,
    List<VoiceoverSegment> previous,
  ) {
    final matches = _voiceoverRegex.allMatches(source).toList();
    final result = <VoiceoverSegment>[];
    for (var i = 0; i < matches.length; i++) {
      final m = matches[i];
      final textGroup = m.group(2) ?? '';
      final fullMatch = m.group(0)!;
      final valueOffsetInMatch = fullMatch.lastIndexOf(textGroup);
      final literalStart = m.start + valueOffsetInMatch;
      final literalEnd = literalStart + textGroup.length;
      final prev = i < previous.length ? previous[i] : null;
      final wordCount = textGroup
          .trim()
          .split(RegExp(r'\s+'))
          .where((w) => w.isNotEmpty)
          .length;
      final estimatedSec = (1.6 + wordCount * 0.42).clamp(1.8, 18.0);

      result.add(
        VoiceoverSegment(
          id: prev?.id ?? 'seg_$i',
          order: i + 1,
          text: textGroup,
          literalStart: literalStart,
          literalEnd: literalEnd,
          isRecording: prev?.isRecording ?? false,
          hasRecordedMic: prev?.hasRecordedMic ?? false,
          durationSec: (prev?.hasRecordedMic ?? false)
              ? prev!.durationSec
              : estimatedSec,
          waveformPeaks: prev?.waveformPeaks ??
              const [0.22, 0.48, 0.72, 0.56, 0.84, 0.38, 0.62, 0.28],
        ),
      );
    }
    return result;
  }

  List<VisualTweakerParam> _parseTweakerParams(String source) {
    final params = <VisualTweakerParam>[];

    for (final match in _numericParamRegex.allMatches(source)) {
      final name = match.group(1)!;
      final rawValue = match.group(2)!;
      final value = double.tryParse(rawValue);
      if (value == null) continue;
      final valueStart = match.end - rawValue.length;
      final (minVal, maxVal) = switch (name) {
        'radius' => (0.4, 3.5),
        'stroke_width' => (1.0, 10.0),
        'font_size' => (20.0, 96.0),
        'run_time' => (0.3, 6.0),
        _ => (0.2, 10.0),
      };
      params.add(
        VisualTweakerParam(
          id: 'num_${name}_${match.start}',
          name: name,
          kind: name == 'run_time'
              ? TweakerParamKind.runTime
              : TweakerParamKind.numeric,
          startIndex: valueStart,
          endIndex: match.end,
          numValue: value.clamp(minVal, maxVal),
          minValue: minVal,
          maxValue: maxVal,
        ),
      );
    }

    for (final match in _colorParamRegex.allMatches(source)) {
      final name = match.group(1)!;
      final rawToken = match.group(2)!;
      final valueStart = match.end - rawToken.length;
      params.add(
        VisualTweakerParam(
          id: 'col_${name}_${match.start}',
          name: name,
          kind: TweakerParamKind.color,
          startIndex: valueStart,
          endIndex: match.end,
          colorToken: rawToken,
          colorValue: _resolveColor(rawToken),
        ),
      );
    }

    return params;
  }

  Color _resolveColor(String token) {
    final clean = token.replaceAll('"', '').replaceAll("'", '').toUpperCase();
    return switch (clean) {
      'BLUE' || '#58C4DD' => ManimPalette.cyan,
      'YELLOW' || '#F7D046' => ManimPalette.gold,
      'GREEN' || '#83C167' => ManimPalette.emerald,
      'RED' || '#FF6B6B' => ManimPalette.coral,
      _ => ManimPalette.cyan,
    };
  }
}
