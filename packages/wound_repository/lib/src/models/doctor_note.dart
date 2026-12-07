/// A clinic doctor's note on one check (`doctor_notes`, one per check).
/// Written on the VerdaSense Clinic website; the patient app only reads it.
///
/// [authorName] and [editorName] are the stored display names, without a
/// "Dr." prefix; null when the doctor's row can't be read.
class DoctorNote {
  const DoctorNote({
    required this.id,
    required this.woundId,
    required this.body,
    required this.doctorId,
    this.authorName,
    this.updatedBy,
    this.editorName,
    this.createdAt,
    this.updatedAt,
  });

  final String id;

  /// The check (`wounds.id`, as text, like `WoundImageModel.id`).
  final String woundId;
  final String body;

  /// Who wrote the note (`doctor_id`); never changes.
  final String doctorId;
  final String? authorName;

  /// Who last edited it (`updated_by`); null until the first edit.
  final String? updatedBy;
  final String? editorName;
  final DateTime? createdAt;

  /// Last edit, or the creation time for a note never edited.
  final DateTime? updatedAt;

  /// True once any doctor has edited the note.
  bool get edited => updatedBy != null;

  /// The date of the text as it reads now (last edit, else creation).
  DateTime? get notedAt => updatedAt ?? createdAt;

  /// Maps `doctor_notes` rows to notes, newest first. [doctorNames] maps a
  /// doctor's user id to their display name (`doctors.display_name`). Rows
  /// without an id, check, author or text are skipped.
  static List<DoctorNote> fromRecords(
    List<Map<String, dynamic>> rows,
    Map<String, String> doctorNames,
  ) {
    final notes = <DoctorNote>[];
    for (final row in rows) {
      final id = row['id']?.toString();
      final woundId = row['wound_id']?.toString();
      final doctorId = row['doctor_id']?.toString();
      final body = row['body']?.toString();
      if (id == null || woundId == null || doctorId == null || body == null || body.trim().isEmpty) {
        continue;
      }
      final updatedBy = row['updated_by']?.toString();
      notes.add(DoctorNote(
        id: id,
        woundId: woundId,
        body: body,
        doctorId: doctorId,
        authorName: _name(doctorNames[doctorId]),
        updatedBy: updatedBy,
        editorName: updatedBy == null ? null : _name(doctorNames[updatedBy]),
        createdAt: _date(row['created_at']),
        updatedAt: _date(row['updated_at']),
      ));
    }
    notes.sort((a, b) {
      final x = a.createdAt, y = b.createdAt;
      if (x == null && y == null) return 0;
      if (x == null) return 1;
      if (y == null) return -1;
      return y.compareTo(x);
    });
    return notes;
  }

  /// The doctor ids whose names [rows] need (authors and editors).
  static Set<String> doctorIdsOf(List<Map<String, dynamic>> rows) => {
        for (final row in rows) ...[
          if (row['doctor_id'] != null) row['doctor_id'].toString(),
          if (row['updated_by'] != null) row['updated_by'].toString(),
        ],
      };

  static String? _name(String? value) {
    final v = value?.trim();
    return (v == null || v.isEmpty) ? null : v;
  }

  static DateTime? _date(dynamic value) {
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is DoctorNote &&
      other.id == id &&
      other.woundId == woundId &&
      other.body == body &&
      other.doctorId == doctorId &&
      other.authorName == authorName &&
      other.updatedBy == updatedBy &&
      other.editorName == editorName &&
      other.createdAt == createdAt &&
      other.updatedAt == updatedAt;

  @override
  int get hashCode =>
      Object.hash(id, woundId, body, doctorId, authorName, updatedBy, editorName, createdAt, updatedAt);
}
