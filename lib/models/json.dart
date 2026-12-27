import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:latlong2/latlong.dart';

typedef Json = Map<String, dynamic>;

/// Safe readers for Firestore data.
extension JsonReader on Json {
  String str(String key) => (this[key] as String?) ?? '';
  String? strOrNull(String key) => this[key] as String?;
  int integer(String key) => (this[key] as num?)?.toInt() ?? 0;

  /// Server timestamps are briefly null in local snapshots.
  DateTime? date(String key) => (this[key] as Timestamp?)?.toDate();

  LatLng? point(String key) {
    final p = this[key];
    return p is GeoPoint ? LatLng(p.latitude, p.longitude) : null;
  }
}

GeoPoint? toGeoPoint(LatLng? p) =>
    p == null ? null : GeoPoint(p.latitude, p.longitude);
