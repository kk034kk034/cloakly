import 'dart:typed_data';

import 'package:cloakly_core/services/audio/wav.dart';

enum AudioHealthIssue { none, stalledChunks, silentAudio, interrupted }

/// Watches a live microphone stream for missing chunks, digital silence, and
/// interruptions. Quiet conversation with room tone is not treated as failure.
class AudioHealthMonitor {
  AudioHealthMonitor({
    this.stallAfter = const Duration(seconds: 4),
    this.silenceAfter = const Duration(seconds: 5),
    this.startupGrace = const Duration(seconds: 3),
    this.silenceRms = 0.0012,
    this.recoverRms = 0.004,
  });

  final Duration stallAfter;
  final Duration silenceAfter;
  final Duration startupGrace;
  final double silenceRms;
  final double recoverRms;

  DateTime? _startedAt;
  DateTime? _lastChunkAt;
  DateTime? _silenceSince;
  bool _interrupted = false;
  bool _paused = false;
  bool _running = false;

  bool get isRunning => _running;

  void start(DateTime now) {
    _running = true;
    _paused = false;
    _interrupted = false;
    _startedAt = now;
    _lastChunkAt = now;
    _silenceSince = null;
  }

  void pause() {
    _paused = true;
  }

  void resume(DateTime now) {
    _paused = false;
    _interrupted = false;
    _lastChunkAt = now;
    _silenceSince = null;
  }

  void stop() {
    _running = false;
    _paused = false;
    _interrupted = false;
    _startedAt = null;
    _lastChunkAt = null;
    _silenceSince = null;
  }

  void onChunk(Uint8List pcm, DateTime now) {
    if (!_running || _paused) return;
    _interrupted = false;
    _lastChunkAt = now;
    final rms = pcmRms(pcm);
    if (rms >= recoverRms) {
      _silenceSince = null;
      return;
    }
    if (rms <= silenceRms) {
      _silenceSince ??= now;
      return;
    }
    // Room tone sits between silence and speech: keep listening, but do not
    // treat it as a recovered voice until energy actually rises.
    if (_silenceSince != null && rms > silenceRms) {
      _silenceSince = null;
    }
  }

  void onInterrupted() {
    if (!_running) return;
    _interrupted = true;
  }

  AudioHealthIssue evaluate(DateTime now) {
    if (!_running || _paused) return AudioHealthIssue.none;
    if (_interrupted) return AudioHealthIssue.interrupted;

    final startedAt = _startedAt;
    if (startedAt != null && now.difference(startedAt) < startupGrace) {
      return AudioHealthIssue.none;
    }

    final lastChunkAt = _lastChunkAt;
    if (lastChunkAt == null || now.difference(lastChunkAt) >= stallAfter) {
      return AudioHealthIssue.stalledChunks;
    }

    final silenceSince = _silenceSince;
    if (silenceSince != null && now.difference(silenceSince) >= silenceAfter) {
      return AudioHealthIssue.silentAudio;
    }
    return AudioHealthIssue.none;
  }
}
