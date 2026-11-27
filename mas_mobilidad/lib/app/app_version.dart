/// Module: app/app_version.dart
/// Responsibility: Single source of truth for the displayed +Movilidad build
///   version badge shown in the top-left HUD.
/// +Movilidad Spec Alignment:
///   - Section 4 & 5: Numeric-only compact version tag (`v0.7.0`) with zero
///     prose text.
library;

/// Application version constants rendered in the HUD.
abstract final class AppVersion {
  /// Compact semantic version label displayed in the top-left HUD pill.
  static const String label = 'v0.7.0';
}
