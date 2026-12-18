import 'package:cloud_firestore/cloud_firestore.dart';

/// Hub firmware release published by the super admin: firmware/latest.
/// Written by scripts/publish_firmware.js. The hub reads the same doc itself
/// when it gets an ota_update command (it never takes a URL from the app).
class FirmwareRelease {
  const FirmwareRelease({
    required this.version,
    this.notes = '',
    this.size = 0,
    this.publishedAt,
  });

  final String    version;      // "2.2.0"
  final String    notes;        // what changed, shown to the owner
  final int       size;         // bytes
  final DateTime? publishedAt;

  factory FirmwareRelease.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return FirmwareRelease(
      version:     d['version'] as String? ?? '',
      notes:       d['notes']   as String? ?? '',
      size:        (d['size'] as num?)?.toInt() ?? 0,
      publishedAt: (d['publishedAt'] as Timestamp?)?.toDate(),
    );
  }

  /// True when this release is newer than the hub's [current] version.
  bool isNewerThan(String current) =>
      version.isNotEmpty && compareVersions(version, current) > 0;

  /// "2.10.1" vs "2.9.3" → 1. Same rule as the hub (otaCompareVersions).
  static int compareVersions(String a, String b) {
    List<int> parts(String v) => v
        .split(RegExp(r'[^0-9]+'))
        .where((s) => s.isNotEmpty)
        .map(int.parse)
        .toList();
    final x = parts(a), y = parts(b);
    for (var i = 0; i < 4; i++) {
      final p = i < x.length ? x[i] : 0, q = i < y.length ? y[i] : 0;
      if (p != q) return p < q ? -1 : 1;
    }
    return 0;
  }
}

/// OTA state the hub reports in status/current.otaState.
class OtaState {
  static const String none        = '';
  static const String downloading = 'downloading';
  static const String installing  = 'installing';
  static const String rebooting   = 'rebooting';
  static const String verifying   = 'verifying';    // new firmware running its self-test
  static const String success     = 'success';
  static const String failed      = 'failed';       // download / checksum / install failed, old firmware kept
  static const String rolledBack  = 'rolled_back';  // new firmware failed self-test, old firmware back

  /// Update still in progress (disable the Update button, show progress).
  static bool isBusy(String s) =>
      s == downloading || s == installing || s == rebooting || s == verifying;
}
