/// Module: p2p/p2p_sync_manager.dart
/// Responsibility: Peer-to-peer `< 15 KB` route accessibility payload exchange,
///   validation, deduplication, and conflict-free merge into local storage.
/// +Movilidad Spec Alignment:
///   - Section 2 & 3: Community sharing without internet or mobile data over
///     `Nearby Connections` using strict `< 15 KB` JSON packets.
/// Verification: Covered by `test/backend/p2p_sync_test.dart`.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import '../core/app_config.dart';
import '../media/webp_evidence_processor.dart';
import '../models/payload_validator.dart';
import '../models/route_accessibility_payload.dart';
import '../storage/local_store.dart';
import 'p2p_transport.dart';

/// Diagnostic counters tracking P2P exchange activity.
class P2pSyncStats {
  int sentCount = 0;
  int receivedAcceptedCount = 0;
  int receivedDuplicateCount = 0;
  int receivedRejectedCount = 0;
}

/// Coordinates offline P2P broadcasting and ingestion of route payloads.
class P2pSyncManager {
  final LocalDatabaseRepository _repository;
  final NearbyTransport _transport;
  final PayloadValidator _validator;
  final String serviceId;
  final void Function(String message)? _onLog;

  /// Tracks FNV-1a hashes of already-processed payload JSON strings to prevent
  /// gossip loops across mesh peers.
  final Set<String> _seenPayloadDigests = {};
  final P2pSyncStats stats = P2pSyncStats();

  StreamSubscription<P2pIncomingPacket>? _subscription;

  P2pSyncManager({
    required this._repository,
    required this._transport,
    this._validator = const PayloadValidator(),
    this.serviceId = 'com.masmovilidad.p2p',
    this._onLog,
  });

  /// Starts P2P advertising, discovery, and packet ingestion.
  Future<void> start() async {
    _subscription ??= _transport.incomingPackets.listen(_handleIncomingPacket);
    await _transport.startAdvertising(serviceId);
    await _transport.startDiscovery(serviceId);
  }

  /// Validates [payload] against the `< 15 KB` contract and broadcasts it to
  /// all connected nearby peers.
  Future<void> broadcastRoutePayload(RouteAccessibilityPayload payload) async {
    _validator.validateOrThrow(payload);
    final compactJson = payload.toCompactJsonString();
    final bytes = Uint8List.fromList(utf8.encode(compactJson));

    // Record digest so echoed packets from peers are ignored as duplicates.
    _seenPayloadDigests.add(WebpEvidenceProcessor.computeFnv1a64Hex(bytes));
    await _transport.broadcastBytes(bytes);
    stats.sentCount++;
  }

  Future<void> _handleIncomingPacket(P2pIncomingPacket packet) async {
    try {
      if (packet.bytes.length >= _validator.maxBytes) {
        stats.receivedRejectedCount++;
        _onLog?.call(
          'Rejected oversize P2P packet (${packet.bytes.length} bytes) '
          'from ${packet.senderEndpointId}',
        );
        return;
      }

      final digest = WebpEvidenceProcessor.computeFnv1a64Hex(packet.bytes);
      if (_seenPayloadDigests.contains(digest)) {
        stats.receivedDuplicateCount++;
        return;
      }

      final rawJson = utf8.decode(packet.bytes);
      final incoming = RouteAccessibilityPayload.fromJsonString(rawJson);
      _validator.validateOrThrow(incoming);

      _seenPayloadDigests.add(digest);

      final existing = await _repository.getRoutePayload(
        incoming.routeId,
        profile: incoming.mobilityProfile,
      );

      if (_shouldAcceptIncoming(existing, incoming)) {
        await _repository.saveRoutePayload(incoming);
        stats.receivedAcceptedCount++;
      } else {
        stats.receivedDuplicateCount++;
      }
    } on BackendException catch (e) {
      stats.receivedRejectedCount++;
      _onLog?.call('Rejected invalid P2P payload: ${e.message}');
    } on FormatException catch (e) {
      stats.receivedRejectedCount++;
      _onLog?.call('Rejected malformed UTF-8 P2P packet: ${e.message}');
    }
  }

  /// Deterministic merge rule:
  /// 1. Accept if no local copy exists.
  /// 2. Accept if incoming escalates severity (e.g., A -> B/C) with >= 0.70
  ///    confidence so newly blocked routes propagate immediately.
  /// 3. Otherwise accept if incoming has strictly higher confidence.
  bool _shouldAcceptIncoming(
    RouteAccessibilityPayload? existing,
    RouteAccessibilityPayload incoming,
  ) {
    if (existing == null) {
      return true;
    }
    if (incoming.category.priorityWeight > existing.category.priorityWeight &&
        incoming.confidenceScore >= 0.70) {
      return true;
    }
    if (incoming.confidenceScore > existing.confidenceScore) {
      return true;
    }
    return false;
  }

  /// Stops P2P listening and tears down Nearby Connections sessions.
  Future<void> stop() async {
    await _subscription?.cancel();
    _subscription = null;
    await _transport.stopAll();
  }
}
