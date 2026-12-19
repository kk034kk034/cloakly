import 'dart:async';
import 'dart:typed_data';

import 'package:cloakly_core/core/constants.dart';
import 'package:cloakly_core/l10n/cloakly_locale.dart';
import 'package:cloakly_core/services/audio/pcm_wav_writer.dart';
import 'package:cloakly_core/services/audio/pcm_vad.dart';
import 'package:record/record.dart';

/// Microphone capture used by a meeting. Tests substitute a fake so startup
/// order can be measured without the platform recorder.
abstract class MeetingAudioCapture {
  Future<bool> hasPermission();

  Future<void> start({
    required String wavPath,
    required void Function(Uint8List pcm) onPcm,
    required void Function() onUtteranceEnd,
    void Function(Object error)? onError,
    void Function()? onDone,
  });

  Future<void> pause();

  Future<void> resume();

  Future<void> stop();
}

class AudioCaptureService implements MeetingAudioCapture {
  AudioCaptureService();

  final AudioRecorder _recorder = AudioRecorder();
  final _wav = PcmWavWriter();
  StreamSubscription<Uint8List>? _sub;
  DateTime? _lastChunkAt;

  bool get isRecording => _sub != null;

  @override
  Future<bool> hasPermission() => _recorder.hasPermission();

  @override
  Future<void> start({
    required String wavPath,
    required void Function(Uint8List pcm) onPcm,
    required void Function() onUtteranceEnd,
    void Function(Object error)? onError,
    void Function()? onDone,
    double rmsThreshold = 0.018,
  }) async {
    await stop();
    final allowed = await _recorder.hasPermission();
    if (!allowed) {
      throw StateError(CloaklyLocale.strings.noMicrophonePermission);
    }

    await _wav.open(wavPath);
    final vad = PcmVad(rmsThreshold: rmsThreshold);

    final stream = await _recorder.startStream(
      const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: sampleRate,
        numChannels: numChannels,
        autoGain: true,
        echoCancel: true,
        noiseSuppress: true,
        audioInterruption: AudioInterruptionMode.none,
        iosConfig: IosRecordConfig(
          categoryOptions: [
            IosAudioCategoryOption.mixWithOthers,
            IosAudioCategoryOption.defaultToSpeaker,
            IosAudioCategoryOption.allowBluetooth,
            IosAudioCategoryOption.allowBluetoothA2DP,
          ],
        ),
      ),
    );

    _sub = stream.listen(
      (pcm) {
        final chunk = Uint8List.fromList(pcm);
        _lastChunkAt = DateTime.now();
        _wav.add(chunk);
        onPcm(chunk);

        vad.accept(chunk, onUtteranceEnd: onUtteranceEnd);
      },
      onError: (Object error) {
        onError?.call(error);
      },
      onDone: () {
        onDone?.call();
      },
    );
  }

  @override
  Future<void> pause() async {
    await _recorder.pause();
  }

  @override
  Future<void> resume() async {
    await _recorder.resume();
  }

  @override
  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    if (await _recorder.isRecording()) {
      await _recorder.stop();
    } else {
      try {
        await _recorder.stop();
      } catch (_) {}
    }
    await _wav.close();
  }

  DateTime? get lastChunkAt => _lastChunkAt;
}
