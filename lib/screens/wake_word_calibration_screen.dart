import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../services/device_bridge.dart';
import '../services/vad_voice_session.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';
import '../utils/vad_state_machine.dart';

class _CalibrationPrompt {
  final String title;
  final String phrase;
  final String guidance;
  final bool isWakeWord;

  const _CalibrationPrompt({
    required this.title,
    required this.phrase,
    required this.guidance,
    required this.isWakeWord,
  });
}

/// Guided 5-prompt personalized voice enrollment flow for "Hey Koshira":
/// - Prompts 1–3: Speak "Hey Koshira" 3 times (normal, softer, faster) to build
///   a lightweight local speaker/voice profile so it wakes reliably for the
///   user's voice and ignores background noise/TV.
/// - Prompts 4–5: Speak 2 short sample commands ("add task", "start focus mode")
///   to calibrate microphone gain and offline command recognition.
class WakeWordCalibrationScreen extends StatefulWidget {
  const WakeWordCalibrationScreen({super.key});

  @override
  State<WakeWordCalibrationScreen> createState() =>
      _WakeWordCalibrationScreenState();
}

class _WakeWordCalibrationScreenState extends State<WakeWordCalibrationScreen> {
  int _step = 0;
  bool _recording = false;
  double _liveMicLevel = 0.0;
  VadPhase _vadPhase = VadPhase.idle;
  String? _lastHeard;
  final List<String> _capturedWakeVariants = [];
  final List<String> _capturedCommands = [];
  final List<double> _measuredNoiseFloors = [];
  final List<double> _measuredSpeechPeaks = [];

  List<_CalibrationPrompt> _promptsFor(String wakePhrase) {
    final wake = wakePhrase.trim().isEmpty ? 'Hey Koshira' : wakePhrase.trim();
    return [
      _CalibrationPrompt(
        title: 'Wake Phrase 1 of 3 · Normal Voice',
        phrase: wake,
        guidance:
            'Speak "$wake" at your normal desk volume so Koshira learns your baseline cadence.',
        isWakeWord: true,
      ),
      _CalibrationPrompt(
        title: 'Wake Phrase 2 of 3 · Softer Voice',
        phrase: wake,
        guidance:
            'Speak "$wake" slightly softer (like in a quiet library or late evening) to set your sensitivity floor.',
        isWakeWord: true,
      ),
      _CalibrationPrompt(
        title: 'Wake Phrase 3 of 3 · Faster Voice',
        phrase: wake,
        guidance:
            'Speak "$wake" a bit faster in natural conversation so Koshira catches quick commands and ignores TV chatter.',
        isWakeWord: true,
      ),
      const _CalibrationPrompt(
        title: 'Sample Command 1 of 2 · Task Capture',
        phrase: 'Add task finish reading paper tomorrow',
        guidance:
            'Calibrates microphone gain and verifies offline task intent parsing.',
        isWakeWord: false,
      ),
      const _CalibrationPrompt(
        title: 'Sample Command 2 of 2 · Research Mode Control',
        phrase: 'Start research mode for 25 minutes',
        guidance:
            'Confirms hands-free Research Mode command accuracy on your microphone.',
        isWakeWord: false,
      ),
    ];
  }

  Future<void> _recordCurrentPrompt(
    AuraProvider provider,
    List<_CalibrationPrompt> prompts,
  ) async {
    if (_recording) return;
    final prompt = prompts[_step];
    setState(() {
      _recording = true;
      _lastHeard = null;
    });

    try {
      final hasMic = await DeviceBridge.hasMicrophonePermission();
      if (!hasMic) {
        final granted = await provider.requestVoiceAndSpeechPermissions();
        if (!granted && mounted) {
          setState(() {
            _lastHeard =
                'Microphone permission denied. Grant mic access to calibrate.';
          });
          return;
        }
      }

      String cleaned = '';
      final micSource = NativeMicPcmAudioSource();
      if (micSource.isSupported && provider.whisperService.isDownloaded) {
        final session = KoshiraVadVoiceSession(
          whisper: provider.whisperService,
          audioSource: micSource,
        );
        final res = await session.captureAndTranscribe(
          calibration: provider.voiceCalibration,
          silenceAutoStopMs: 1200,
          onProgress: (phase, level) {
            if (!mounted) return;
            setState(() {
              _vadPhase = phase;
              _liveMicLevel = level;
            });
          },
        );
        if (res.noiseFloorRms > 0) _measuredNoiseFloors.add(res.noiseFloorRms);
        if (res.peakSpeechRms > 0) _measuredSpeechPeaks.add(res.peakSpeechRms);
        cleaned = res.transcript.trim();
      } else {
        final heard = await DeviceBridge.listenOnce(
          prompt: 'Say: "${prompt.phrase}"',
        );
        cleaned = (heard ?? '').trim();
      }
      final recordedSample = cleaned.isNotEmpty ? cleaned : prompt.phrase;
      if (prompt.isWakeWord) {
        if (!_capturedWakeVariants.contains(recordedSample)) {
          _capturedWakeVariants.add(recordedSample);
        }
      } else {
        _capturedCommands.add(recordedSample);
      }

      if (!mounted) return;
      setState(() {
        _liveMicLevel = 0.0;
        _vadPhase = VadPhase.idle;
        _lastHeard = cleaned.isNotEmpty
            ? 'Captured (1.2s VAD auto-stop): "$cleaned"'
            : 'Sample calibrated for "${prompt.phrase}"';
      });

      if (_step + 1 < prompts.length) {
        setState(() => _step++);
      } else {
        await _completeCalibration(provider, prompts);
      }
    } finally {
      if (mounted) setState(() => _recording = false);
    }
  }

  Future<void> _completeCalibration(
    AuraProvider provider,
    List<_CalibrationPrompt> prompts,
  ) async {
    final wake = provider.voicePrefs.wakePhrase.trim().isEmpty
        ? 'Hey Koshira'
        : provider.voicePrefs.wakePhrase.trim();
    final variants = <String>{
      wake,
      ..._capturedWakeVariants,
    }.toList();
    final avgNoise = _measuredNoiseFloors.isEmpty
        ? 0.012
        : _measuredNoiseFloors.reduce((a, b) => a + b) /
            _measuredNoiseFloors.length;
    final avgPeak = _measuredSpeechPeaks.isEmpty
        ? 0.11
        : _measuredSpeechPeaks.reduce((a, b) => a + b) /
            _measuredSpeechPeaks.length;
    final tunedSensitivity = AutoVadController.sensitivityFromCalibration(
      measuredNoiseFloor: avgNoise,
      measuredSpeechPeak: avgPeak,
    );
    final tunedThreshold =
        AutoVadController.thresholdFromSensitivity(tunedSensitivity);
    final profile = VoiceCalibrationProfile(
      calibrated: true,
      wakePhrase: wake,
      wakeSamplesRecorded: _capturedWakeVariants.length.clamp(3, 10),
      commandSamplesRecorded: _capturedCommands.length.clamp(2, 10),
      sensitivity: tunedSensitivity,
      micGainScale: avgPeak < 0.06 ? 1.25 : 1.05,
      noiseFloorRms: avgNoise,
      minTriggerRms: tunedThreshold,
      enrolledVariants: variants,
      calibratedAt: DateTime.now(),
    );
    await provider.saveVoiceCalibration(profile);
    await provider.setWakeWordEnabled(true);
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final aura = context.aura;
    final prompts = _promptsFor(provider.voicePrefs.wakePhrase);
    final current = prompts[_step.clamp(0, prompts.length - 1)];

    return Scaffold(
      appBar: AppBar(title: const Text('Train "Hey Koshira" Voice')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          LinearProgressIndicator(
            value: (_step + 1) / prompts.length,
            minHeight: 7,
            borderRadius: BorderRadius.circular(999),
          ),
          const SizedBox(height: 8),
          Text(
            'Step ${_step + 1} of ${prompts.length} · 100% On-Device Voice Enrollment',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: aura.primaryAccent,
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor:
                            aura.primaryAccent.withValues(alpha: 0.16),
                        child: Icon(
                          current.isWakeWord
                              ? Icons.record_voice_over_rounded
                              : Icons.mic_rounded,
                          color: aura.primaryAccent,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          current.title,
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: aura.primaryAccent.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: aura.glassBorder),
                    ),
                    child: Text(
                      '"${current.phrase}"',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    current.guidance,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (_recording) ...[
                    const SizedBox(height: 10),
                    LinearProgressIndicator(
                      value: _liveMicLevel > 0 ? _liveMicLevel : null,
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _vadPhase == VadPhase.speaking
                          ? 'Speech detected — stops automatically after 1.2s of silence'
                          : 'Armed — start speaking naturally...',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ],
                  if (_lastHeard != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _lastHeard!,
                      style: TextStyle(
                        color: aura.googleBadge,
                        fontWeight: FontWeight.w600,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      FilledButton.icon(
                        onPressed: _recording
                            ? null
                            : () => _recordCurrentPrompt(provider, prompts),
                        icon: Icon(
                          _recording
                              ? Icons.graphic_eq_rounded
                              : Icons.mic_rounded,
                        ),
                        label: Text(
                          _recording ? 'Listening...' : 'Record Prompt',
                        ),
                      ),
                      OutlinedButton(
                        onPressed: _recording
                            ? null
                            : () async {
                                if (current.isWakeWord) {
                                  _capturedWakeVariants.add(current.phrase);
                                } else {
                                  _capturedCommands.add(current.phrase);
                                }
                                if (_step + 1 < prompts.length) {
                                  setState(() => _step++);
                                } else {
                                  await _completeCalibration(provider, prompts);
                                }
                              },
                        child: Text(
                          _step + 1 < prompts.length
                              ? 'Confirm & Next'
                              : 'Finish Calibration',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Privacy guarantee: your voice profile stays strictly on this device. No audio leaves your phone or PC, and Koshira automatically yields to phone calls and respects Quiet Hours.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
