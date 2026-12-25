import 'dart:math' as math;
import 'dart:typed_data';

enum VadPhase {
  idle,
  armed,
  speaking,
  silencePending,
  finalizing,
  stopped,
}

enum VadEvent {
  none,
  speechStarted,
  requestPartialDecode,
  autoStopFinal,
}

/// Pure-Dart Voice Activity Detection (VAD) + 1.2s silence auto-stop state
/// machine adapted from SpanishLingo's offline audio pipeline.
///
/// Automatically detects speech onset above an adaptive ambient room noise
/// floor and emits [VadEvent.autoStopFinal] after ~[silenceDurationMs]
/// (default 1200 ms) of silence so Koshira decodes immediately without hanging
/// open or requiring a manual Stop tap.
class AutoVadController {
  final double baseSpeechRmsThreshold;
  final int silenceDurationMs;
  final int minSpeechMs;
  final int partialDecodeIntervalMs;
  final int maxUtteranceMs;

  VadPhase _phase = VadPhase.idle;
  double _noiseFloor = 0.008;
  int _activeSpeechMs = 0;
  int _silenceMs = 0;
  int _sinceLastPartialMs = 0;
  int _utteranceElapsedMs = 0;
  int _onsetAccumMs = 0;
  double _lastNormalizedLevel = 0.0;
  double _peakRms = 0.0;

  AutoVadController({
    this.baseSpeechRmsThreshold = 0.022,
    this.silenceDurationMs = 1200,
    this.minSpeechMs = 160,
    this.partialDecodeIntervalMs = 680,
    this.maxUtteranceMs = 12000,
    double initialNoiseFloor = 0.008,
  }) : _noiseFloor = initialNoiseFloor.clamp(0.002, 0.08);

  /// Maps a user-facing sensitivity slider (`0.0` = strictest / ignores TV,
  /// `1.0` = most sensitive / quiet whispers) to a base RMS speech threshold.
  static double thresholdFromSensitivity(double sensitivity) {
    final s = sensitivity.clamp(0.0, 1.0);
    // 0.0 -> 0.055 (strict), 0.55 -> 0.026 (balanced), 1.0 -> 0.012 (sensitive)
    return (0.055 - (s * 0.043)).clamp(0.012, 0.060);
  }

  /// Derives recommended sensitivity (`0.0..1.0`) from calibrated ambient noise
  /// floor & speech peak measured during 5-prompt voice enrollment.
  static double sensitivityFromCalibration({
    required double measuredNoiseFloor,
    required double measuredSpeechPeak,
  }) {
    final targetThreshold = math
        .max(measuredNoiseFloor * 2.5, measuredSpeechPeak * 0.28)
        .clamp(0.014, 0.052);
    return ((0.055 - targetThreshold) / 0.043).clamp(0.10, 0.95);
  }

  VadPhase get phase => _phase;
  double get noiseFloor => _noiseFloor;
  int get activeSpeechMs => _activeSpeechMs;
  int get silenceMs => _silenceMs;
  double get lastNormalizedLevel => _lastNormalizedLevel;
  double get peakRms => _peakRms;

  /// Effective speech threshold adapts gently above room ambient noise floor.
  double get effectiveThreshold =>
      math.max(baseSpeechRmsThreshold, _noiseFloor * 2.35).clamp(0.014, 0.14);

  /// Arms the VAD to listen for speech onset.
  void arm() {
    _phase = VadPhase.armed;
    _activeSpeechMs = 0;
    _silenceMs = 0;
    _sinceLastPartialMs = 0;
    _utteranceElapsedMs = 0;
    _onsetAccumMs = 0;
    _lastNormalizedLevel = 0.0;
    _peakRms = 0.0;
  }

  /// Stops the VAD cleanly.
  void stop() {
    _phase = VadPhase.stopped;
    _lastNormalizedLevel = 0.0;
  }

  /// Resets back to idle.
  void reset() {
    _phase = VadPhase.idle;
    _noiseFloor = 0.008;
    _activeSpeechMs = 0;
    _silenceMs = 0;
    _sinceLastPartialMs = 0;
    _utteranceElapsedMs = 0;
    _onsetAccumMs = 0;
    _lastNormalizedLevel = 0.0;
    _peakRms = 0.0;
  }

  /// Feeds one audio frame's RMS amplitude (`0.0..1.0`) and duration in ms.
  VadEvent processChunk({
    required double rms,
    required int chunkDurationMs,
  }) {
    if (_phase == VadPhase.idle ||
        _phase == VadPhase.finalizing ||
        _phase == VadPhase.stopped) {
      return VadEvent.none;
    }

    final clampedRms = rms.clamp(0.0, 1.0);
    if (clampedRms > _peakRms) _peakRms = clampedRms;
    _lastNormalizedLevel = (clampedRms / 0.18).clamp(0.0, 1.0);

    final startThresh = effectiveThreshold;
    final continueThresh = startThresh * 0.78;

    if (_phase == VadPhase.armed) {
      if (clampedRms >= startThresh) {
        _onsetAccumMs += chunkDurationMs;
        if (_onsetAccumMs >= minSpeechMs) {
          _phase = VadPhase.speaking;
          _activeSpeechMs = _onsetAccumMs;
          _utteranceElapsedMs = _onsetAccumMs;
          _sinceLastPartialMs = 0;
          _silenceMs = 0;
          return VadEvent.speechStarted;
        }
      } else {
        _onsetAccumMs = 0;
        // Slowly track room noise floor while waiting for speech
        _noiseFloor = (_noiseFloor * 0.92) + (clampedRms * 0.08);
      }
      return VadEvent.none;
    }

    // Either speaking or silencePending
    _utteranceElapsedMs += chunkDurationMs;
    if (_utteranceElapsedMs >= maxUtteranceMs) {
      _phase = VadPhase.finalizing;
      return VadEvent.autoStopFinal;
    }

    if (_phase == VadPhase.speaking) {
      if (clampedRms >= continueThresh) {
        _activeSpeechMs += chunkDurationMs;
        _silenceMs = 0;
        _sinceLastPartialMs += chunkDurationMs;
        if (_sinceLastPartialMs >= partialDecodeIntervalMs) {
          _sinceLastPartialMs = 0;
          return VadEvent.requestPartialDecode;
        }
        return VadEvent.none;
      } else {
        _phase = VadPhase.silencePending;
        _silenceMs = chunkDurationMs;
        _sinceLastPartialMs += chunkDurationMs;
        if (_silenceMs >= silenceDurationMs) {
          _phase = VadPhase.finalizing;
          return VadEvent.autoStopFinal;
        }
        if (_sinceLastPartialMs >= partialDecodeIntervalMs) {
          _sinceLastPartialMs = 0;
          return VadEvent.requestPartialDecode;
        }
        return VadEvent.none;
      }
    }

    if (_phase == VadPhase.silencePending) {
      if (clampedRms >= startThresh) {
        // User resumed speaking before the 1.2s silence timer expired
        _phase = VadPhase.speaking;
        _silenceMs = 0;
        _activeSpeechMs += chunkDurationMs;
        _sinceLastPartialMs += chunkDurationMs;
        if (_sinceLastPartialMs >= partialDecodeIntervalMs) {
          _sinceLastPartialMs = 0;
          return VadEvent.requestPartialDecode;
        }
        return VadEvent.none;
      } else {
        _silenceMs += chunkDurationMs;
        if (_silenceMs >= silenceDurationMs) {
          _phase = VadPhase.finalizing;
          return VadEvent.autoStopFinal;
        }
        return VadEvent.none;
      }
    }

    return VadEvent.none;
  }

  /// Converts little-endian 16-bit signed mono PCM bytes into normalized
  /// `Float32List` samples in `[-1.0, 1.0]`.
  static Float32List pcm16BytesToFloat32(Uint8List bytes) {
    final sampleCount = bytes.length ~/ 2;
    final out = Float32List(sampleCount);
    final bd = ByteData.sublistView(bytes);
    for (int i = 0; i < sampleCount; i++) {
      final sample = bd.getInt16(i * 2, Endian.little);
      out[i] = sample / 32768.0;
    }
    return out;
  }

  /// Computes root-mean-square (RMS) energy of normalized `[-1.0, 1.0]` samples.
  static double computeRms(Float32List samples) {
    if (samples.isEmpty) return 0.0;
    double sumSq = 0.0;
    for (int i = 0; i < samples.length; i++) {
      final v = samples[i];
      sumSq += v * v;
    }
    return math.sqrt(sumSq / samples.length);
  }
}
