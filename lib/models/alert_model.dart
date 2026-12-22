import 'package:cloud_firestore/cloud_firestore.dart';
import '../app_constants.dart';

class AlertModel {
  const AlertModel({
    required this.id,
    required this.deviceId,
    required this.alertType,
    required this.status,
    required this.createdAt,
    this.message,
    this.acknowledgedAt,
    this.resolvedAt,
    this.level,
    this.motorAmps,
    this.timeApprox = false,
    this.cleared    = false,
    this.clearedAt,
  });

  final String    id;
  final String    deviceId;
  final String    alertType;
  final String    status;
  final DateTime  createdAt;
  final String?   message;
  final DateTime? acknowledgedAt;
  final DateTime? resolvedAt;
  final int?      level;
  final double?   motorAmps;
  /// Hub had no real clock yet when this was recorded, so the time is a guess.
  final bool      timeApprox;
  /// Owner cleared it from their Alerts list (clearedByOwner). The doc stays
  /// in Firestore for history and the super admin. Only resolved alerts.
  final bool      cleared;
  final DateTime? clearedAt;

  bool get isActive       => status == AppConstants.alertActive;
  bool get isAcknowledged => status == AppConstants.alertAcknowledged;
  bool get isResolved     => status == AppConstants.alertResolved;

  factory AlertModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
    String deviceId,
  ) {
    final d = doc.data() ?? {};
    return AlertModel(
      id:              doc.id,
      deviceId:        deviceId,
      alertType:       d['alertType']  as String? ?? 'unknown',
      status:          d['status']     as String? ?? AppConstants.alertActive,
      createdAt:       (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      message:         d['message']    as String?,
      acknowledgedAt:  (d['acknowledgedAt'] as Timestamp?)?.toDate(),
      resolvedAt:      (d['resolvedAt']     as Timestamp?)?.toDate(),
      level:           (d['waterLevelPercent'] as num?)?.toInt(),
      motorAmps:       (d['motorCurrentAmps'] as num?)?.toDouble(),
      timeApprox:      d['timeApprox'] as bool? ?? false,
      cleared:         d['clearedByOwner'] as bool? ?? false,
      clearedAt:       (d['clearedAt'] as Timestamp?)?.toDate(),
    );
  }
}
