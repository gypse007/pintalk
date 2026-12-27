import 'package:flutter_test/flutter_test.dart';
import 'package:talkloc/ecosystem.dart';

void main() {
  group('OpsIncident', () {
    test('round-trips JSON with role, zone, crowd, and status', () {
      final orig = OpsIncident(
        id: 'inc-1',
        kind: IncidentKind.sos,
        message: 'Crowd surge at steps',
        byId: 'u1',
        byName: 'Ravi',
        role: OpsRole.ghat,
        zone: 'Ghat 1',
        crowd: CrowdLevel.high,
        lat: 17.0005,
        lng: 81.7799,
        atMs: 1700000000000,
      );

      final parsed = OpsIncident.fromJson(orig.toJson());
      expect(parsed, isNotNull);
      expect(parsed!.id, 'inc-1');
      expect(parsed.kind, IncidentKind.sos);
      expect(parsed.isSos, isTrue);
      expect(parsed.isOpen, isTrue);
      expect(parsed.role, OpsRole.ghat);
      expect(parsed.zone, 'Ghat 1');
      expect(parsed.crowd, CrowdLevel.high);
      expect(parsed.lat, closeTo(17.0005, 0.00001));
    });

    test('copyWith updates status and metadata cleanly', () {
      final orig = OpsIncident(
        id: 'inc-2',
        kind: IncidentKind.checkin,
        message: 'Checked in',
        byId: 'u2',
        byName: 'Anu',
        role: OpsRole.medical,
        zone: 'Medical Tent',
        atMs: 1700000001000,
      );

      final acked = orig.copyWith(
        status: IncidentStatus.acked,
        updatedBy: 'Lead',
        updatedAtMs: 1700000005000,
      );
      expect(acked.status, IncidentStatus.acked);
      expect(acked.isOpen, isTrue);
      expect(acked.updatedBy, 'Lead');

      final resolved = acked.copyWith(status: IncidentStatus.resolved);
      expect(resolved.isOpen, isFalse);
    });
  });

  group('OpsLogStore export', () {
    test('exports CSV header and incident rows', () {
      final store = OpsLogStore('room-a');
      store.entries.add(
        OpsIncident(
          id: 'inc-3',
          kind: IncidentKind.call,
          message: 'Need backup',
          byId: 'u3',
          byName: 'Kiran',
          role: OpsRole.traffic,
          zone: 'Parking Hub',
          crowd: CrowdLevel.medium,
          atMs: 1700000000000,
        ),
      );
      final csv = store.exportText();
      expect(csv, contains('Time,Kind,Status,Role,Zone,Crowd,By,Message,Coords'));
      expect(csv, contains('Need backup'));
      expect(csv, contains('Parking Hub'));
      expect(csv, contains('Traffic'));
    });
  });
}
