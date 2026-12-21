import 'package:fl_clash/views/dashboard/widgets/lili_avatar.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('lili avatar status mapping (same as website)', () {
    test('meals and snack map to eating', () {
      for (final status in ['breakfast', 'lunch', 'dinner', 'snack']) {
        expect(liliActionForStatus(status, 12), LiliAvatarAction.eating);
      }
    });
    test('sleep maps to sleepy, wash falls through to normal', () {
      expect(liliActionForStatus('sleep', 23), LiliAvatarAction.sleepy);
      expect(liliActionForStatus('wash', 22), LiliAvatarAction.normal);
    });
    test('15/16 Beijing time maps to drinking', () {
      expect(liliActionForStatus('idle', 15), LiliAvatarAction.drinking);
      expect(liliActionForStatus(null, 16), LiliAvatarAction.drinking);
      expect(liliActionForStatus(null, 14), LiliAvatarAction.normal);
    });
    test('local fallback covers night and meals', () {
      expect(liliActionForLocalTime(2), LiliAvatarAction.sleepy);
      expect(liliActionForLocalTime(12), LiliAvatarAction.eating);
      expect(liliActionForLocalTime(10), LiliAvatarAction.normal);
    });
  });
}
