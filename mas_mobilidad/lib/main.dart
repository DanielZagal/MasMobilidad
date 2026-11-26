/// Module: main.dart
/// Responsibility: Application entry point and root [MasMobilidadApp] shell
///   wiring [AppController], high-contrast [MasMobilidadTheme], and
///   [IconMapScreen].
/// +Movilidad Spec Alignment:
///   - Section 2, 3, 4 & 5: Thin UI shell over offline-first backend and
///     100% icon-driven MapLibre + PMTiles interface.
/// Verification: Covered by `test/widget_test.dart`.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import 'app/app_controller.dart';
import 'app/app_theme.dart';
import 'app/icon_map_screen.dart';

/// Launches the +Movilidad Flutter application.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MasMobilidadApp());
}

/// Root widget hosting the [AppController] lifecycle and reactive high-contrast
/// [MaterialApp].
class MasMobilidadApp extends StatefulWidget {
  /// Optional pre-configured [AppController] injected by tests.
  final AppController? controller;

  /// Optional custom map widget builder injected by widget tests.
  final MapViewBuilder? mapBuilder;

  /// Creates the root [MasMobilidadApp] shell.
  const MasMobilidadApp({
    super.key,
    this.controller,
    this.mapBuilder,
  });

  @override
  State<MasMobilidadApp> createState() => _MasMobilidadAppState();
}

class _MasMobilidadAppState extends State<MasMobilidadApp> {
  late final AppController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    final injected = widget.controller;
    if (injected != null) {
      _controller = injected;
      _ownsController = false;
      if (!_controller.isInitializing &&
          _controller.mapStyleJson == null &&
          !_controller.hasError) {
        unawaited(_controller.initialize());
      }
    } else {
      _controller = AppController();
      _ownsController = true;
      unawaited(_controller.initialize());
    }
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: MasMobilidadTheme.build(_controller.palette),
          home: IconMapScreen(
            controller: _controller,
            mapBuilder: widget.mapBuilder,
          ),
        );
      },
    );
  }
}
