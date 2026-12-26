import 'package:flutter_test/flutter_test.dart';
import 'package:talkloc/meetup.dart';

void main() {
  test('arrival fires once, and again only after going far away', () {
    final t = ArrivalTracker();
    expect(t.update('a', 500), false);
    expect(t.update('a', 90), true);
    expect(t.update('a', 80), false);
    expect(t.update('a', 130), false);
    expect(t.update('a', 90), false);
    expect(t.update('a', 200), false);
    expect(t.update('a', 90), true);
  });

  test('first reading is silent', () {
    expect(ArrivalTracker().update('a', 10), false);
  });

  test('newest meet point wins, including a removal', () {
    const old = MeetPoint(lat: 1, lng: 2, rev: 5000);
    final gone = MeetPoint(rev: MeetPoint.nextRev(old, 10));
    expect(gone.isNewerThan(old), true);
    expect(old.isNewerThan(gone), false);
    expect(MeetPoint.fromJson(gone.toJson())!.isSet, false);
  });
}
