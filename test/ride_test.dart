import 'package:flutter_test/flutter_test.dart';
import 'package:talkloc/ride.dart';

void main() {
  group('RideTracker', () {
    test('accumulates distance, elapsed time, and speed accurately', () {
      final t0 = DateTime.utc(2026, 12, 27, 10, 0, 0);
      final tracker = RideTracker()..start(t0);

      // Ignore noisy fix (>50m accuracy)
      tracker.addFix(
        lat: 17.0,
        lng: 81.7,
        accuracyMeters: 120,
        speedMps: 5,
        at: t0.add(const Duration(seconds: 5)),
      );
      expect(tracker.distanceMeters, 0);

      // Two clean fixes ~111m apart over 20s (~20 km/h)
      tracker.addFix(
        lat: 17.0000,
        lng: 81.7000,
        accuracyMeters: 10,
        speedMps: 5.5,
        at: t0.add(const Duration(seconds: 10)),
      );
      tracker.addFix(
        lat: 17.0010,
        lng: 81.7000,
        accuracyMeters: 10,
        speedMps: 6.0,
        at: t0.add(const Duration(seconds: 30)),
      );

      expect(tracker.distanceMeters, greaterThan(100));
      expect(tracker.distanceMeters, lessThan(125));
      expect(tracker.maxSpeedKmh, closeTo(21.6, 0.2));
      expect(tracker.elapsed(t0.add(const Duration(seconds: 60))).inSeconds, 60);

      tracker.recordCall();
      tracker.recordSos();
      tracker.pause(t0.add(const Duration(seconds: 60)));

      final summary = tracker.summaryText(RideKind.cycling, roomName: 'Morning Loop');
      expect(summary, contains('PinTalk Cycling Summary'));
      expect(summary, contains('Morning Loop'));
      expect(summary, contains('Quick calls: 1'));
      expect(summary, contains('SOS: 1'));
    });

    test('reset clears all session counters', () {
      final tracker = RideTracker()
        ..start(DateTime.utc(2026, 1, 1))
        ..recordCall()
        ..recordSos()
        ..reset();
      expect(tracker.active, isFalse);
      expect(tracker.distanceMeters, 0);
      expect(tracker.callCount, 0);
      expect(tracker.sosCount, 0);
    });
  });
}
