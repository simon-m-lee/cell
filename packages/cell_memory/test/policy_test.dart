import 'package:cell_memory/cell_memory.dart';
import 'package:test/test.dart';

void main() {
  group('MemoryWritePolicy', () {
    test('defaults to immediate with maxWait and transient retries', () {
      const policy = MemoryWritePolicy();
      expect(policy.mode, MemoryWriteMode.immediate);
      expect(policy.debounce, const Duration(milliseconds: 300));
      expect(policy.maxWait, const Duration(seconds: 5));
      expect(policy.retry.attempts, 3);
      expect(policy.retry.enabled, isTrue);
      expect(policy.enabled, isTrue);
    });

    test('debounced mode carries its own timing budget', () {
      const policy = MemoryWritePolicy(
        mode: MemoryWriteMode.debounced,
        debounce: Duration(seconds: 1),
        maxWait: Duration(seconds: 9),
        retry: MemoryRetry.none(),
      );
      expect(policy.mode, MemoryWriteMode.debounced);
      expect(policy.debounce, const Duration(seconds: 1));
      expect(policy.maxWait, const Duration(seconds: 9));
      expect(policy.retry.enabled, isFalse);
      expect(policy.retry.attempts, 0);
    });

    test('replay is a disabled policy', () {
      const policy = MemoryWritePolicy.replay;
      expect(policy.enabled, isFalse);
      expect(policy.mode, MemoryWriteMode.immediate);
    });
  });

  group('MemoryRetry', () {
    test('transient retries three times with a 200 ms interval', () {
      const retry = MemoryRetry.transient();
      expect(retry.attempts, 3);
      expect(retry.interval, const Duration(milliseconds: 200));
      expect(retry.enabled, isTrue);
    });

    test('none disables retries', () {
      const retry = MemoryRetry.none();
      expect(retry.attempts, 0);
      expect(retry.enabled, isFalse);
    });

    test('custom attempts and interval are preserved', () {
      const retry = MemoryRetry(attempts: 5, interval: Duration(seconds: 2));
      expect(retry.attempts, 5);
      expect(retry.interval, const Duration(seconds: 2));
    });
  });
}
