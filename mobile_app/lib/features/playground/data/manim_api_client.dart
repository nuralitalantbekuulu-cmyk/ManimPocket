import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';

import '../domain/playground_models.dart';

class AstValidationException implements Exception {
  AstValidationException(this.errors);

  final List<String> errors;

  @override
  String toString() => errors.join('\n');
}

class BackendUnavailableException implements Exception {
  BackendUnavailableException(this.reason);

  final String reason;

  @override
  String toString() => 'BackendUnavailableException: $reason';
}

class ApiRenderCreated {
  const ApiRenderCreated({
    required this.jobId,
    required this.cacheKey,
    required this.cacheHit,
    required this.status,
    required this.wsUrl,
    this.videoUrl,
    this.srtUrl,
  });

  final String jobId;
  final String cacheKey;
  final bool cacheHit;
  final String status;
  final String wsUrl;
  final String? videoUrl;
  final String? srtUrl;

  factory ApiRenderCreated.fromJson(Map<String, dynamic> json) {
    return ApiRenderCreated(
      jobId: json['job_id'] as String? ?? '',
      cacheKey: json['cache_key'] as String? ?? '',
      cacheHit: json['cache_hit'] as bool? ?? false,
      status: json['status'] as String? ?? 'queued',
      wsUrl: json['ws_url'] as String? ?? '',
      videoUrl: json['video_url'] as String?,
      srtUrl: json['srt_url'] as String?,
    );
  }
}

class ApiWsEvent {
  const ApiWsEvent({
    required this.event,
    this.stage,
    this.progress = 0.0,
    this.log,
    this.videoUrl,
    this.errorMessage,
  });

  final String event;
  final String? stage;
  final double progress;
  final String? log;
  final String? videoUrl;
  final String? errorMessage;

  factory ApiWsEvent.fromJson(Map<String, dynamic> json) {
    return ApiWsEvent(
      event: json['event'] as String? ?? 'unknown',
      stage: json['stage'] as String?,
      progress: (json['progress'] as num?)?.toDouble() ?? 0.0,
      log: json['log'] as String?,
      videoUrl: json['video_url'] as String?,
      errorMessage: json['message'] as String?,
    );
  }
}

class ApiCopilotResult {
  const ApiCopilotResult({
    required this.code,
    required this.summary,
    this.sceneClass,
    this.isValid = true,
  });

  final String code;
  final String summary;
  final String? sceneClass;
  final bool isValid;
}

/// REST + WebSocket client talking to ManimPocket FastAPI backend.
class ManimApiClient {
  ManimApiClient({
    http.Client? httpClient,
    String? baseUrl,
    this.requestTimeout = const Duration(seconds: 4),
  })  : _httpClient = httpClient ?? http.Client(),
        baseUrl = baseUrl ??
            const String.fromEnvironment(
              'MANIM_API_URL',
              defaultValue: 'http://127.0.0.1:8000',
            );

  final http.Client _httpClient;
  final String baseUrl;
  final Duration requestTimeout;

  Uri _uri(String path) => Uri.parse('$baseUrl$path');

  Uri _wsUri(String wsPath) {
    final httpBase = Uri.parse(baseUrl);
    final wsScheme = httpBase.scheme == 'https' ? 'wss' : 'ws';
    final normalizedPath =
        wsPath.startsWith('/api/v1') ? wsPath : '/api/v1$wsPath';
    return httpBase.replace(scheme: wsScheme, path: normalizedPath);
  }

  Future<ApiRenderCreated> submitRender({
    required String projectId,
    required PlaygroundState state,
  }) async {
    final presetStr = switch (state.aspectPreset) {
      AspectRatioPreset.youtube16x9 => '16:9',
      AspectRatioPreset.reels9x16 => '9:16',
      AspectRatioPreset.square1x1 => '1:1',
    };
    final qualityStr = switch (state.qualityPreset) {
      ExportQualityPreset.draft480p => 'draft_480p',
      ExportQualityPreset.hd720p => 'hd_720p',
      ExportQualityPreset.fhd1080p => 'fhd_1080p',
      ExportQualityPreset.gif => 'gif',
      ExportQualityPreset.lastFramePng => 'png',
    };

    final body = jsonEncode({
      'project_id': projectId,
      'code': state.code,
      'video_preset': {
        'aspect_ratio': presetStr,
        'quality': qualityStr,
        'fps': 30,
        'format': 'mp4',
      },
      'audio_config': {
        'mode': state.voiceMode == VoiceMode.aiTts
            ? 'ai_tts'
            : 'mic_recording',
        'tts_voice_id': state.selectedVoiceId,
        'tts_provider': 'edge_tts',
        'speech_rate': state.speechRate,
        'intonation': state.intonation,
        'segments': [
          for (var i = 0; i < state.segments.length; i++)
            {'index': i, 'text': state.segments[i].text, 'audio_id': null},
        ],
        'bgm_track_id': state.bgmTrack == 'Без музыки' ? null : state.bgmTrack,
        'auto_ducking': state.autoDucking,
        'sfx_events': state.selectedSfx.toList(),
        'burn_in_subtitles': state.burnInSubtitles,
        'export_srt': true,
      },
    });

    http.Response response;
    try {
      response = await _httpClient
          .post(
            _uri('/api/v1/renders'),
            headers: const {'Content-Type': 'application/json'},
            body: body,
          )
          .timeout(requestTimeout);
    } on TimeoutException catch (e) {
      throw BackendUnavailableException('Timeout: $e');
    } catch (e) {
      throw BackendUnavailableException(e.toString());
    }

    if (response.statusCode == 200 || response.statusCode == 202) {
      final decoded = _tryDecodeMap(response.body);
      if (decoded == null) {
        throw BackendUnavailableException('Non-JSON response');
      }
      return ApiRenderCreated.fromJson(decoded);
    }

    if (response.statusCode == 400) {
      final decoded = _tryDecodeMap(response.body);
      final detail = decoded?['detail'];
      if (detail is Map<String, dynamic> &&
          detail['code'] == 'AST_VALIDATION_FAILED') {
        final errorsRaw = detail['errors'];
        final errors = errorsRaw is List
            ? errorsRaw.map((e) => e.toString()).toList()
            : <String>['AST validation failed'];
        throw AstValidationException(errors);
      }
      throw BackendUnavailableException('HTTP 400 (offline/mocked response)');
    }

    throw BackendUnavailableException('HTTP ${response.statusCode}');
  }

  Stream<ApiWsEvent> connectRenderWebSocket(String wsPath) {
    final channel = WebSocketChannel.connect(_wsUri(wsPath));
    return channel.stream.map((raw) {
      final map = _tryDecodeMap(raw.toString());
      if (map == null) {
        return const ApiWsEvent(event: 'unknown');
      }
      return ApiWsEvent.fromJson(map);
    });
  }

  Future<ApiCopilotResult> generateSceneWithCopilot({
    required String prompt,
    required String aspectRatio,
    String lang = 'ru',
  }) async {
    http.Response response;
    try {
      response = await _httpClient
          .post(
            _uri('/api/v1/copilot/generate'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'prompt': prompt,
              'aspect_ratio': aspectRatio,
              'lang': lang,
            }),
          )
          .timeout(requestTimeout);
    } catch (e) {
      throw BackendUnavailableException(e.toString());
    }

    if (response.statusCode == 200) {
      final map = _tryDecodeMap(response.body);
      if (map != null) {
        return ApiCopilotResult(
          code: map['code'] as String? ?? '',
          summary: map['explanation'] as String? ?? '',
          sceneClass: map['scene_class'] as String?,
        );
      }
    }
    throw BackendUnavailableException('HTTP ${response.statusCode}');
  }

  Future<ApiCopilotResult> fixCodeWithCopilot({
    required String code,
    required String errorMessage,
  }) async {
    http.Response response;
    try {
      response = await _httpClient
          .post(
            _uri('/api/v1/copilot/fix-error'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'code': code,
              'error_message': errorMessage,
            }),
          )
          .timeout(requestTimeout);
    } catch (e) {
      throw BackendUnavailableException(e.toString());
    }

    if (response.statusCode == 200) {
      final map = _tryDecodeMap(response.body);
      if (map != null) {
        return ApiCopilotResult(
          code: map['fixed_code'] as String? ?? code,
          summary: map['summary'] as String? ?? 'Код исправлен',
          isValid: map['is_valid'] as bool? ?? true,
        );
      }
    }
    throw BackendUnavailableException('HTTP ${response.statusCode}');
  }

  Map<String, dynamic>? _tryDecodeMap(String body) {
    if (body.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {
      return null;
    }
    return null;
  }

  void dispose() => _httpClient.close();
}

final Provider<ManimApiClient> manimApiClientProvider =
    Provider<ManimApiClient>((ref) {
  final client = ManimApiClient();
  ref.onDispose(client.dispose);
  return client;
});
