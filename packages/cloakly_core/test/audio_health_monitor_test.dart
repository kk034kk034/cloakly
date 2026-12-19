import 'dart:typed_data';

import 'package:cloakly_core/core/constants.dart';
import 'package:cloakly_core/services/audio/audio_health_monitor.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List pcmWithAmplitude(int amplitude, {int ms = 40}) {
  final bytes = Uint8List(pcmBytesPerSecond * ms ~/ 1000);
  final data = ByteData.sublistView(bytes);
  for (var i = 0; i < bytes.length; i += 2) {
    data.setInt16(i, amplitude, Endian.little);
  }
  return bytes;
}

void main() {
  late AudioHealthMonitor monitor;
  final t0 = DateTime(2026, 12, 19, 12);

  setUp(() {
    monitor = AudioHealthMonitor();
    monitor.start(t0);
  });

  test('does not warn during the startup grace window', () {
    expect(
      monitor.evaluate(t0.add(const Duration(seconds: 2))),
      AudioHealthIssue.none,
    );
  });

  test('warns when audio chunks stall for several seconds', () {
    monitor.onChunk(pcmWithAmplitude(3000), t0.add(const Duration(seconds: 1)));
    expect(
      monitor.evaluate(t0.add(const Duration(seconds: 3))),
      AudioHealthIssue.none,
    );
    expect(
      monitor.evaluate(t0.add(const Duration(seconds: 6))),
      AudioHealthIssue.stalledChunks,
    );
  });

  test('warns after sustained near-zero PCM energy', () {
    var now = t0.add(const Duration(seconds: 3));
    for (var i = 0; i < 8; i++) {
      monitor.onChunk(pcmWithAmplitude(0), now);
      now = now.add(const Duration(milliseconds: 700));
    }
    expect(monitor.evaluate(now), AudioHealthIssue.silentAudio);
  });

  test('quiet room tone does not count as missing audio', () {
    var now = t0.add(const Duration(seconds: 3));
    // Amplitude 200 / 32768 ≈ 0.006, above the silence floor.
    for (var i = 0; i < 10; i++) {
      monitor.onChunk(pcmWithAmplitude(200), now);
      now = now.add(const Duration(milliseconds: 600));
    }
    expect(monitor.evaluate(now), AudioHealthIssue.none);
  });

  test('clears a stall warning automatically when chunks resume', () {
    monitor.onChunk(pcmWithAmplitude(2500), t0.add(const Duration(seconds: 1)));
    expect(
      monitor.evaluate(t0.add(const Duration(seconds: 6))),
      AudioHealthIssue.stalledChunks,
    );
    final resumed = t0.add(const Duration(seconds: 6, milliseconds: 50));
    monitor.onChunk(pcmWithAmplitude(2500), resumed);
    expect(monitor.evaluate(resumed), AudioHealthIssue.none);
  });

  test('clears a silence warning when real audio energy returns', () {
    var now = t0.add(const Duration(seconds: 3));
    for (var i = 0; i < 8; i++) {
      monitor.onChunk(pcmWithAmplitude(0), now);
      now = now.add(const Duration(milliseconds: 700));
    }
    expect(monitor.evaluate(now), AudioHealthIssue.silentAudio);

    now = now.add(const Duration(milliseconds: 40));
    monitor.onChunk(pcmWithAmplitude(4000), now);
    expect(monitor.evaluate(now), AudioHealthIssue.none);
  });

  test('stream interruption warns until a later chunk arrives', () {
    monitor.onChunk(pcmWithAmplitude(2500), t0.add(const Duration(seconds: 1)));
    monitor.onInterrupted();
    expect(
      monitor.evaluate(t0.add(const Duration(seconds: 2))),
      AudioHealthIssue.interrupted,
    );
    final recovered = t0.add(const Duration(seconds: 2, milliseconds: 20));
    monitor.onChunk(pcmWithAmplitude(2500), recovered);
    expect(monitor.evaluate(recovered), AudioHealthIssue.none);
  });

  test('paused capture does not raise a warning', () {
    monitor.pause();
    expect(
      monitor.evaluate(t0.add(const Duration(seconds: 10))),
      AudioHealthIssue.none,
    );
    monitor.resume(t0.add(const Duration(seconds: 10)));
    expect(
      monitor.evaluate(t0.add(const Duration(seconds: 11))),
      AudioHealthIssue.none,
    );
  });
}
