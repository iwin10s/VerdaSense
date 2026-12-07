import 'package:verdasense/components/components.dart';
import 'package:wound_repository/wound_repository.dart';

/// Doctor notes → component values, in one place (like area_mapping.dart),
/// shared by the check view (Latest) and Progress. Not in a BLoC and not in
/// lib/components/.

/// A check with a doctor's note has been reviewed; without one it awaits
/// review.
ReviewStatus reviewStatusOf(DoctorNote? note) =>
    note == null ? ReviewStatus.awaitingReview : ReviewStatus.reviewed;

/// The name shown with a note and its chip: always the **author**, even
/// after another doctor edits it (owner decision A, 7 Dec 2026; plan §3
/// decision 3, the website's "Signed by"). Components add "Dr." via
/// formatDoctorName and hide the name when this is null.
String? reviewerNameOf(DoctorNote? note) => note?.authorName;

/// The date shown on a note: its last edit, so it matches the text the
/// patient reads (owner decision A).
DateTime? noteDateOf(DoctorNote note) => note.notedAt;
