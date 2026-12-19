import 'package:cloakly_core/services/stt/echo_deduplicator.dart';
import 'package:flutter_test/flutter_test.dart';

EchoSegment seg(
  String id,
  String text, {
  required int startMs,
  required int endMs,
  bool isFinal = true,
}) {
  return EchoSegment(
    id: id,
    text: text,
    startMs: startMs,
    endMs: endMs,
    isFinal: isFinal,
  );
}

void main() {
  late EchoDeduplicator echo;

  setUp(() {
    echo = EchoDeduplicator();
  });

  test('suppresses mic echo that matches overlapping remote speech', () {
    echo.acceptRemote(seg('r1', '我們下週把錯誤處理補完了。', startMs: 1000, endMs: 2800));
    final suppressed = echo.acceptSelf(
      seg('s1', '我們下週把錯誤處理補完了。', startMs: 1120, endMs: 2900),
    );
    expect(suppressed, isTrue);
    expect(echo.suppressedSelfIds, contains('s1'));
  });

  test('keeps genuine double-talk when the user says something different', () {
    echo.acceptRemote(
      seg('r1', '錯誤率大概從百分之四降到百分之一點五', startMs: 2000, endMs: 4200),
    );
    final suppressed = echo.acceptSelf(
      seg('s1', '我補一句，客服那邊還在等新的說明文件', startMs: 2100, endMs: 4300),
    );
    expect(suppressed, isFalse);
    expect(echo.suppressedSelfIds, isEmpty);
  });

  test('keeps overlapping speech when self is much longer and unique', () {
    echo.acceptRemote(seg('r1', '下週上線', startMs: 0, endMs: 900));
    final suppressed = echo.acceptSelf(
      seg('s1', '我覺得下週上線太趕了，測試還沒跑完', startMs: 100, endMs: 1800),
    );
    expect(suppressed, isFalse);
  });

  test('matches after punctuation and English case are normalized', () {
    echo.acceptRemote(
      seg('r1', 'OK, we ship next Friday!', startMs: 500, endMs: 1800),
    );
    expect(
      echo.acceptSelf(
        seg('s1', 'ok we ship next friday', startMs: 540, endMs: 1760),
      ),
      isTrue,
    );
  });

  test('matches mixed Chinese and English echo', () {
    echo.acceptRemote(
      seg('r1', '請確認 Cloakly 的 deadline。', startMs: 0, endMs: 1600),
    );
    expect(
      echo.acceptSelf(
        seg('s1', '請確認 cloakly 的 deadline', startMs: 80, endMs: 1700),
      ),
      isTrue,
    );
  });

  test('does not suppress the same words when the timing windows miss', () {
    echo.acceptRemote(seg('r1', '我們開始今天的產品週會', startMs: 0, endMs: 1200));
    expect(
      echo.acceptSelf(seg('s1', '我們開始今天的產品週會', startMs: 4000, endMs: 5200)),
      isFalse,
    );
  });

  test('allows a short echo delay inside the slack window', () {
    echo.acceptRemote(seg('r1', '最大的風險是什麼？', startMs: 1000, endMs: 1800));
    expect(
      echo.acceptSelf(seg('s1', '最大的風險是什麼', startMs: 2300, endMs: 3100)),
      isTrue,
    );
  });

  test('retroactively suppresses self when remote text arrives later', () {
    expect(
      echo.acceptSelf(seg('s1', '登入流程這週把錯誤處理補完了', startMs: 800, endMs: 2200)),
      isFalse,
    );
    final dropped = echo.acceptRemote(
      seg('r1', '登入流程這週把錯誤處理補完了', startMs: 700, endMs: 2100),
    );
    expect(dropped, ['s1']);
    expect(echo.suppressedSelfIds, contains('s1'));
  });

  test(
    'garbled echo with small recognition differences is still suppressed',
    () {
      echo.acceptRemote(
        seg('r1', '錯誤率大概從百分之四降到百分之一點五', startMs: 0, endMs: 2000),
      );
      expect(
        echo.acceptSelf(
          seg('s1', '錯誤率大概從百分之四降到百分之一點五了', startMs: 40, endMs: 2100),
        ),
        isTrue,
      );
    },
  );

  test('short backchannels are not treated as echo by themselves', () {
    echo.acceptRemote(seg('r1', '嗯', startMs: 0, endMs: 200));
    expect(echo.acceptSelf(seg('s1', '嗯', startMs: 20, endMs: 220)), isFalse);
  });

  test('partial remote fragments can combine to match a self echo', () {
    echo.acceptRemote(seg('r1', '我們開始今天的', startMs: 0, endMs: 700));
    echo.acceptRemote(seg('r2', '產品週會', startMs: 700, endMs: 1400));
    expect(
      echo.acceptSelf(seg('s1', '我們開始今天的產品週會', startMs: 50, endMs: 1450)),
      isTrue,
    );
  });

  test('normalizeTranscript strips punctuation for Chinese and English', () {
    expect(normalizeTranscript('Hello, 你好！'), 'hello你好');
    expect(transcriptSimilarity('hello你好', 'hello你好'), 1);
  });
}
