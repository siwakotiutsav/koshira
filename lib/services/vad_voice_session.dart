import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/models.dart';
import '../utils/vad_state_machine.dart';
import 'device_bridge.dart';
import 'whisper_stt_service.dart';

/// Abstraction over 16 kHz mono PCM microphone capture so tests can feed
/// deterministic synthetic PCM chunks through the full VAD + Whisper pipeline.
abstract class PcmAudioSource {
  bool get isSupported;
  Future<bool> hasPermission();
  Stream<Uint8List> startPcm16Stream({int sampleRate = 16000});
  Future<void> stop();
}

/// Native Android `AudioRecord` PCM stream (`com.koshira.app/mic_stream`) with
/// hardware Acoustic Echo Cancellation already wired in `MainActivity.kt`.
class NativeMicPcmAudioSource implements PcmAudioSource {
  static const EventChannel _micChannel =
      EventChannel('com.koshira.app/mic_stream');

  @override
  bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<bool> hasPermission() => DeviceBridge.hasMicrophonePermission();

  @override
  Stream<Uint8List> startPcm16Stream({int sampleRate = 16000}) {
    return _micChannel.receiveBroadcastStream().map((event) {
      if (event is Uint8List) return event;
      if (event is List<int>) return Uint8List.fromList(event);
      return Uint8List(0);
    });
  }

  @override
  Future<void> stop() async {}
}

class VadCaptureResult {
  final String transcript;
  final bool usedWhisper;
  final bool timedOutWithoutSpeech;
  final double noiseFloorRms;
  final double peakSpeechRms;
  final int activeSpeechMs;
  final String? error;

  const VadCaptureResult({
    this.transcript = '',
    this.usedWhisper = false,
    this.timedOutWithoutSpeech = false,
    this.noiseFloorRms = 0.01,
    this.peakSpeechRms = 0.0,
    this.activeSpeechMs = 0,
    this.error,
  });

  bool get hasTranscript => transcript.trim().isNotEmpty;
}

/// Offline VAD + 1.2s silence auto-stop + Whisper isolate capture session
/// adapted from SpanishLingo's audio pipeline for "Hey Koshira".
///
/// - Streams 16kHz PCM audio through [AutoVadController].
/// - Maintains a ~320 ms pre-roll buffer so initial syllables are never clipped.
/// - Automatically stops recording after ~1.2 seconds of silence and decodes
///   the trimmed utterance directly on [WhisperSttService]'s background isolate.
class KoshiraVadVoiceSession {
  static const int sampleRate = 16000;
  static const int _preRollMaxSamples = 5120; // 320 ms at 16 kHz

  final WhisperSttService whisper;
  final PcmAudioSource audioSource;

  StreamSubscription<Uint8List>? _sub;
  bool _cancelled = false;

  KoshiraVadVoiceSession({
    required this.whisper,
    PcmAudioSource? audioSource,
  }) : audioSource = audioSource ?? NativeMicPcmAudioSource();

  /// Captures a single spoken utterance hands-free:
  /// waits for speech onset, records until 1.2s of silence triggers
  /// [VadEvent.autoStopFinal], trims trailing silence, and decodes via
  /// offline Whisper (`tiny.en` `int8`) on a background `Isolate`.
  Future<VadCaptureResult> captureAndTranscribe({
    required VoiceCalibrationProfile calibration,
    int maxWaitForSpeechMs = 7000,
    int silenceAutoStopMs = 1200,
    void Function(VadPhase phase, double micLevel)? onProgress,
  }) async {
    _cancelled = false;
    final hasPerm = await audioSource.hasPermission();
    if (!hasPerm) {
      return const VadCaptureResult(
        error: 'Microphone permission not granted.',
      );
    }

    final threshold = AutoVadController.thresholdFromSensitivity(
      calibration.sensitivity,
    );
    final vad = AutoVadController(
      baseSpeechRmsThreshold: threshold,
      silenceDurationMs: silenceAutoStopMs,
      initialNoiseFloor: calibration.noiseFloorRms,
    )..arm();

    final preRoll = <double>[];
    final utterance = <double>[];
    final completer = Completer<VadCaptureResult>();
    int waitedForSpeechMs = 0;

    Future<void> finishWithBuffer({
      bool timedOut = false,
      String? error,
    }) async {
      if (completer.isCompleted) return;
      final sub = _sub;
      _sub = null;
      vad.stop();
      await sub?.cancel();
      await audioSource.stop();

      if (error != null) {
        completer.complete(
          VadCaptureResult(
            error: error,
            noiseFloorRms: vad.noiseFloor,
            peakSpeechRms: vad.peakRms,
          ),
        );
        return;
      }

      if (timedOut || utterance.length < 2400) {
        completer.complete(
          VadCaptureResult(
            timedOutWithoutSpeech: timedOut,
            noiseFloorRms: vad.noiseFloor,
            peakSpeechRms: vad.peakRms,
            activeSpeechMs: vad.activeSpeechMs,
          ),
        );
        return;
      }

      // Trim excess trailing silence (keep ~200 ms tail for clean Whisper decoding)
      final trimSamples = ((silenceAutoStopMs - 200) * sampleRate ~/ 1000)
          .clamp(0, utterance.length ~/ 2);
      final trimmedLen = (utterance.length - trimSamples).clamp(2400, utterance.length);
      final samples = Float32List.fromList(utterance.sublist(0, trimmedLen));

      onProgress?.call(VadPhase.finalizing, 0.0);
      final res = await whisper.transcribeFloat32(
        samples,
        sampleRate: sampleRate,
        micGain: calibration.micGainScale,
      );

      completer.complete(
        VadCaptureResult(
          transcript: res.success ? res.text.trim() : '',
          usedWhisper: res.success,
          noiseFloorRms: vad.noiseFloor,
          peakSpeechRms: vad.peakRms,
          activeSpeechMs: vad.activeSpeechMs,
          error: res.success ? null : res.error,
        ),
      );
    }

    try {
      final stream = audioSource.startPcm16Stream(sampleRate: sampleRate);
      _sub = stream.listen(
        (bytes) {
          if (_cancelled || completer.isCompleted || bytes.length < 2) return;
          final samples = AutoVadController.pcm16BytesToFloat32(bytes);
          if (samples.isEmpty) return;

          final chunkMs =
              ((samples.length * 1000) / sampleRate).round().clamp(1, 5000);
          final rms = AutoVadController.computeRms(samples);
          final prevPhase = vad.phase;
          final event = vad.processChunk(rms: rms, chunkDurationMs: chunkMs);
          onProgress?.call(vad.phase, vad.lastNormalizedLevel);

          if (prevPhase == VadPhase.armed && vad.phase == VadPhase.armed) {
            preRoll.addAll(samples);
            if (preRoll.length > _preRollMaxSamples) {
              preRoll.removeRange(0, preRoll.length - _preRollMaxSamples);
            }
            waitedForSpeechMs += chunkMs;
            if (waitedForSpeechMs >= maxWaitForSpeechMs) {
              unawaited(finishWithBuffer(timedOut: true));
            }
            return;
          }

          if (event == VadEvent.speechStarted) {
            utterance
              ..clear()
              ..addAll(preRoll)
              ..addAll(samples);
            preRoll.clear();
            return;
          }

          if (vad.phase == VadPhase.speaking ||
              vad.phase == VadPhase.silencePending ||
              vad.phase == VadPhase.finalizing) {
            utterance.addAll(samples);
          }

          if (event == VadEvent.autoStopFinal) {
            unawaited(finishWithBuffer());
          }
        },
        onError: (Object err) {
          unawaited(finishWithBuffer(error: 'Mic stream error: $err'));
        },
        onDone: () {
          unawaited(finishWithBuffer(timedOut: utterance.isEmpty));
        },
      );
    } catch (e) {
      await finishWithBuffer(error: 'Could not start mic stream: $e');
    }

    return completer.future;
  }

  Future<void> cancel() async {
    _cancelled = true;
    final sub = _sub;
    _sub = null;
    await sub?.cancel();
    await audioSource.stop();
  }
}
