import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// Note: On Flutter <3.47, replace package:material_ui/material_ui.dart with package:flutter/material.dart.
import 'package:material_ui/material_ui.dart';

import '../../../../core/i18n/app_strings.dart';
import '../../../../core/theme/manim_theme.dart';
import '../../domain/playground_models.dart';
import '../providers/playground_notifier.dart';
import '../widgets/manim_code_editor.dart';

/// Core Pocket Playground screen:
/// - Upper 35-40%: collapsible preview player with frame scrubbing, audio track, and logs.
/// - Lower 60-65%: 3 tabs ("Код", "Озвучка", "Параметры").
/// - Bottom Thumb Zone: AI Copilot trigger + primary Cloud Render CTA.
class PocketPlaygroundScreen extends ConsumerStatefulWidget {
  const PocketPlaygroundScreen({super.key});

  @override
  ConsumerState<PocketPlaygroundScreen> createState() =>
      _PocketPlaygroundScreenState();
}

class _PocketPlaygroundScreenState
    extends ConsumerState<PocketPlaygroundScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late final ManimSyntaxTextController _codeController;
  late final FocusNode _codeFocusNode;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    final initialCode = ref.read(playgroundProvider).code;
    _codeController = ManimSyntaxTextController(text: initialCode);
    _codeFocusNode = FocusNode();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _codeController.dispose();
    _codeFocusNode.dispose();
    super.dispose();
  }

  void _syncCodeController(String latestCode) {
    if (_codeController.text == latestCode) return;
    final previousOffset = _codeController.selection.baseOffset;
    final safeOffset = previousOffset.clamp(0, latestCode.length);
    _codeController.value = TextEditingValue(
      text: latestCode,
      selection: TextSelection.collapsed(offset: safeOffset),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(playgroundProvider);
    final notifier = ref.read(playgroundProvider.notifier);
    final strings = AppStrings.of(ref.watch(localeProvider));

    ref.listen<String>(
      playgroundProvider.select((s) => s.code),
      (_, nextCode) => _syncCodeController(nextCode),
    );

    final screenHeight = MediaQuery.sizeOf(context).height;
    final expandedPlayerHeight = (screenHeight * 0.34).clamp(185.0, 290.0);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 12,
        title: Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: state.renderStage == RenderStage.error
                    ? ManimPalette.coral
                    : ManimPalette.emerald,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                state.sceneFileName,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: ManimPalette.cyan.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: ManimPalette.cyan.withValues(alpha: 0.35),
                ),
              ),
              child: Text(
                state.aspectPreset.label,
                style: const TextStyle(
                  color: ManimPalette.cyan,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: state.isPlayerCollapsed
                ? 'Развернуть плеер'
                : 'Свернуть плеер',
            onPressed: notifier.togglePlayerCollapsed,
            icon: Icon(
              state.isPlayerCollapsed
                  ? Icons.expand_more_rounded
                  : Icons.expand_less_rounded,
            ),
          ),
          IconButton(
            tooltip: 'Экспорт и Share',
            onPressed: () => _openExportSheet(context, state),
            icon: const Icon(Icons.ios_share_rounded),
          ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: ManimPalette.border),
        ),
      ),
      body: Column(
        children: [
          // Upper 35-40% collapsible video & audio preview player
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            height: state.isPlayerCollapsed ? 52 : expandedPlayerHeight,
            decoration: const BoxDecoration(
              color: ManimPalette.bgCard,
              border: Border(bottom: BorderSide(color: ManimPalette.border)),
            ),
            child: state.isPlayerCollapsed
                ? _CollapsedMiniPlayer(state: state, notifier: notifier)
                : _ExpandedPreviewPlayer(state: state, notifier: notifier),
          ),

          if (state.errorMessage != null)
            _InlineAstErrorBanner(
              key: const Key('ast_error_banner'),
              message: state.errorMessage!,
              onFixTap: notifier.fixTracebackWithAi,
            ),

          // Workspace tabs (Lower 60-65%)
          Container(
            color: ManimPalette.bgCard,
            child: TabBar(
              controller: _tabController,
              indicatorColor: ManimPalette.cyan,
              indicatorWeight: 2.5,
              labelColor: ManimPalette.cyan,
              unselectedLabelColor: ManimPalette.textMuted,
              labelPadding: const EdgeInsets.symmetric(horizontal: 6),
              labelStyle: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
              tabs: [
                Tab(
                  height: 42,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.code_rounded, size: 16),
                        const SizedBox(width: 4),
                        Text(strings.tabCode),
                      ],
                    ),
                  ),
                ),
                Tab(
                  height: 42,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.graphic_eq_rounded, size: 16),
                        const SizedBox(width: 4),
                        Text(strings.tabVoice),
                      ],
                    ),
                  ),
                ),
                Tab(
                  height: 42,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.tune_rounded, size: 16),
                        const SizedBox(width: 4),
                        Text(strings.tabParams),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: ManimPalette.border),

          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                ManimCodeEditor(
                  controller: _codeController,
                  focusNode: _codeFocusNode,
                  onChanged: notifier.updateCode,
                ),
                _VoiceoverTab(
                  state: state,
                  notifier: notifier,
                  onOpenStudioSheet: () => _openVoiceoverStudioSheet(context),
                ),
                _VisualParamsTab(state: state, notifier: notifier),
              ],
            ),
          ),

          // Thumb-Zone Bottom Action Bar
          _BottomRenderActionBar(
            state: state,
            copilotLabel: strings.copilotLabel,
            renderLabel: strings.renderCta(state.aspectPreset.label),
            onCopilotTap: () => _openCopilotSheet(context),
            onRenderTap: notifier.startCloudRender,
          ),
        ],
      ),
    );
  }

  void _openVoiceoverStudioSheet(BuildContext context) {
    HapticFeedback.selectionClick();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _VoiceoverStudioModalSheet(),
    );
  }

  void _openCopilotSheet(BuildContext context) {
    HapticFeedback.selectionClick();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _AiCopilotModalSheet(),
    );
  }

  void _openExportSheet(BuildContext context, PlaygroundState state) {
    HapticFeedback.selectionClick();
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: ManimPalette.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Экспорт и Share',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              '${state.aspectPreset.label} • ${state.aspectPreset.platformHint} • '
              '${state.qualityPreset.label} • '
              '${state.burnInSubtitles ? "Субтитры вшиты (.srt)" : "Без субтитров"}',
              style: const TextStyle(color: ManimPalette.textMuted, fontSize: 13),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _ExportChipButton(
                  icon: Icons.copy_rounded,
                  label: 'Скопировать код',
                  color: ManimPalette.cyan,
                  onTap: () async {
                    await Clipboard.setData(ClipboardData(text: state.code));
                    if (!sheetContext.mounted) return;
                    Navigator.pop(sheetContext);
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Python-код скопирован в буфер обмена!'),
                      ),
                    );
                  },
                ),
                _ExportChipButton(
                  icon: Icons.download_rounded,
                  label: 'В галерею',
                  color: ManimPalette.emerald,
                  onTap: () {
                    Navigator.pop(sheetContext);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Оффлайн-превью готово на устройстве.'),
                      ),
                    );
                  },
                ),
                _ExportChipButton(
                  icon: Icons.send_rounded,
                  label: 'Telegram / WA',
                  color: ManimPalette.emerald,
                  onTap: () {
                    Navigator.pop(sheetContext);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Открыто системное меню Share (демо).'),
                      ),
                    );
                  },
                ),
                _ExportChipButton(
                  icon: Icons.video_call_rounded,
                  label: 'Reels / Shorts',
                  color: ManimPalette.gold,
                  onTap: () {
                    Navigator.pop(sheetContext);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Готов ролик 9:16 H.264 + AAC (демо).'),
                      ),
                    );
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CollapsedMiniPlayer extends StatelessWidget {
  const _CollapsedMiniPlayer({
    required this.state,
    required this.notifier,
  });

  final PlaygroundState state;
  final PlaygroundNotifier notifier;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(
        children: [
          IconButton(
            onPressed: notifier.togglePlayback,
            icon: Icon(
              state.isPlaying
                  ? Icons.pause_circle_filled_rounded
                  : Icons.play_circle_filled_rounded,
              color: ManimPalette.cyan,
              size: 28,
            ),
          ),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  state.renderStage.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: ManimPalette.textPrimary,
                  ),
                ),
                Text(
                  '${state.aspectPreset.label} • ${state.totalEstimatedDuration.toStringAsFixed(1)}s • '
                  '${state.voiceMode == VoiceMode.aiTts ? state.selectedVoice.displayName : "Микрофон"}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: ManimPalette.textMuted,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: notifier.togglePlayerCollapsed,
            icon: const Icon(Icons.unfold_more_rounded, size: 20),
          ),
        ],
      ),
    );
  }
}

class _ExpandedPreviewPlayer extends StatelessWidget {
  const _ExpandedPreviewPlayer({
    required this.state,
    required this.notifier,
  });

  final PlaygroundState state;
  final PlaygroundNotifier notifier;

  @override
  Widget build(BuildContext context) {
    final currentTime = state.scrubProgress * state.totalEstimatedDuration;
    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (state.showLogs)
                  _RenderLogsConsole(logs: state.logs)
                else
                  Center(
                    child: AspectRatio(
                      aspectRatio: state.aspectPreset.ratio,
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFF070A0F),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: ManimPalette.cyan.withValues(alpha: 0.45),
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            CustomPaint(
                              painter: _ManimPreviewPainter(
                                progress: state.scrubProgress,
                                isPlaying: state.isPlaying,
                                code: state.code,
                                tweakerParams: state.tweakerParams,
                              ),
                            ),
                            if (state.burnInSubtitles &&
                                state.activeSubtitleText != null)
                              Align(
                                alignment: Alignment.bottomCenter,
                                child: Container(
                                  margin: const EdgeInsets.all(6),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.72),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    state.activeSubtitleText!,
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: ManimPalette.gold,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),

                // Top-left cache / stage badge
                Positioned(
                  top: 0,
                  left: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: ManimPalette.bgElevated.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: ManimPalette.border),
                    ),
                    child: Text(
                      state.renderStage.isBusy
                          ? '${(state.renderProgress * 100).round()}% • ${state.renderStage.label}'
                          : (state.isCacheHit
                              ? 'SHA-256 CACHE'
                              : state.qualityPreset.label),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: state.renderStage.isBusy
                            ? ManimPalette.gold
                            : (state.isCacheHit
                                ? ManimPalette.emerald
                                : ManimPalette.cyan),
                      ),
                    ),
                  ),
                ),

                // Top-right audio & voice indicator
                Positioned(
                  top: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: ManimPalette.bgElevated.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: ManimPalette.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          state.voiceMode == VoiceMode.aiTts
                              ? Icons.record_voice_over_rounded
                              : Icons.mic_rounded,
                          size: 11,
                          color: ManimPalette.emerald,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          state.voiceMode == VoiceMode.aiTts
                              ? state.selectedVoice.langBadge
                              : 'MIC',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: ManimPalette.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        if (state.renderStage.isBusy)
          LinearProgressIndicator(
            value: state.renderProgress,
            minHeight: 2.5,
            backgroundColor: ManimPalette.border,
            color: ManimPalette.emerald,
          ),

        // Transport bar: Play/Pause, Scrubbing Slider, Loop, Mute, Logs
        SizedBox(
          height: 40,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              children: [
                IconButton(
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  onPressed: notifier.togglePlayback,
                  icon: Icon(
                    state.isPlaying
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    color: ManimPalette.cyan,
                    size: 22,
                  ),
                ),
                Text(
                  '${currentTime.toStringAsFixed(1)}s',
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10.5,
                    color: ManimPalette.textMuted,
                  ),
                ),
                Expanded(
                  child: Slider(
                    value: state.scrubProgress,
                    onChanged: notifier.setScrubProgress,
                  ),
                ),
                Text(
                  '${state.totalEstimatedDuration.toStringAsFixed(1)}s',
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10.5,
                    color: ManimPalette.textMuted,
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                  tooltip: 'Зациклить (Loop)',
                  onPressed: notifier.toggleLooping,
                  icon: Icon(
                    Icons.repeat_rounded,
                    size: 17,
                    color: state.isLooping
                        ? ManimPalette.cyan
                        : ManimPalette.textMuted,
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                  tooltip: 'Звуковая дорожка',
                  onPressed: notifier.toggleMuted,
                  icon: Icon(
                    state.isMuted
                        ? Icons.volume_off_rounded
                        : Icons.volume_up_rounded,
                    size: 17,
                    color: state.isMuted
                        ? ManimPalette.coral
                        : ManimPalette.textPrimary,
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                  tooltip: 'Логи рендера',
                  onPressed: notifier.toggleLogs,
                  icon: Icon(
                    Icons.terminal_rounded,
                    size: 17,
                    color: state.showLogs
                        ? ManimPalette.gold
                        : ManimPalette.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _RenderLogsConsole extends StatelessWidget {
  const _RenderLogsConsole({required this.logs});

  final List<String> logs;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 26, 10, 8),
      decoration: BoxDecoration(
        color: ManimPalette.bgDeep,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: ManimPalette.border),
      ),
      child: ListView.builder(
        itemCount: logs.length,
        itemBuilder: (context, index) => Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(
            logs[index],
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 11,
              color: ManimPalette.emerald,
            ),
          ),
        ),
      ),
    );
  }
}

class _ManimPreviewPainter extends CustomPainter {
  _ManimPreviewPainter({
    required this.progress,
    required this.isPlaying,
    required this.code,
    required this.tweakerParams,
  });

  final double progress;
  final bool isPlaying;
  final String code;
  final List<VisualTweakerParam> tweakerParams;

  double _paramNumber(String name, double fallback) {
    for (final p in tweakerParams) {
      if (p.name == name && p.numValue != null) return p.numValue!;
    }
    return fallback;
  }

  Color _primaryShapeColor() {
    for (final p in tweakerParams) {
      if (p.kind == TweakerParamKind.color && p.colorValue != null) {
        return p.colorValue!;
      }
    }
    return ManimPalette.cyan;
  }

  String? _extractFormulaText() {
    final match = RegExp(r'MathTex\(\s*r?"([^"]+)"').firstMatch(code);
    if (match == null) return null;
    return match
        .group(1)!
        .replaceAll('^2', '²')
        .replaceAll('^3', '³')
        .replaceAll(r'\log', 'log')
        .replaceAll(r'\sin', 'sin')
        .replaceAll(r'\cos', 'cos')
        .replaceAll(r'\frac', '');
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.44);
    final baseR = math.min(size.width, size.height) * 0.28;
    final radiusFactor = (_paramNumber('radius', 1.8) / 1.8).clamp(0.45, 1.35);
    final strokeW = (_paramNumber('stroke_width', 4.0) * 0.65).clamp(1.4, 5.2);
    final fontSizeParam = _paramNumber('font_size', 52.0);
    final shapeColor = _primaryShapeColor();
    final drawProgress = (progress * 1.45).clamp(0.15, 1.0);

    // Subtle Manim coordinate grid
    final gridPaint = Paint()
      ..color = ManimPalette.cyan.withValues(alpha: 0.12)
      ..strokeWidth = 0.8;
    const step = 22.0;
    for (var x = center.dx % step; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (var y = center.dy % step; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final hasAxes = code.contains('Axes(');
    final hasSine = code.contains('sin(');
    final hasSquareGroup = code.contains('VGroup(') && code.contains('Square(');
    final hasPolygon = code.contains('Polygon(');
    final hasCircle = code.contains('Circle(');

    if (hasAxes) {
      final axisPaint = Paint()
        ..color = ManimPalette.textMuted.withValues(alpha: 0.8)
        ..strokeWidth = 1.4;
      final w = size.width * 0.78;
      final h = size.height * 0.52;
      final left = center.dx - w / 2;
      final right = center.dx + w / 2;
      final top = center.dy - h / 2;
      final bottom = center.dy + h / 2;
      final ox = hasSine ? left + 8 : center.dx;
      final oy = hasSine ? center.dy : bottom - 8;
      canvas.drawLine(Offset(left, oy), Offset(right, oy), axisPaint);
      canvas.drawLine(Offset(ox, top), Offset(ox, bottom), axisPaint);

      final curvePaint = Paint()
        ..color = shapeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW
        ..strokeCap = StrokeCap.round;
      final path = Path();
      const samples = 48;
      final maxSamples = (samples * drawProgress).round().clamp(2, samples);
      for (var i = 0; i <= maxSamples; i++) {
        final t = i / samples;
        final x = left + 8 + t * (w - 16);
        final y = hasSine
            ? oy - math.sin(t * math.pi * 2) * (h * 0.36)
            : oy - math.pow((t - 0.5) * 2, 2) * (h * 0.76);
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, curvePaint);
    } else if (hasSquareGroup) {
      final boxSize = math.min(size.width / 7.2, baseR * 0.7);
      final totalW = boxSize * 5 + 16;
      final startX = center.dx - totalW / 2;
      final activeIndex = (progress * 5).floor().clamp(0, 4);
      for (var i = 0; i < 5; i++) {
        final rect = Rect.fromLTWH(
          startX + i * (boxSize + 4),
          center.dy - boxSize / 2,
          boxSize,
          boxSize,
        );
        final isActive = i == activeIndex;
        final p = Paint()
          ..color = isActive ? ManimPalette.gold : shapeColor
          ..style = isActive ? PaintingStyle.fill : PaintingStyle.stroke
          ..strokeWidth = isActive ? 2.5 : 1.6;
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(4)),
          p,
        );
      }
    } else {
      if (hasCircle || !hasPolygon) {
        final r = baseR * radiusFactor;
        final circlePaint = Paint()
          ..color = shapeColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeW
          ..strokeCap = StrokeCap.round;
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: r),
          -math.pi / 2,
          math.pi * 2 * drawProgress,
          false,
          circlePaint,
        );
      }
      if (hasPolygon || code.contains('Pythagoras')) {
        final r = baseR * 0.85;
        final triPaint = Paint()
          ..color = ManimPalette.emerald.withValues(alpha: 0.9)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.8, strokeW * 0.8);
        final p1 = Offset(center.dx - r * 0.75, center.dy + r * 0.5);
        final p2 = Offset(center.dx + r * 0.75, center.dy + r * 0.5);
        final p3 = Offset(center.dx - r * 0.75, center.dy - r * 0.55);
        final path = Path()
          ..moveTo(p1.dx, p1.dy)
          ..lineTo(p2.dx, p2.dy)
          ..lineTo(p3.dx, p3.dy)
          ..close();
        canvas.drawPath(path, triPaint);
      }
    }

    final formula = _extractFormulaText();
    if (formula != null) {
      final alpha = ((progress - 0.05) * 1.4).clamp(0.25, 1.0);
      final textSize = (baseR * 0.36 * (fontSizeParam / 52.0)).clamp(10.0, 22.0);
      final textPainter = TextPainter(
        text: TextSpan(
          text: formula,
          style: TextStyle(
            color: ManimPalette.gold.withValues(alpha: alpha),
            fontSize: textSize,
            fontWeight: FontWeight.w700,
            fontFamily: 'serif',
            fontStyle: FontStyle.italic,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      textPainter.paint(
        canvas,
        Offset(
          center.dx - textPainter.width / 2,
          hasSquareGroup
              ? center.dy - baseR * 0.85
              : center.dy - textPainter.height / 2,
        ),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ManimPreviewPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.isPlaying != isPlaying ||
        oldDelegate.code != code ||
        oldDelegate.tweakerParams != tweakerParams;
  }
}

/// Tab 2: Voiceover Studio (TTS voice selector + Mic waveform recording + BGM/Ducking/SRT).
class _VoiceoverTab extends StatelessWidget {
  const _VoiceoverTab({
    required this.state,
    required this.notifier,
    required this.onOpenStudioSheet,
  });

  final PlaygroundState state;
  final PlaygroundNotifier notifier;
  final VoidCallback onOpenStudioSheet;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 20),
      children: [
        // Voice mode switch: AI TTS vs Microphone
        SegmentedButton<VoiceMode>(
          segments: const [
            ButtonSegment<VoiceMode>(
              value: VoiceMode.aiTts,
              icon: Icon(Icons.auto_awesome_rounded, size: 16),
              label: Text('AI-диктор TTS'),
            ),
            ButtonSegment<VoiceMode>(
              value: VoiceMode.micRecording,
              icon: Icon(Icons.mic_rounded, size: 16),
              label: Text('Микрофон'),
            ),
          ],
          selected: {state.voiceMode},
          onSelectionChanged: (selected) => notifier.setVoiceMode(selected.first),
          style: ButtonStyle(
            visualDensity: VisualDensity.compact,
            backgroundColor: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.selected)) {
                return state.voiceMode == VoiceMode.micRecording
                    ? ManimPalette.coral.withValues(alpha: 0.22)
                    : ManimPalette.emerald.withValues(alpha: 0.20);
              }
              return ManimPalette.bgCard;
            }),
            foregroundColor: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.selected)) {
                return state.voiceMode == VoiceMode.micRecording
                    ? ManimPalette.coral
                    : ManimPalette.emerald;
              }
              return ManimPalette.textMuted;
            }),
          ),
        ),
        const SizedBox(height: 12),

        // Scene replicas header
        Row(
          children: [
            const Text(
              'Реплики сцены (manim-voiceover)',
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: notifier.addVoiceoverSegment,
              icon: const Icon(Icons.add_rounded, size: 16),
              label: const Text('Реплика'),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                foregroundColor: ManimPalette.emerald,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),

        for (final seg in state.segments)
          _VoiceoverSegmentCard(
            key: ValueKey('voice_seg_${seg.id}'),
            segment: seg,
            onTextChanged: (value) => notifier.updateSegmentText(seg.id, value),
            onToggleRecord: () => notifier.toggleMicRecording(seg.id),
          ),

        const SizedBox(height: 12),

        if (state.voiceMode == VoiceMode.aiTts) ...[
          _SectionCard(
            title: 'Выбор AI-голоса (TTS)',
            accent: ManimPalette.cyan,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final voice in kDefaultTtsVoices)
                      ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        selected: state.selectedVoiceId == voice.id,
                        label: Text(
                          '${voice.langBadge} • ${voice.displayName} (${voice.provider})',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        selectedColor: ManimPalette.cyan.withValues(alpha: 0.22),
                        side: BorderSide(
                          color: state.selectedVoiceId == voice.id
                              ? ManimPalette.cyan
                              : ManimPalette.border,
                        ),
                        onSelected: (_) => notifier.selectTtsVoice(voice.id),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Text(
                      'Скорость речи',
                      style: TextStyle(fontSize: 12, color: ManimPalette.textMuted),
                    ),
                    const Spacer(),
                    Text(
                      '${state.speechRate.toStringAsFixed(2)}x',
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                        color: ManimPalette.cyan,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                Slider(
                  min: 0.8,
                  max: 1.5,
                  divisions: 14,
                  value: state.speechRate,
                  onChanged: notifier.setSpeechRate,
                ),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final style in kIntonationStyles)
                      ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        selected: state.intonation == style,
                        label: Text(style, style: const TextStyle(fontSize: 11)),
                        onSelected: (_) => notifier.setIntonation(style),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],

        // Audio mixer card (BGM, auto-ducking, SFX, subtitles)
        _SectionCard(
          title: 'Аудио-микшер и субтитры (FFmpeg)',
          accent: ManimPalette.emerald,
          trailing: TextButton(
            onPressed: onOpenStudioSheet,
            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
            child: const Text('Студия'),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final track in kBgmTracks)
                    ChoiceChip(
                      visualDensity: VisualDensity.compact,
                      selected: state.bgmTrack == track,
                      label: Text(track, style: const TextStyle(fontSize: 11.5)),
                      onSelected: (_) => notifier.setBgmTrack(track),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text(
                  'Auto-Ducking музыки во время речи',
                  style: TextStyle(fontSize: 12.5),
                ),
                subtitle: const Text(
                  'FFmpeg sidechaincompress (-18 dB при голосе)',
                  style: TextStyle(fontSize: 11, color: ManimPalette.textMuted),
                ),
                value: state.autoDucking,
                activeThumbColor: ManimPalette.emerald,
                onChanged: notifier.toggleAutoDucking,
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text(
                  'Вшитые субтитры (.SRT → Reels/Shorts)',
                  style: TextStyle(fontSize: 12.5),
                ),
                value: state.burnInSubtitles,
                activeThumbColor: ManimPalette.gold,
                onChanged: notifier.toggleBurnInSubtitles,
              ),
              const SizedBox(height: 4),
              const Text(
                'SFX эффекты:',
                style: TextStyle(fontSize: 11.5, color: ManimPalette.textMuted),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final sfx in kAvailableSfx)
                    FilterChip(
                      visualDensity: VisualDensity.compact,
                      selected: state.selectedSfx.contains(sfx),
                      label: Text(sfx, style: const TextStyle(fontSize: 11)),
                      onSelected: (_) => notifier.toggleSfx(sfx),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _VoiceoverSegmentCard extends StatelessWidget {
  const _VoiceoverSegmentCard({
    super.key,
    required this.segment,
    required this.onTextChanged,
    required this.onToggleRecord,
  });

  final VoiceoverSegment segment;
  final ValueChanged<String> onTextChanged;
  final VoidCallback onToggleRecord;

  @override
  Widget build(BuildContext context) {
    final borderColor = segment.isRecording
        ? ManimPalette.coral
        : (segment.hasRecordedMic
            ? ManimPalette.emerald.withValues(alpha: 0.6)
            : ManimPalette.border);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: ManimPalette.bgCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor, width: segment.isRecording ? 1.5 : 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: ManimPalette.emerald.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'Сцена #${segment.order} • ${segment.durationSec.toStringAsFixed(1)}s',
                  style: const TextStyle(
                    fontSize: 11,
                    color: ManimPalette.emerald,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (segment.hasRecordedMic) ...[
                const SizedBox(width: 6),
                const Text(
                  'loudnorm',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: ManimPalette.cyan,
                    fontFamily: 'monospace',
                  ),
                ),
              ],
              const Spacer(),
              FilledButton.icon(
                onPressed: onToggleRecord,
                style: FilledButton.styleFrom(
                  backgroundColor: segment.isRecording
                      ? ManimPalette.coral
                      : ManimPalette.coral.withValues(alpha: 0.18),
                  foregroundColor: segment.isRecording
                      ? Colors.white
                      : ManimPalette.coral,
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                icon: Icon(
                  segment.isRecording ? Icons.stop_rounded : Icons.mic_rounded,
                  size: 16,
                ),
                label: Text(
                  segment.isRecording ? 'Стоп' : 'Запись',
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextFormField(
            initialValue: segment.text,
            onChanged: onTextChanged,
            maxLines: 2,
            style: const TextStyle(fontSize: 12.5, color: ManimPalette.textPrimary),
            decoration: const InputDecoration(
              hintText: 'Текст диктора (синхронизируется с with self.voiceover)',
              isDense: true,
            ),
          ),
          const SizedBox(height: 8),
          _WaveformBars(
            peaks: segment.waveformPeaks,
            activeColor:
                segment.isRecording ? ManimPalette.coral : ManimPalette.emerald,
          ),
        ],
      ),
    );
  }
}

class _WaveformBars extends StatelessWidget {
  const _WaveformBars({required this.peaks, required this.activeColor});

  final List<double> peaks;
  final Color activeColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 22,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final peak in peaks)
            Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 2),
                height: (peak * 20).clamp(4.0, 20.0),
                decoration: BoxDecoration(
                  color: activeColor.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Tab 3: Visual Tweaker (sliders & color picker mutating Python code) + format presets.
class _VisualParamsTab extends StatelessWidget {
  const _VisualParamsTab({required this.state, required this.notifier});

  final PlaygroundState state;
  final PlaygroundNotifier notifier;

  @override
  Widget build(BuildContext context) {
    final numericParams = state.tweakerParams
        .where((p) => p.kind != TweakerParamKind.color)
        .toList();
    final colorParams = state.tweakerParams
        .where((p) => p.kind == TweakerParamKind.color)
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 20),
      children: [
        _SectionCard(
          title: 'Visual Tweaker (парсится из кода)',
          accent: ManimPalette.gold,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (numericParams.isEmpty && colorParams.isEmpty)
                const Text(
                  'Добавьте radius=, stroke_width=, font_size= или color= в скрипт.',
                  style: TextStyle(fontSize: 12, color: ManimPalette.textMuted),
                ),
              for (final param in numericParams) ...[
                Row(
                  children: [
                    Text(
                      param.name,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12.5,
                        color: ManimPalette.cyan,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      param.name == 'font_size'
                          ? '${(param.numValue ?? 0).round()}'
                          : (param.numValue ?? 0).toStringAsFixed(1),
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                        color: ManimPalette.gold,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                Slider(
                  min: param.minValue,
                  max: param.maxValue,
                  value: (param.numValue ?? param.minValue)
                      .clamp(param.minValue, param.maxValue),
                  onChanged: (val) => notifier.updateTweakerNumber(param.id, val),
                ),
              ],
              for (final cParam in colorParams) ...[
                const SizedBox(height: 6),
                Text(
                  '${cParam.name} = ${cParam.colorToken}',
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                    color: ManimPalette.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final choice in kManimColorChoices.take(4))
                      ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        selected: cParam.colorToken == choice.token,
                        avatar: CircleAvatar(
                          backgroundColor: choice.color,
                          radius: 7,
                        ),
                        label: Text(
                          choice.label,
                          style: const TextStyle(fontSize: 11),
                        ),
                        onSelected: (_) =>
                            notifier.updateTweakerColor(cParam.id, choice.token),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Aspect Ratio presets (16:9, 9:16, 1:1)
        _SectionCard(
          title: 'Формат видео (соцсети)',
          accent: ManimPalette.cyan,
          child: Row(
            children: [
              for (final preset in AspectRatioPreset.values) ...[
                Expanded(
                  child: _PresetTile(
                    selected: state.aspectPreset == preset,
                    icon: preset.icon,
                    title: preset.label,
                    subtitle: preset.platformHint,
                    onTap: () => notifier.setAspectPreset(preset),
                  ),
                ),
                if (preset != AspectRatioPreset.values.last)
                  const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Export Quality Presets
        _SectionCard(
          title: 'Пресеты рендера',
          accent: ManimPalette.emerald,
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final q in ExportQualityPreset.values)
                ChoiceChip(
                  visualDensity: VisualDensity.compact,
                  selected: state.qualityPreset == q,
                  label: Text(q.label, style: const TextStyle(fontSize: 11.5)),
                  selectedColor: ManimPalette.emerald.withValues(alpha: 0.2),
                  onSelected: (_) => notifier.setQualityPreset(q),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PresetTile extends StatelessWidget {
  const _PresetTile({
    required this.selected,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final bool selected;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? ManimPalette.cyan.withValues(alpha: 0.16)
              : ManimPalette.bgDeep,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? ManimPalette.cyan : ManimPalette.border,
            width: selected ? 1.4 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              size: 20,
              color: selected ? ManimPalette.cyan : ManimPalette.textMuted,
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: selected ? ManimPalette.cyan : ManimPalette.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 9.5, color: ManimPalette.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.accent,
    required this.child,
    this.trailing,
  });

  final String title;
  final Color accent;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ManimPalette.bgCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ManimPalette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 4,
                height: 14,
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: ManimPalette.textPrimary,
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _InlineAstErrorBanner extends StatelessWidget {
  const _InlineAstErrorBanner({
    super.key,
    required this.message,
    required this.onFixTap,
  });

  final String message;
  final VoidCallback onFixTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: ManimPalette.coral.withValues(alpha: 0.14),
        border: const Border(
          bottom: BorderSide(color: ManimPalette.coral, width: 0.9),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 18,
            color: ManimPalette.coral,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.5,
                color: ManimPalette.textPrimary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: onFixTap,
            style: FilledButton.styleFrom(
              backgroundColor: ManimPalette.coral,
              foregroundColor: Colors.white,
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
            child: const Text(
              '1-Tap AI Fix',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _BottomRenderActionBar extends StatelessWidget {
  const _BottomRenderActionBar({
    required this.state,
    required this.copilotLabel,
    required this.renderLabel,
    required this.onCopilotTap,
    required this.onRenderTap,
  });

  final PlaygroundState state;
  final String copilotLabel;
  final String renderLabel;
  final VoidCallback onCopilotTap;
  final VoidCallback onRenderTap;

  @override
  Widget build(BuildContext context) {
    final isBusy = state.renderStage.isBusy;
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        decoration: const BoxDecoration(
          color: ManimPalette.bgCard,
          border: Border(top: BorderSide(color: ManimPalette.border)),
        ),
        child: Row(
          children: [
            OutlinedButton.icon(
              onPressed: onCopilotTap,
              style: OutlinedButton.styleFrom(
                foregroundColor: ManimPalette.gold,
                side: BorderSide(
                  color: ManimPalette.gold.withValues(alpha: 0.45),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              ),
              icon: const Icon(Icons.auto_awesome_rounded, size: 17),
              label: Text(
                copilotLabel,
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                onPressed: isBusy ? null : onRenderTap,
                style: FilledButton.styleFrom(
                  backgroundColor: ManimPalette.cyan,
                  foregroundColor: ManimPalette.bgDeep,
                  disabledBackgroundColor:
                      ManimPalette.cyan.withValues(alpha: 0.35),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                ),
                icon: isBusy
                    ? const SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: ManimPalette.bgDeep,
                        ),
                      )
                    : const Icon(Icons.play_arrow_rounded, size: 20),
                label: Text(
                  isBusy ? state.renderStage.label : renderLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VoiceoverStudioModalSheet extends ConsumerWidget {
  const _VoiceoverStudioModalSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(playgroundProvider);
    final notifier = ref.read(playgroundProvider.notifier);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: ManimPalette.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Студия озвучки (Voiceover Studio)',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Нормализация loudnorm -16 LUFS • Auto-ducking FFmpeg • '
            '${state.segments.length} реплик (${state.totalEstimatedDuration.toStringAsFixed(1)}s)',
            style: const TextStyle(fontSize: 12, color: ManimPalette.textMuted),
          ),
          const SizedBox(height: 14),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('Автоприглушение BGM (sidechaincompress)'),
            value: state.autoDucking,
            activeThumbColor: ManimPalette.emerald,
            onChanged: notifier.toggleAutoDucking,
          ),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('Вшить субтитры (.SRT → Reels/Shorts)'),
            value: state.burnInSubtitles,
            activeThumbColor: ManimPalette.gold,
            onChanged: notifier.toggleBurnInSubtitles,
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Применить настройки студии'),
            ),
          ),
        ],
      ),
    );
  }
}

class _AiCopilotModalSheet extends ConsumerStatefulWidget {
  const _AiCopilotModalSheet();

  @override
  ConsumerState<_AiCopilotModalSheet> createState() =>
      _AiCopilotModalSheetState();
}

class _AiCopilotModalSheetState extends ConsumerState<_AiCopilotModalSheet> {
  final TextEditingController _promptController = TextEditingController(
    text: 'Объясни теорему Пифагора за 30 секунд в формате 9:16 с озвучкой',
  );

  @override
  void dispose() {
    _promptController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final notifier = ref.read(playgroundProvider.notifier);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: ManimPalette.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Row(
            children: [
              Icon(Icons.auto_awesome_rounded, color: ManimPalette.gold),
              SizedBox(width: 8),
              Text(
                'Manim Copilot Mobile',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Надиктуйте или опишите сцену — AI сгенерирует код Manim и реплики диктора.',
            style: TextStyle(fontSize: 12.5, color: ManimPalette.textMuted),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _promptController,
            maxLines: 3,
            decoration: const InputDecoration(
              hintText: 'Например: докажи производную sin(x) в формате 9:16',
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: () {
                  notifier.fixTracebackWithAi();
                  Navigator.pop(context);
                },
                icon: const Icon(Icons.build_circle_outlined, size: 17),
                label: const Text('1-Tap Fix'),
              ),
              const Spacer(),
              FilledButton.icon(
                onPressed: () {
                  notifier.applyCopilotPrompt(_promptController.text);
                  Navigator.pop(context);
                },
                style: FilledButton.styleFrom(
                  backgroundColor: ManimPalette.gold,
                  foregroundColor: ManimPalette.bgDeep,
                ),
                icon: const Icon(Icons.bolt_rounded, size: 18),
                label: const Text('Сгенерировать'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ExportChipButton extends StatelessWidget {
  const _ExportChipButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      avatar: Icon(icon, size: 17, color: color),
      label: Text(label),
      backgroundColor: color.withValues(alpha: 0.14),
      side: BorderSide(color: color.withValues(alpha: 0.4)),
      onPressed: onTap,
    );
  }
}
