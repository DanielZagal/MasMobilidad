/// Module: p2p/p2p_transport.dart
/// Responsibility: Abstract Nearby Connections transport interface plus a
///   pure-Dart in-memory [LoopbackNearbyMesh] for deterministic multi-device
///   offline P2P testing.
/// +Movilidad Spec Alignment:
///   - Section 2 & 3: Mirrors `Google Nearby Connections API` (Bluetooth /
///     Wi-Fi Direct) advertising, discovery, and byte-frame exchange.
/// Verification: Covered by `test/backend/p2p_sync_test.dart`.
library;

import 'dart:async';
import 'dart:typed_data';

/// Raw byte frame received from a nearby peer device.
class P2pIncomingPacket {
  final String senderEndpointId;
  final Uint8List bytes;
  final int receivedAtEpochMs;

  const P2pIncomingPacket({
    required this.senderEndpointId,
    required this.bytes,
    required this.receivedAtEpochMs,
  });
}

/// Platform-agnostic Nearby Connections P2P transport contract.
///
/// Android platform code will implement this via `Google Nearby Connections API`,
/// while pure-Dart tests and simulations use [LoopbackNearbyTransport].
abstract interface class NearbyTransport {
  String get localEndpointId;
  Stream<P2pIncomingPacket> get incomingPackets;
  Set<String> get connectedPeers;

  Future<void> startAdvertising(String serviceId);
  Future<void> startDiscovery(String serviceId);
  Future<void> broadcastBytes(Uint8List bytes);
  Future<void> stopAll();
  Future<void> dispose();
}

/// In-memory virtual radio mesh connecting multiple [LoopbackNearbyTransport]
/// instances in tests without Bluetooth/Wi-Fi hardware.
class LoopbackNearbyMesh {
  final Map<String, LoopbackNearbyTransport> _peers = {};

  /// Creates and registers a peer endpoint in this simulated mesh.
  LoopbackNearbyTransport createPeer(String endpointId) {
    final peer = LoopbackNearbyTransport._(endpointId, this);
    _peers[endpointId] = peer;
    return peer;
  }

  void _refreshLinksFor(LoopbackNearbyTransport actor) {
    final serviceId = actor._activeServiceId;
    if (serviceId == null) {
      return;
    }
    for (final other in _peers.values) {
      if (other.localEndpointId == actor.localEndpointId) {
        continue;
      }
      if (other._activeServiceId == serviceId &&
          (actor._isAdvertising || other._isAdvertising) &&
          (actor._isDiscovering || other._isDiscovering)) {
        actor._connectedPeers.add(other.localEndpointId);
        other._connectedPeers.add(actor.localEndpointId);
      }
    }
  }

  void _deliver(LoopbackNearbyTransport sender, Uint8List bytes) {
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final peerId in sender._connectedPeers) {
      final target = _peers[peerId];
      if (target != null && !target._disposed) {
        target._controller.add(
          P2pIncomingPacket(
            senderEndpointId: sender.localEndpointId,
            bytes: Uint8List.fromList(bytes),
            receivedAtEpochMs: now,
          ),
        );
      }
    }
  }
}

/// Simulated [NearbyTransport] attached to a [LoopbackNearbyMesh].
class LoopbackNearbyTransport implements NearbyTransport {
  @override
  final String localEndpointId;

  final LoopbackNearbyMesh _mesh;
  final StreamController<P2pIncomingPacket> _controller =
      StreamController<P2pIncomingPacket>.broadcast();
  final Set<String> _connectedPeers = {};

  String? _activeServiceId;
  bool _isAdvertising = false;
  bool _isDiscovering = false;
  bool _disposed = false;

  LoopbackNearbyTransport._(this.localEndpointId, this._mesh);

  @override
  Stream<P2pIncomingPacket> get incomingPackets => _controller.stream;

  @override
  Set<String> get connectedPeers => Set.unmodifiable(_connectedPeers);

  @override
  Future<void> startAdvertising(String serviceId) async {
    _activeServiceId = serviceId;
    _isAdvertising = true;
    _mesh._refreshLinksFor(this);
  }

  @override
  Future<void> startDiscovery(String serviceId) async {
    _activeServiceId = serviceId;
    _isDiscovering = true;
    _mesh._refreshLinksFor(this);
  }

  @override
  Future<void> broadcastBytes(Uint8List bytes) async {
    if (_disposed) {
      return;
    }
    _mesh._deliver(this, bytes);
  }

  @override
  Future<void> stopAll() async {
    _isAdvertising = false;
    _isDiscovering = false;
    _activeServiceId = null;
    for (final peerId in _connectedPeers.toList()) {
      _mesh._peers[peerId]?._connectedPeers.remove(localEndpointId);
    }
    _connectedPeers.clear();
  }

  @override
  Future<void> dispose() async {
    await stopAll();
    _disposed = true;
    await _controller.close();
  }
}
