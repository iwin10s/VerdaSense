import 'package:flutter_test/flutter_test.dart';
import 'package:wound_repository/wound_repository.dart';

void main() {
  Map<String, dynamic> row({
    Object? id = 'n1',
    Object? woundId = 42,
    Object? doctorId = 'd1',
    Object? body = 'Keep the dressing dry.',
    Object? updatedBy,
    Object? created = '2026-11-10T09:00:00+00:00',
    Object? updated = '2026-11-10T09:00:00+00:00',
  }) =>
      {
        'id': id,
        'wound_id': woundId,
        'patient_id': 'p1',
        'doctor_id': doctorId,
        'body': body,
        'created_at': created,
        'updated_at': updated,
        'updated_by': updatedBy,
      };

  const names = {'d1': 'Tan Mei Ling', 'd2': 'Nurul Aina'};

  test('maps a row: wound id as text (bigint), author name, dates', () {
    final n = DoctorNote.fromRecords([row()], names).single;
    expect(n.id, 'n1');
    expect(n.woundId, '42');
    expect(n.body, 'Keep the dressing dry.');
    expect(n.doctorId, 'd1');
    expect(n.authorName, 'Tan Mei Ling');
    expect(n.edited, isFalse);
    expect(n.editorName, isNull);
    expect(n.createdAt, DateTime.utc(2026, 11, 10, 9));
    expect(n.notedAt, DateTime.utc(2026, 11, 10, 9));
  });

  test('edited by another doctor: author unchanged, editor and last-edit date kept', () {
    final n = DoctorNote.fromRecords(
      [row(updatedBy: 'd2', updated: '2026-11-12T15:30:00+00:00')],
      names,
    ).single;
    expect(n.authorName, 'Tan Mei Ling');
    expect(n.edited, isTrue);
    expect(n.updatedBy, 'd2');
    expect(n.editorName, 'Nurul Aina');
    expect(n.notedAt, DateTime.utc(2026, 11, 12, 15, 30));
  });

  test('a doctor with no readable or blank name gives a null name', () {
    final notes = DoctorNote.fromRecords(
      [row(doctorId: 'd9'), row(id: 'n2', woundId: 43, doctorId: 'd3')],
      {...names, 'd3': '   '},
    );
    expect(notes.map((n) => n.authorName), [null, null]);
  });

  test('skips rows without id, check, author or text', () {
    final notes = DoctorNote.fromRecords([
      row(id: null),
      row(woundId: null),
      row(doctorId: null),
      row(body: '  '),
      row(id: 'ok'),
    ], names);
    expect(notes.map((n) => n.id), ['ok']);
  });

  test('newest first; undated last', () {
    final notes = DoctorNote.fromRecords([
      row(id: 'old', created: '2026-10-01T00:00:00Z'),
      row(id: 'none', created: null),
      row(id: 'new', created: '2026-11-01T00:00:00Z'),
    ], names);
    expect(notes.map((n) => n.id), ['new', 'old', 'none']);
  });

  test('doctorIdsOf: authors and editors, once each', () {
    expect(
      DoctorNote.doctorIdsOf([row(), row(id: 'n2', updatedBy: 'd2'), row(id: 'n3', doctorId: 'd2')]),
      {'d1', 'd2'},
    );
  });
}
