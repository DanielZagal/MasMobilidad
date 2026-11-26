/// Module: platform/offline/p2p/android_nearby_transport.dart
/// Responsibility: Android `Google Nearby Connections API` adapter implementing
///   the pure-Dart [NearbyTransport] interface for Bluetooth / Wi-Fi Direct
///   offline peer exchange.
/// +Movilidad Spec Alignment:
///   - Section 2 & 3: Zero-internet peer discovery, connection handshake, and
///     `< 15 KB` byte-payload exchange using `Strategy.P2P_CLUSTER`.
/// Verification: Covered by `test/platform/offline/android_nearby_transport_test.dart`.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:mas_mobilidad/backend/backend.dart';
import 'package:nearby_connections/nearby_connections.dart';

/// Abstract gateway around `package:nearby_connections` for hardware-free
/// verification in unit tests.
abstract interface class NearbyConnectionsGateway {
  Future<bool> startAdvertising(
    String userNickName,
    Strategy strategy, {
    required String serviceId,
    required OnConnectionInitiated onConnectionInitiated,
    required OnConnectionResult onConnectionResult,
    required OnDisconnected onDisconnected,
  });

  Future<bool> startDiscovery(
    String userNickName,
    Strategy strategy, {
    required String serviceId,
    required OnEndpointFound onEndpointFound,
    required OnEndpointLost onEndpointLost,
  });

  Future<bool> requestConnection(
    String userNickName,
    String endpointId, {
    required OnConnectionInitiated onConnectionInitiated,
    required OnConnectionResult onConnectionResult,
    required OnDisconnected onDisconnected,
  });

  Future<bool> acceptConnection(
    String endpointId, {
    required OnPayloadReceived onPayloadReceived,
  });

  Future<void> sendBytesPayload(String endpointId, Uint8List bytes);
  Future<void> stopAdvertising();
  Future<void> stopDiscovery();
  Future<void> stopAllEndpoints();
}

/// Default production [NearbyConnectionsGateway] backed by [Nearby].
class PluginNearbyConnectionsGateway implements NearbyConnectionsGateway {
  final Nearby _nearby;

  PluginNearbyConnectionsGateway({Nearby? nearby})
      : _nearby = nearby ?? Nearby();

  @override
  Future<bool> startAdvertising(
    String userNickName,
    Strategy strategy, {
    required String serviceId,
    required OnConnectionInitiated onConnectionInitiated,
    required OnConnectionResult onConnectionResult,
    required OnDisconnected onDisconnected,
  }) {
    return _nearby.startAdvertising(
      userNickName,
      strategy,
      serviceId: serviceId,
      onConnectionInitiated: onConnectionInitiated,
      onConnectionResult: onConnectionResult,
      onDisconnected: onDisconnected,
    );
  }

  @override
  Future<bool> startDiscovery(
    String userNickName,
    Strategy strategy, {
    required String serviceId,
    required OnEndpointFound onEndpointFound,
    required OnEndpointLost onEndpointLost,
  }) {
    return _nearby.startDiscovery(
      userNickName,
      strategy,
      serviceId: serviceId,
      onEndpointFound: onEndpointFound,
      onEndpointLost: onEndpointLost,
    );
  }

  @override
  Future<bool> requestConnection(
    String userNickName,
    String endpointId, {
    required OnConnectionInitiated onConnectionInitiated,
    required OnConnectionResult onConnectionResult,
    required OnDisconnected onDisconnected,
  }) {
    return _nearby.requestConnection(
      userNickName,
      endpointId,
      onConnectionInitiated: onConnectionInitiated,
      onConnectionResult: onConnectionResult,
      onDisconnected: onDisconnected,
    );
  }

  @override
  Future<bool> acceptConnection(
    String endpointId, {
    required OnPayloadReceived onPayloadReceived,
  }) {
    // Note: nearby_connections 4.3.0 names this parameter `onPayLoadRecieved`.
    return _nearby.acceptConnection(
      endpointId,
      onPayLoadRecieved: onPayloadReceived,
    );
  }

  @override
  Future<void> sendBytesPayload(String endpointId, Uint8List bytes) =>
      _nearby.sendBytesPayload(endpointId, bytes);

  @override
  Future<void> stopAdvertising() => _nearby.stopAdvertising();

  @override
  Future<void> stopDiscovery() => _nearby.stopDiscovery();

  @override
  Future<void> stopAllEndpoints() => _nearby.stopAllEndpoints();
}

/// Android [NearbyTransport] adapter using `Strategy.P2P_CLUSTER` over
/// Bluetooth and Wi-Fi Direct.
class AndroidNearbyTransport implements NearbyTransport {
  @override
  final String localEndpointId;

  final NearbyConnectionsGateway _gateway;
  final int _maxPayloadBytes;
  final void Function(String message)? _onLog;

  final StreamController<P2pIncomingPacket> _incomingController =
      StreamController<P2pIncomingPacket>.broadcast();
  final Set<String> _connectedPeers = {};
  final Set<String> _pendingPeers = {};

  String? _activeServiceId;
  bool _disposed = false;

  AndroidNearbyTransport({
    required this.localEndpointId,
    NearbyConnectionsGateway? gateway,
    this._maxPayloadBytes = 15360,
    this._onLog,
  }) : _gateway = gateway ?? PluginNearbyConnectionsGateway();

  @override
  Stream<P2pIncomingPacket> get incomingPackets => _incomingController.stream;

  @override
  Set<String> get connectedPeers => Set.unmodifiable(_connectedPeers);

  @override
  Future<void> startAdvertising(String serviceId) async {
    _activeServiceId = serviceId;
    try {
      await _gateway.startAdvertising(
        localEndpointId,
        Strategy.P2P_CLUSTER,
        serviceId: serviceId,
        onConnectionInitiated: _handleConnectionInitiated,
        onConnectionResult: _handleConnectionResult,
        onDisconnected: _handleDisconnected,
      );
    } catch (e) {
      throw P2pTransferException(
        'Failed to start Nearby advertising for "$serviceId"',
        cause: e,
      );
    }
  }

  @override
  Future<void> startDiscovery(String serviceId) async {
    _activeServiceId = serviceId;
    try {
      await _gateway.startDiscovery(
        localEndpointId,
        Strategy.P2P_CLUSTER,
        serviceId: serviceId,
        onEndpointFound: (endpointId, endpointName, foundServiceId) {
          if (_activeServiceId != null &&
              foundServiceId != _activeServiceId) {
            return;
          }
          if (_connectedPeers.contains(endpointId) ||
              _pendingPeers.contains(endpointId)) {
            return;
          }
          _pendingPeers.add(endpointId);
          unawaited(
            _requestConnectionSafe(endpointId),
          );
        },
        onEndpointLost: (endpointId) {
          if (endpointId != null) {
            _pendingPeers.remove(endpointId);
          }
        },
      );
    } catch (e) {
      throw P2pTransferException(
        'Failed to start Nearby discovery for "$serviceId"',
        cause: e,
      );
    }
  }

  Future<void> _requestConnectionSafe(String endpointId) async {
    try {
      await _gateway.requestConnection(
        localEndpointId,
        endpointId,
        onConnectionInitiated: _handleConnectionInitiated,
        onConnectionResult: _handleConnectionResult,
        onDisconnected: _handleDisconnected,
      );
    } catch (e) {
      _pendingPeers.remove(endpointId);
      _onLog?.call('Nearby requestConnection failed for $endpointId: $e');
    }
  }

  void _handleConnectionInitiated(
    String endpointId,
    ConnectionInfo connectionInfo,
  ) {
    // Automatically accept peers running +Movilidad on the same service ID so
    // non-verbal / icon-only users never have to confirm raw PIN dialogs.
    unawaited(
      _gateway
          .acceptConnection(
            endpointId,
            onPayloadReceived: _handlePayloadReceived,
          )
          .catchError((Object e) {
        _pendingPeers.remove(endpointId);
        _onLog?.call('Nearby acceptConnection failed for $endpointId: $e');
        return false;
      }),
    );
  }

  void _handleConnectionResult(String endpointId, Status status) {
    _pendingPeers.remove(endpointId);
    if (status == Status.CONNECTED) {
      _connectedPeers.add(endpointId);
    } else {
      _connectedPeers.remove(endpointId);
      _onLog?.call('Nearby connection with $endpointId ended with $status');
    }
  }

  void _handleDisconnected(String endpointId) {
    _pendingPeers.remove(endpointId);
    _connectedPeers.remove(endpointId);
  }

  void _handlePayloadReceived(String endpointId, Payload payload) {
    if (_disposed || payload.type != PayloadType.BYTES) {
      return;
    }
    final bytes = payload.bytes;
    if (bytes == null || bytes.isEmpty) {
      return;
    }
    _incomingController.add(
      P2pIncomingPacket(
        senderEndpointId: endpointId,
        bytes: Uint8List.fromList(bytes),
        receivedAtEpochMs: DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }

  @override
  Future<void> broadcastBytes(Uint8List bytes) async {
    if (_disposed) {
      return;
    }
    if (bytes.length >= _maxPayloadBytes) {
      throw PayloadTooLargeException(
        'Nearby P2P broadcast refused: ${bytes.length} bytes '
        '(must be < $_maxPayloadBytes bytes).',
        actualBytes: bytes.length,
        maxBytes: _maxPayloadBytes,
      );
    }

    for (final peerId in _connectedPeers.toList(growable: false)) {
      try {
        await _gateway.sendBytesPayload(peerId, bytes);
      } catch (e) {
        _onLog?.call('Failed sending P2P bytes to $peerId: $e');
      }
    }
  }

  @override
  Future<void> stopAll() async {
    _activeServiceId = null;
    _pendingPeers.clear();
    _connectedPeers.clear();
    await _gateway.stopAdvertising();
    await _gateway.stopDiscovery();
    await _gateway.stopAllEndpoints();
  }

  @override
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    await stopAll();
    _disposed = true;
    await _incomingController.close();
  }
}
