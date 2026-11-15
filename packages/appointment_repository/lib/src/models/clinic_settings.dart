import 'package:equatable/equatable.dart';

/// The clinic's details (single-row `clinic_settings` table, decision AP).
/// Read-only for the app; edited in the Supabase dashboard.
class ClinicSettings extends Equatable {
  const ClinicSettings({required this.name, this.address, this.phone, this.mapsUrl});

  final String name;
  final String? address;
  final String? phone;

  /// A Google Maps link for "Directions".
  final String? mapsUrl;

  factory ClinicSettings.fromDocument(Map<String, dynamic> doc) => ClinicSettings(
        name: doc['name'] as String,
        address: _clean(doc['address']),
        phone: _clean(doc['phone']),
        mapsUrl: _clean(doc['maps_url']),
      );

  static String? _clean(Object? value) {
    final s = (value as String?)?.trim();
    return (s == null || s.isEmpty) ? null : s;
  }

  @override
  List<Object?> get props => [name, address, phone, mapsUrl];
}
