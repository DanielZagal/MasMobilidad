/// Module: models/barrier_report.dart
/// Responsibility: Offline citizen architectural barrier report and WebP
///   photographic evidence metadata models.
/// +Movilidad Spec Alignment:
///   - Section 2 & 6: Captures iconographic barrier reports, community
///     confirmations, mobility profile context, and compressed WebP evidence.
/// Verification: Covered by `test/backend/storage_test.dart`,
///   `test/backend/routing_categorizer_test.dart`, and
///   `test/backend/gemini_and_async_sync_test.dart`.
library;

import '../core/app_config.dart';
import '../core/mobility_profile.dart';
import 'geo_coordinate.dart';

/// Synchronization lifecycle state for a local barrier report.
enum SyncStatus {
  pendingLocal('PENDING_LOCAL'),
  sharedP2p('SHARED_P2P'),
  syncedCloud('SYNCED_CLOUD'),
  rejectedByAudit('REJECTED_BY_AUDIT');

  final String wireCode;
  const SyncStatus(this.wireCode);

  static SyncStatus fromWireCode(String code) {
    for (final value in SyncStatus.values) {
      if (value.wireCode == code) {
        return value;
      }
    }
    throw InvalidContractException(
      'Unknown SyncStatus: "$code"',
      validationErrors: ['INVALID_SYNC_STATUS:$code'],
    );
  }
}

/// Metadata (and optional base64 payload) for WebP photographic evidence.
class PhotoEvidence {
  final String evidenceId;
  final String localFilePath;
  final int byteSize;
  final int widthPx;
  final int heightPx;
  final String checksumHex;
  final String mimeType;

  /// Optional base64-encoded WebP bytes attached during Gemini multimodal sync.
  final String? base64Data;

  const PhotoEvidence({
    required this.evidenceId,
    required this.localFilePath,
    required this.byteSize,
    required this.widthPx,
    required this.heightPx,
    required this.checksumHex,
    this.mimeType = 'image/webp',
    this.base64Data,
  });

  Map<String, Object?> toJson() => {
        'evidence_id': evidenceId,
        'local_file_path': localFilePath,
        'byte_size': byteSize,
        'width_px': widthPx,
        'height_px': heightPx,
        'checksum_hex': checksumHex,
        'mime_type': mimeType,
        if (base64Data != null) 'base64_data': base64Data,
      };

  factory PhotoEvidence.fromJson(Map<String, dynamic> json) {
    final id = json['evidence_id'];
    final path = json['local_file_path'];
    final bytes = json['byte_size'];
    final w = json['width_px'];
    final h = json['height_px'];
    final checksum = json['checksum_hex'];
    final mime = json['mime_type'];
    if (id is! String ||
        path is! String ||
        bytes is! int ||
        w is! int ||
        h is! int ||
        checksum is! String) {
      throw InvalidContractException(
        'Malformed PhotoEvidence JSON',
        validationErrors: const ['MALFORMED_PHOTO_EVIDENCE'],
      );
    }
    return PhotoEvidence(
      evidenceId: id,
      localFilePath: path,
      byteSize: bytes,
      widthPx: w,
      heightPx: h,
      checksumHex: checksum,
      mimeType: mime is String ? mime : 'image/webp',
      base64Data: json['base64_data'] as String?,
    );
  }
}

/// Offline iconographic barrier report recorded by a user or peer.
class BarrierReport {
  final String reportId;
  final String routeId;
  final GeoCoordinate coordinate;
  final String barrierIconCode;
  final String severityIconCode;
  final MobilityProfile profile;
  final double estimatedClearanceMeters;
  final double? slopePercent;
  final double? stepHeightCm;
  final int confirmationsCount;
  final PhotoEvidence? photoEvidence;
  final int createdAtEpochMs;
  final SyncStatus syncStatus;

  const BarrierReport({
    required this.reportId,
    required this.routeId,
    required this.coordinate,
    required this.barrierIconCode,
    required this.severityIconCode,
    required this.profile,
    required this.estimatedClearanceMeters,
    this.slopePercent,
    this.stepHeightCm,
    this.confirmationsCount = 1,
    this.photoEvidence,
    required this.createdAtEpochMs,
    this.syncStatus = SyncStatus.pendingLocal,
  });

  BarrierReport copyWith({
    int? confirmationsCount,
    SyncStatus? syncStatus,
    PhotoEvidence? photoEvidence,
  }) {
    return BarrierReport(
      reportId: reportId,
      routeId: routeId,
      coordinate: coordinate,
      barrierIconCode: barrierIconCode,
      severityIconCode: severityIconCode,
      profile: profile,
      estimatedClearanceMeters: estimatedClearanceMeters,
      slopePercent: slopePercent,
      stepHeightCm: stepHeightCm,
      confirmationsCount: confirmationsCount ?? this.confirmationsCount,
      photoEvidence: photoEvidence ?? this.photoEvidence,
      createdAtEpochMs: createdAtEpochMs,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }

  Map<String, Object?> toJson() => {
        'report_id': reportId,
        'ruta_id': routeId,
        'coord': coordinate.toJson(),
        'icono_barrera': barrierIconCode,
        'icono_severidad': severityIconCode,
        'perfil_motriz': profile.wireCode,
        'ancho_libre_metros': estimatedClearanceMeters,
        if (slopePercent != null) 'pendiente_porcentaje': slopePercent,
        if (stepHeightCm != null) 'altura_escalon_cm': stepHeightCm,
        'confirmaciones': confirmationsCount,
        if (photoEvidence != null) 'evidencia_webp': photoEvidence!.toJson(),
        'created_at': createdAtEpochMs,
        'sync_status': syncStatus.wireCode,
      };

  factory BarrierReport.fromJson(Map<String, dynamic> json) {
    final reportId = json['report_id'];
    final routeId = json['ruta_id'];
    final coordRaw = json['coord'];
    final barrier = json['icono_barrera'];
    final severity = json['icono_severidad'];
    final profileRaw = json['perfil_motriz'];
    final clearance = json['ancho_libre_metros'];
    final confirmations = json['confirmaciones'];
    final createdAt = json['created_at'];
    final statusRaw = json['sync_status'];

    if (reportId is! String ||
        routeId is! String ||
        coordRaw is! Map ||
        barrier is! String ||
        severity is! String ||
        profileRaw is! String ||
        clearance is! num ||
        createdAt is! int ||
        statusRaw is! String) {
      throw InvalidContractException(
        'Malformed BarrierReport JSON',
        validationErrors: const ['MALFORMED_BARRIER_REPORT'],
      );
    }

    final evidenceRaw = json['evidencia_webp'];
    return BarrierReport(
      reportId: reportId,
      routeId: routeId,
      coordinate: GeoCoordinate.fromJson(Map<String, dynamic>.from(coordRaw)),
      barrierIconCode: barrier,
      severityIconCode: severity,
      profile: MobilityProfile.fromWireCode(profileRaw),
      estimatedClearanceMeters: clearance.toDouble(),
      slopePercent: (json['pendiente_porcentaje'] as num?)?.toDouble(),
      stepHeightCm: (json['altura_escalon_cm'] as num?)?.toDouble(),
      confirmationsCount: confirmations is int ? confirmations : 1,
      photoEvidence: evidenceRaw is Map
          ? PhotoEvidence.fromJson(Map<String, dynamic>.from(evidenceRaw))
          : null,
      createdAtEpochMs: createdAt,
      syncStatus: SyncStatus.fromWireCode(statusRaw),
    );
  }
}
