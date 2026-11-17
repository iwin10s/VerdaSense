import 'package:appointment_repository/appointment_repository.dart';
import 'package:url_launcher/url_launcher.dart';

/// Where the appointment actions go (decision AQ). Each returns null when
/// there's nothing to open, and the screen then hides that action.

/// The Meet link of a video call.
Uri? joinCallUri(Appointment a) {
  if (a.type != AppointmentType.video) return null;
  final link = a.meetLink?.trim();
  if (link == null || link.isEmpty) return null;
  return Uri.tryParse(link);
}

/// Directions for an in-clinic appointment: the clinic's maps link, else a
/// Google Maps search for the address (the appointment's copy first, then
/// the clinic's).
Uri? directionsUri(Appointment a, ClinicSettings? clinic) {
  if (a.type != AppointmentType.inClinic) return null;
  final mapsUrl = clinic?.mapsUrl;
  if (mapsUrl != null) {
    final uri = Uri.tryParse(mapsUrl);
    if (uri != null) return uri;
  }
  final address = _clean(a.location) ?? _clean(clinic?.address);
  if (address == null) return null;
  return Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': address});
}

/// A phone call to the clinic (digits and a leading + only).
Uri? callClinicUri(ClinicSettings? clinic) {
  final phone = clinic?.phone?.replaceAll(RegExp(r'[^0-9+]'), '');
  if (phone == null || phone.isEmpty) return null;
  return Uri(scheme: 'tel', path: phone);
}

/// Opens [uri] outside the app. False when nothing could open it.
Future<bool> openAppointmentLink(Uri uri) async {
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

String? _clean(String? s) => (s == null || s.trim().isEmpty) ? null : s.trim();
