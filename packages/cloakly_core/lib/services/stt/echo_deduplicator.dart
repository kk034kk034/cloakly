import 'dart:math' as math;

/// One timed transcript fragment from the mic (`self`) or system-audio
/// (`remote`) lane.
class EchoSegment {
  const EchoSegment({
    required this.id,
    required this.text,
    required this.startMs,
    required this.endMs,
    this.isFinal = true,
  });

  final String id;
  final String text;
  final int startMs;
  final int endMs;
  final bool isFinal;
}

/// Drops mic-lane (`self`) lines that are acoustic echo of the remote speaker.
///
/// Dual-lane capture labels the microphone as「我」and system audio as「對方」.
/// Without headphones, speaker playback leaks into the mic and the same words
/// show up twice. This matcher suppresses those copies when time and text both
/// line up, and keeps genuine double-talk where the user says something else.
class EchoDeduplicator {
  EchoDeduplicator({
    this.overlapSlackMs = 900,
    this.similarityThreshold = 0.78,
    this.containmentRatio = 0.72,
    this.retainMs = 20000,
    this.minNormalizedChars = 2,
  });

  final int overlapSlackMs;
  final double similarityThreshold;
  final double containmentRatio;
  final int retainMs;
  final int minNormalizedChars;

  final Map<String, EchoSegment> _self = {};
  final Map<String, EchoSegment> _remote = {};
  final Set<String> _suppressedSelfIds = {};

  Set<String> get suppressedSelfIds => Set.unmodifiable(_suppressedSelfIds);

  void reset() {
    _self.clear();
    _remote.clear();
    _suppressedSelfIds.clear();
  }

  /// Records a mic-lane segment and returns whether it should be hidden.
  bool acceptSelf(EchoSegment segment) {
    _prune(segment.endMs);
    if (segment.text.trim().isEmpty) {
      _self.remove(segment.id);
      _suppressedSelfIds.remove(segment.id);
      return false;
    }
    _self[segment.id] = segment;
    final echo = isSelfEcho(segment);
    if (echo) {
      _suppressedSelfIds.add(segment.id);
    } else {
      _suppressedSelfIds.remove(segment.id);
    }
    return echo;
  }

  /// Records a remote-lane segment and returns self IDs that are now echoes.
  List<String> acceptRemote(EchoSegment segment) {
    _prune(segment.endMs);
    if (segment.text.trim().isEmpty) {
      _remote.remove(segment.id);
      return const [];
    }
    _remote[segment.id] = segment;
    final newlySuppressed = <String>[];
    for (final self in _self.values) {
      if (_suppressedSelfIds.contains(self.id)) continue;
      if (isSelfEcho(self)) {
        _suppressedSelfIds.add(self.id);
        newlySuppressed.add(self.id);
      }
    }
    return newlySuppressed;
  }

  void forget(String id) {
    _self.remove(id);
    _remote.remove(id);
    _suppressedSelfIds.remove(id);
  }

  bool isSelfEcho(EchoSegment self) {
    final overlapping = _remote.values
        .where((remote) => timesOverlap(self, remote, slackMs: overlapSlackMs))
        .toList();
    if (overlapping.isEmpty) return false;

    for (final remote in overlapping) {
      if (looksLikeEcho(selfText: self.text, remoteText: remote.text)) {
        return true;
      }
    }

    overlapping.sort((a, b) => a.startMs.compareTo(b.startMs));
    final combined = overlapping.map((item) => item.text).join();
    return looksLikeEcho(selfText: self.text, remoteText: combined);
  }

  bool looksLikeEcho({required String selfText, required String remoteText}) {
    final selfNorm = normalizeTranscript(selfText);
    final remoteNorm = normalizeTranscript(remoteText);
    if (selfNorm.length < minNormalizedChars ||
        remoteNorm.length < minNormalizedChars) {
      return false;
    }
    if (selfNorm == remoteNorm) return true;

    final similarity = transcriptSimilarity(selfNorm, remoteNorm);
    if (similarity >= similarityThreshold) {
      return !_hasDistinctSelfSpeech(selfNorm, remoteNorm);
    }

    if (remoteNorm.contains(selfNorm) &&
        selfNorm.length / remoteNorm.length >= containmentRatio) {
      return true;
    }
    if (selfNorm.contains(remoteNorm) &&
        remoteNorm.length / selfNorm.length >= containmentRatio &&
        !_hasDistinctSelfSpeech(selfNorm, remoteNorm)) {
      return true;
    }
    return false;
  }

  /// True when the mic lane still has enough unique words that this is
  /// simultaneous speech rather than a slightly longer echo.
  bool _hasDistinctSelfSpeech(String selfNorm, String remoteNorm) {
    if (selfNorm.length <= remoteNorm.length) return false;
    final extra = selfNorm.length - remoteNorm.length;
    if (extra < 4) return false;
    final uniqueRatio = extra / selfNorm.length;
    if (uniqueRatio < 0.35) return false;
    return transcriptSimilarity(selfNorm, remoteNorm) < similarityThreshold;
  }

  void _prune(int nowMs) {
    bool stale(EchoSegment segment) => nowMs - segment.endMs > retainMs;
    _self.removeWhere((_, segment) => stale(segment));
    _remote.removeWhere((_, segment) => stale(segment));
    _suppressedSelfIds.removeWhere((id) => !_self.containsKey(id));
  }
}

bool timesOverlap(EchoSegment a, EchoSegment b, {int slackMs = 0}) {
  final aStart = a.startMs;
  final aEnd = a.endMs < a.startMs ? a.startMs : a.endMs;
  final bStart = b.startMs;
  final bEnd = b.endMs < b.startMs ? b.startMs : b.endMs;
  return aStart <= bEnd + slackMs && bStart <= aEnd + slackMs;
}

/// Lowercase, strip punctuation and spaces, keep letters, digits, and CJK.
String normalizeTranscript(String text) {
  final lower = text.toLowerCase();
  final buffer = StringBuffer();
  for (final rune in lower.runes) {
    if (_isKeptRune(rune)) buffer.writeCharCode(rune);
  }
  return buffer.toString();
}

double transcriptSimilarity(String a, String b) {
  if (a.isEmpty && b.isEmpty) return 1;
  if (a.isEmpty || b.isEmpty) return 0;
  if (a == b) return 1;
  final distance = levenshtein(a, b);
  final longest = math.max(a.length, b.length);
  return 1 - distance / longest;
}

int levenshtein(String a, String b) {
  if (a == b) return 0;
  if (a.isEmpty) return b.length;
  if (b.isEmpty) return a.length;
  if (a.length > 400) a = a.substring(0, 400);
  if (b.length > 400) b = b.substring(0, 400);

  var prev = List<int>.generate(b.length + 1, (i) => i);
  var curr = List<int>.filled(b.length + 1, 0);
  for (var i = 1; i <= a.length; i++) {
    curr[0] = i;
    final aCode = a.codeUnitAt(i - 1);
    for (var j = 1; j <= b.length; j++) {
      final cost = aCode == b.codeUnitAt(j - 1) ? 0 : 1;
      curr[j] = math.min(
        math.min(curr[j - 1] + 1, prev[j] + 1),
        prev[j - 1] + cost,
      );
    }
    final swap = prev;
    prev = curr;
    curr = swap;
  }
  return prev[b.length];
}

bool _isKeptRune(int rune) {
  if (rune >= 0x30 && rune <= 0x39) return true;
  if (rune >= 0x61 && rune <= 0x7a) return true;
  if (rune >= 0x41 && rune <= 0x5a) return true;
  // CJK Unified Ideographs and common extensions / kana / hangul.
  if (rune >= 0x3400 && rune <= 0x9fff) return true;
  if (rune >= 0xf900 && rune <= 0xfaff) return true;
  if (rune >= 0x3040 && rune <= 0x30ff) return true;
  if (rune >= 0xac00 && rune <= 0xd7af) return true;
  return false;
}
