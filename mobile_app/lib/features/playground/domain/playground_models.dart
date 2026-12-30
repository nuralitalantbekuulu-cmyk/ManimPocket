// Note: On Flutter <3.47, replace package:material_ui/material_ui.dart with package:flutter/material.dart.
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/manim_theme.dart';

enum AspectRatioPreset {
  youtube16x9(
    label: '16:9',
    platformHint: 'YouTube',
    resolutionHint: '1920×1080',
    ratio: 16 / 9,
    icon: Icons.smart_display_outlined,
  ),
  reels9x16(
    label: '9:16',
    platformHint: 'Reels / TikTok / Shorts',
    resolutionHint: '1080×1920',
    ratio: 9 / 16,
    icon: Icons.smartphone_rounded,
  ),
  square1x1(
    label: '1:1',
    platformHint: 'Пост / Telegram',
    resolutionHint: '1080×1080',
    ratio: 1.0,
    icon: Icons.crop_square_rounded,
  );

  const AspectRatioPreset({
    required this.label,
    required this.platformHint,
    required this.resolutionHint,
    required this.ratio,
    required this.icon,
  });

  final String label;
  final String platformHint;
  final String resolutionHint;
  final double ratio;
  final IconData icon;
}

enum ExportQualityPreset {
  draft480p('Draft 480p', 'Быстрое превью'),
  hd720p('HD 720p', 'Баланс скорости'),
  fhd1080p('Full HD 1080p', 'Финальный экспорт'),
  gif('GIF', 'Лёгкая петля'),
  lastFramePng('PNG кадра', 'Последний кадр');

  const ExportQualityPreset(this.label, this.hint);

  final String label;
  final String hint;
}

enum VoiceMode {
  aiTts('AI-диктор (TTS)'),
  micRecording('Микрофон');

  const VoiceMode(this.label);

  final String label;
}

class TtsVoiceOption {
  const TtsVoiceOption({
    required this.id,
    required this.displayName,
    required this.provider,
    required this.langCode,
    required this.langBadge,
    required this.genderLabel,
    required this.defaultStyle,
  });

  final String id;
  final String displayName;
  final String provider;
  final String langCode;
  final String langBadge;
  final String genderLabel;
  final String defaultStyle;
}

const List<TtsVoiceOption> kDefaultTtsVoices = [
  TtsVoiceOption(
    id: 'ru-RU-DmitryNeural',
    displayName: 'Дмитрий',
    provider: 'Edge-TTS',
    langCode: 'ru-RU',
    langBadge: 'RU',
    genderLabel: 'Муж.',
    defaultStyle: 'Увлеченная (3b1b)',
  ),
  TtsVoiceOption(
    id: 'ru-RU-SvetlanaNeural',
    displayName: 'Светлана',
    provider: 'Edge-TTS',
    langCode: 'ru-RU',
    langBadge: 'RU',
    genderLabel: 'Жен.',
    defaultStyle: 'Нейтральная',
  ),
  TtsVoiceOption(
    id: 'silero-ru-aidar',
    displayName: 'Айдар',
    provider: 'Silero RU',
    langCode: 'ru-RU',
    langBadge: 'RU',
    genderLabel: 'Муж.',
    defaultStyle: 'Академическая',
  ),
  TtsVoiceOption(
    id: 'en-US-BrianMultilingualNeural',
    displayName: 'Brian',
    provider: 'ElevenLabs / Edge-TTS',
    langCode: 'en-US',
    langBadge: 'EN',
    genderLabel: 'Муж.',
    defaultStyle: 'Увлеченная (3b1b)',
  ),
  TtsVoiceOption(
    id: 'ky-KG-NurlanNeural',
    displayName: 'Нурлан',
    provider: 'Edge-TTS',
    langCode: 'ky-KG',
    langBadge: 'KY',
    genderLabel: 'Муж.',
    defaultStyle: 'Нейтральная',
  ),
  TtsVoiceOption(
    id: 'tr-TR-AhmetNeural',
    displayName: 'Ahmet',
    provider: 'Edge-TTS',
    langCode: 'tr-TR',
    langBadge: 'TR',
    genderLabel: 'Муж.',
    defaultStyle: 'Нейтральная',
  ),
];

const List<String> kIntonationStyles = [
  'Нейтральная',
  'Увлеченная (3b1b)',
  'Академическая',
];

const List<String> kBgmTracks = [
  'Без музыки',
  '3b1b Ambient Piano',
  'Deep Math Lo-Fi',
];

const List<String> kAvailableSfx = [
  'Появление формулы',
  'Клик / акцент',
  'Свуш трансформации',
];

class ManimColorChoice {
  const ManimColorChoice({
    required this.token,
    required this.label,
    required this.color,
  });

  final String token;
  final String label;
  final Color color;
}

const List<ManimColorChoice> kManimColorChoices = [
  ManimColorChoice(token: 'BLUE', label: 'BLUE', color: ManimPalette.cyan),
  ManimColorChoice(token: 'YELLOW', label: 'YELLOW', color: ManimPalette.gold),
  ManimColorChoice(token: 'GREEN', label: 'GREEN', color: ManimPalette.emerald),
  ManimColorChoice(token: 'RED', label: 'RED', color: ManimPalette.coral),
  ManimColorChoice(token: '"#58C4DD"', label: '#58C4DD', color: ManimPalette.cyan),
  ManimColorChoice(token: '"#F7D046"', label: '#F7D046', color: ManimPalette.gold),
  ManimColorChoice(token: '"#83C167"', label: '#83C167', color: ManimPalette.emerald),
  ManimColorChoice(token: '"#FF6B6B"', label: '#FF6B6B', color: ManimPalette.coral),
];

class VoiceoverSegment {
  const VoiceoverSegment({
    required this.id,
    required this.order,
    required this.text,
    required this.literalStart,
    required this.literalEnd,
    this.isRecording = false,
    this.hasRecordedMic = false,
    this.durationSec = 3.2,
    this.waveformPeaks = const [0.22, 0.48, 0.72, 0.56, 0.84, 0.38, 0.62, 0.28],
  });

  final String id;
  final int order;
  final String text;
  final int literalStart;
  final int literalEnd;
  final bool isRecording;
  final bool hasRecordedMic;
  final double durationSec;
  final List<double> waveformPeaks;

  VoiceoverSegment copyWith({
    String? id,
    int? order,
    String? text,
    int? literalStart,
    int? literalEnd,
    bool? isRecording,
    bool? hasRecordedMic,
    double? durationSec,
    List<double>? waveformPeaks,
  }) {
    return VoiceoverSegment(
      id: id ?? this.id,
      order: order ?? this.order,
      text: text ?? this.text,
      literalStart: literalStart ?? this.literalStart,
      literalEnd: literalEnd ?? this.literalEnd,
      isRecording: isRecording ?? this.isRecording,
      hasRecordedMic: hasRecordedMic ?? this.hasRecordedMic,
      durationSec: durationSec ?? this.durationSec,
      waveformPeaks: waveformPeaks ?? this.waveformPeaks,
    );
  }
}

enum TweakerParamKind { numeric, runTime, color }

class VisualTweakerParam {
  const VisualTweakerParam({
    required this.id,
    required this.name,
    required this.kind,
    required this.startIndex,
    required this.endIndex,
    this.numValue,
    this.minValue = 0.2,
    this.maxValue = 10.0,
    this.colorToken,
    this.colorValue,
  });

  final String id;
  final String name;
  final TweakerParamKind kind;
  final int startIndex;
  final int endIndex;
  final double? numValue;
  final double minValue;
  final double maxValue;
  final String? colorToken;
  final Color? colorValue;
}

enum RenderStage {
  idle('Готов к рендеру'),
  validatingAst('AST-проверка безопасности'),
  preparingAudio('Подготовка озвучки (TTS / loudnorm)'),
  renderingManim('Рендер Manim CE (sandbox)'),
  mixingFfmpeg('Микширование FFmpeg + SRT'),
  completed('Готово (MP4 + AAC)'),
  error('Ошибка компиляции');

  const RenderStage(this.label);

  final String label;

  bool get isBusy =>
      this == RenderStage.validatingAst ||
      this == RenderStage.preparingAudio ||
      this == RenderStage.renderingManim ||
      this == RenderStage.mixingFfmpeg;
}

class PlaygroundState {
  const PlaygroundState({
    required this.sceneFileName,
    required this.code,
    required this.segments,
    required this.tweakerParams,
    required this.voiceMode,
    required this.selectedVoiceId,
    required this.speechRate,
    required this.intonation,
    required this.bgmTrack,
    required this.autoDucking,
    required this.selectedSfx,
    required this.burnInSubtitles,
    required this.aspectPreset,
    required this.qualityPreset,
    required this.isPlayerCollapsed,
    required this.isPlaying,
    required this.isLooping,
    required this.isMuted,
    required this.scrubProgress,
    required this.showLogs,
    required this.renderStage,
    required this.renderProgress,
    required this.isCacheHit,
    required this.logs,
    this.errorMessage,
  });

  final String sceneFileName;
  final String code;
  final List<VoiceoverSegment> segments;
  final List<VisualTweakerParam> tweakerParams;
  final VoiceMode voiceMode;
  final String selectedVoiceId;
  final double speechRate;
  final String intonation;
  final String bgmTrack;
  final bool autoDucking;
  final Set<String> selectedSfx;
  final bool burnInSubtitles;
  final AspectRatioPreset aspectPreset;
  final ExportQualityPreset qualityPreset;
  final bool isPlayerCollapsed;
  final bool isPlaying;
  final bool isLooping;
  final bool isMuted;
  final double scrubProgress;
  final bool showLogs;
  final RenderStage renderStage;
  final double renderProgress;
  final bool isCacheHit;
  final List<String> logs;
  final String? errorMessage;

  TtsVoiceOption get selectedVoice {
    return kDefaultTtsVoices.firstWhere(
      (voice) => voice.id == selectedVoiceId,
      orElse: () => kDefaultTtsVoices.first,
    );
  }

  double get totalEstimatedDuration {
    if (segments.isEmpty) return 4.0;
    final raw = segments.fold<double>(0.0, (sum, seg) => sum + seg.durationSec);
    return (raw / speechRate).clamp(1.0, 120.0);
  }

  String? get activeSubtitleText {
    if (segments.isEmpty) return null;
    final index = (scrubProgress * segments.length)
        .floor()
        .clamp(0, segments.length - 1);
    return segments[index].text;
  }

  PlaygroundState copyWith({
    String? sceneFileName,
    String? code,
    List<VoiceoverSegment>? segments,
    List<VisualTweakerParam>? tweakerParams,
    VoiceMode? voiceMode,
    String? selectedVoiceId,
    double? speechRate,
    String? intonation,
    String? bgmTrack,
    bool? autoDucking,
    Set<String>? selectedSfx,
    bool? burnInSubtitles,
    AspectRatioPreset? aspectPreset,
    ExportQualityPreset? qualityPreset,
    bool? isPlayerCollapsed,
    bool? isPlaying,
    bool? isLooping,
    bool? isMuted,
    double? scrubProgress,
    bool? showLogs,
    RenderStage? renderStage,
    double? renderProgress,
    bool? isCacheHit,
    List<String>? logs,
    String? errorMessage,
    bool clearError = false,
  }) {
    return PlaygroundState(
      sceneFileName: sceneFileName ?? this.sceneFileName,
      code: code ?? this.code,
      segments: segments ?? this.segments,
      tweakerParams: tweakerParams ?? this.tweakerParams,
      voiceMode: voiceMode ?? this.voiceMode,
      selectedVoiceId: selectedVoiceId ?? this.selectedVoiceId,
      speechRate: speechRate ?? this.speechRate,
      intonation: intonation ?? this.intonation,
      bgmTrack: bgmTrack ?? this.bgmTrack,
      autoDucking: autoDucking ?? this.autoDucking,
      selectedSfx: selectedSfx ?? this.selectedSfx,
      burnInSubtitles: burnInSubtitles ?? this.burnInSubtitles,
      aspectPreset: aspectPreset ?? this.aspectPreset,
      qualityPreset: qualityPreset ?? this.qualityPreset,
      isPlayerCollapsed: isPlayerCollapsed ?? this.isPlayerCollapsed,
      isPlaying: isPlaying ?? this.isPlaying,
      isLooping: isLooping ?? this.isLooping,
      isMuted: isMuted ?? this.isMuted,
      scrubProgress: scrubProgress ?? this.scrubProgress,
      showLogs: showLogs ?? this.showLogs,
      renderStage: renderStage ?? this.renderStage,
      renderProgress: renderProgress ?? this.renderProgress,
      isCacheHit: isCacheHit ?? this.isCacheHit,
      logs: logs ?? this.logs,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
