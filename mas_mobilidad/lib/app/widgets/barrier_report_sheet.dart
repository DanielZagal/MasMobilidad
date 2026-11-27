/// Module: app/widgets/barrier_report_sheet.dart
/// Responsibility: 100% icon-driven modal bottom sheet for submitting
///   architectural barrier reports at a precise pinned coordinate with
///   severity, numeric clearance/slope/step steppers, and live Android
///   camera/gallery photo capture compressed to WebP.
/// +Movilidad Spec Alignment:
///   - Section 2, 4, 5 & 6: Captures standardized barrier & severity
///     pictograms, numeric physical measurements, and real WebP photographic
///     evidence without prose text.
/// Verification: Covered by `test/widget_test.dart`.
library;

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:mas_mobilidad/backend/backend.dart';

import '../app_controller.dart';
import 'pictogram_badge.dart';

/// Modal bottom sheet enabling icon-only citizen reporting of architectural
/// barriers along the active pedestrian route.
class BarrierReportSheet extends StatefulWidget {
  /// Application controller receiving submitted barrier reports.
  final AppController controller;

  /// Precise map coordinate chosen via the draggable pin overlay.
  ///
  /// Falls back to [AppController.initialCenter] if omitted.
  final GeoCoordinate? targetCoordinate;

  /// Creates a [BarrierReportSheet] bound to [controller].
  const BarrierReportSheet({
    super.key,
    required this.controller,
    this.targetCoordinate,
  });

  @override
  State<BarrierReportSheet> createState() => _BarrierReportSheetState();
}

class _BarrierReportSheetState extends State<BarrierReportSheet> {
  String _selectedBarrierCode = PictogramCatalog.iconEstrechamientoBanqueta;
  String _selectedSeverityCode = PictogramCatalog.iconPrecaucionAmarillo;
  double _clearanceMeters = 1.0;
  double _slopePercent = 4.0;
  double _stepHeightCm = 0.0;
  Uint8List? _capturedPhotoBytes;
  bool _isCapturingPhoto = false;
<<<<<<< Updated upstream
=======
  bool _isVerifyingPhoto = false;
  bool _verificationFailed = false;
  PhotoVerificationResult? _photoVerification;
  int _verifyGeneration = 0;
>>>>>>> Stashed changes
  bool _isSubmitting = false;

  GeoCoordinate get _resolvedCoordinate =>
      widget.targetCoordinate ?? widget.controller.initialCenter;

  Future<void> _pickPhoto({required bool fromCamera}) async {
    if (_isCapturingPhoto || _isSubmitting) {
      return;
    }
    setState(() => _isCapturingPhoto = true);
    try {
      final bytes = await widget.controller.captureBarrierPhoto(
        fromCamera: fromCamera,
      );
      if (mounted && bytes != null) {
<<<<<<< Updated upstream
        setState(() => _capturedPhotoBytes = bytes);
=======
        setState(() {
          _capturedPhotoBytes = bytes;
          _photoVerification = null;
          _verificationFailed = false;
        });
        await _verifyCapturedPhoto();
>>>>>>> Stashed changes
      }
    } finally {
      if (mounted) {
        setState(() => _isCapturingPhoto = false);
      }
    }
  }

<<<<<<< Updated upstream
=======
  Future<void> _verifyCapturedPhoto() async {
    final bytes = _capturedPhotoBytes;
    if (bytes == null || bytes.isEmpty) {
      return;
    }
    final generation = ++_verifyGeneration;
    setState(() {
      _isVerifyingPhoto = true;
      _verificationFailed = false;
    });
    final result = await widget.controller.verifyBarrierPhoto(
      rawPhotoBytes: bytes,
      selectedBarrierIconCode: _selectedBarrierCode,
    );
    if (!mounted || generation != _verifyGeneration) {
      return;
    }
    setState(() {
      _isVerifyingPhoto = false;
      _photoVerification = result;
      _verificationFailed = result == null;
    });
  }

>>>>>>> Stashed changes
  Future<void> _submit() async {
    if (_isSubmitting) {
      return;
    }
    setState(() => _isSubmitting = true);
    try {
      await widget.controller.submitBarrierReport(
        barrierIconCode: _selectedBarrierCode,
        severityIconCode: _selectedSeverityCode,
        clearanceMeters: _clearanceMeters,
        slopePercent: _slopePercent > 0 ? _slopePercent : null,
        stepHeightCm: _stepHeightCm > 0 ? _stepHeightCm : null,
        rawPhotoBytes: _capturedPhotoBytes,
        coordinate: _resolvedCoordinate,
      );
      if (mounted) {
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.controller.palette;
    final background = Color(palette.backgroundHex);
    final foreground = Color(palette.foregroundHex);
    final optimal = Color(palette.optimalHex);
    final blocked = Color(palette.blockedHex);
    final coord = _resolvedCoordinate;
    final barrierCodes = PictogramCatalog.codesInCategory(
      PictogramCategory.barrier,
    );
    final severityCodes = PictogramCatalog.codesInCategory(
      PictogramCategory.severity,
    );

    return SafeArea(
      child: Container(
        key: const Key('barrier_report_sheet'),
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        decoration: BoxDecoration(
          color: background,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(
            color: foreground,
            width: palette.usesPatternCue ? 3.5 : 2.5,
          ),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.add_alert, size: 28, color: foreground),
                      const SizedBox(width: 8),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: optimal.withAlpha(24),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: optimal, width: 1.5),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.location_pin,
                                size: 16,
                                color: blocked,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '${coord.latitude.toStringAsFixed(4)}, '
                                '${coord.longitude.toStringAsFixed(4)}',
                                style: TextStyle(
                                  color: foreground,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: Icon(Icons.close, size: 26, color: foreground),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (final code in barrierCodes)
                    _SelectableIconChip(
                      buttonKey: Key('barrier_choice_$code'),
                      selected: _selectedBarrierCode == code,
                      palette: palette,
                      accentColor: optimal,
                      child: Icon(
                        PictogramIconMapper.iconForCode(code),
                        size: 26,
                        color: foreground,
                      ),
                      onTap: () {
                        setState(() => _selectedBarrierCode = code);
                        if (_capturedPhotoBytes != null) {
                          _verifyCapturedPhoto();
                        }
                      },
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final code in severityCodes) ...[
                    _SelectableIconChip(
                      buttonKey: Key('severity_choice_$code'),
                      selected: _selectedSeverityCode == code,
                      palette: palette,
                      accentColor: PictogramIconMapper.colorForSeverity(
                        code,
                        palette,
                      ),
                      child: PictogramBadge(
                        icon: PictogramIconMapper.iconForCode(code),
                        category: PictogramIconMapper.categoryForSeverity(code),
                        palette: palette,
                        size: 34,
                        iconSize: 18,
                      ),
                      onTap: () => setState(() => _selectedSeverityCode = code),
                    ),
                    const SizedBox(width: 10),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              _NumericStepperRow(
                icon: Icons.swap_horiz,
                valueLabel: '${_clearanceMeters.toStringAsFixed(1)}m',
                palette: palette,
                onDecrement: _clearanceMeters > 0.5
                    ? () => setState(() {
                          _clearanceMeters = ((_clearanceMeters - 0.1) * 10)
                                  .round()
                                  .clamp(5, 20) /
                              10.0;
                        })
                    : null,
                onIncrement: _clearanceMeters < 2.0
                    ? () => setState(() {
                          _clearanceMeters = ((_clearanceMeters + 0.1) * 10)
                                  .round()
                                  .clamp(5, 20) /
                              10.0;
                        })
                    : null,
              ),
              const SizedBox(height: 8),
              _NumericStepperRow(
                icon: Icons.trending_up,
                valueLabel: '${_slopePercent.round()}%',
                palette: palette,
                onDecrement: _slopePercent > 0
                    ? () => setState(() {
                          _slopePercent =
                              (_slopePercent - 2).clamp(0, 20).toDouble();
                        })
                    : null,
                onIncrement: _slopePercent < 20
                    ? () => setState(() {
                          _slopePercent =
                              (_slopePercent + 2).clamp(0, 20).toDouble();
                        })
                    : null,
              ),
              const SizedBox(height: 8),
              _NumericStepperRow(
                icon: Icons.stairs,
                valueLabel: '${_stepHeightCm.round()}cm',
                palette: palette,
                onDecrement: _stepHeightCm > 0
                    ? () => setState(() {
                          _stepHeightCm =
                              (_stepHeightCm - 5).clamp(0, 25).toDouble();
                        })
                    : null,
                onIncrement: _stepHeightCm < 25
                    ? () => setState(() {
                          _stepHeightCm =
                              (_stepHeightCm + 5).clamp(0, 25).toDouble();
                        })
                    : null,
              ),
              const SizedBox(height: 14),
              if (_capturedPhotoBytes != null &&
                  (_isVerifyingPhoto ||
                      _photoVerification != null ||
                      _verificationFailed)) ...[
                _PhotoVerificationBanner(
                  palette: palette,
                  isVerifying: _isVerifyingPhoto,
                  verificationFailed: _verificationFailed,
                  result: _photoVerification,
                  onApplySuggestedBarrier: (suggestedCode) {
                    setState(() {
                      _selectedBarrierCode = suggestedCode;
                      if (_photoVerification != null) {
                        _photoVerification = PhotoVerificationResult(
                          matchesSelectedBarrier: true,
                          detectedBarrierIconCode: suggestedCode,
                          confidence: _photoVerification!.confidence,
                          usedLiveGemini: _photoVerification!.usedLiveGemini,
                        );
                      }
                    });
                  },
                ),
                const SizedBox(height: 10),
              ],
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _PhotoSourceButton(
                        buttonKey: const Key('capture_camera_button'),
                        icon: Icons.photo_camera,
                        palette: palette,
                        isLoading: _isCapturingPhoto,
                        isActive: _capturedPhotoBytes != null,
                        onPressed: _isCapturingPhoto
                            ? null
                            : () => _pickPhoto(fromCamera: true),
                      ),
                      const SizedBox(width: 8),
                      _PhotoSourceButton(
                        buttonKey: const Key('pick_gallery_button'),
                        icon: Icons.photo_library,
                        palette: palette,
                        isLoading: false,
                        isActive: false,
                        onPressed: _isCapturingPhoto
                            ? null
                            : () => _pickPhoto(fromCamera: false),
                      ),
                      if (_capturedPhotoBytes != null) ...[
                        const SizedBox(width: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              border: Border.all(color: optimal, width: 2),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Image.memory(
                              _capturedPhotoBytes!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Icon(
                                Icons.photo,
                                size: 24,
                                color: optimal,
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          key: const Key('clear_photo_button'),
                          icon: Icon(
                            Icons.delete_outline,
                            color: blocked,
                            size: 24,
                          ),
<<<<<<< Updated upstream
                          onPressed: () =>
                              setState(() => _capturedPhotoBytes = null),
=======
                          onPressed: () => setState(() {
                            _verifyGeneration++;
                            _capturedPhotoBytes = null;
                            _photoVerification = null;
                            _isVerifyingPhoto = false;
                            _verificationFailed = false;
                          }),
>>>>>>> Stashed changes
                        ),
                      ],
                    ],
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: optimal,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: foreground,
                        width: palette.usesPatternCue ? 3.0 : 2.0,
                      ),
                    ),
                    child: IconButton(
                      key: const Key('submit_barrier_button'),
                      icon: _isSubmitting
                          ? SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 3,
                                color: _contrastOn(optimal),
                              ),
                            )
                          : Icon(
                              Icons.check_circle,
                              size: 32,
                              color: _contrastOn(optimal),
                            ),
                      onPressed: _isSubmitting ? null : _submit,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Color _contrastOn(Color color) {
    return ThemeData.estimateBrightnessForColor(color) == Brightness.dark
        ? Colors.white
        : Colors.black;
  }
}

<<<<<<< Updated upstream
=======
class _PhotoVerificationBanner extends StatelessWidget {
  final AccessibilityPalette palette;
  final bool isVerifying;
  final bool verificationFailed;
  final PhotoVerificationResult? result;
  final ValueChanged<String> onApplySuggestedBarrier;

  const _PhotoVerificationBanner({
    required this.palette,
    required this.isVerifying,
    required this.verificationFailed,
    required this.result,
    required this.onApplySuggestedBarrier,
  });

  @override
  Widget build(BuildContext context) {
    final foreground = Color(palette.foregroundHex);
    final optimal = Color(palette.optimalHex);
    final caution = Color(palette.cautionHex);
    final blocked = Color(palette.blockedHex);

    final Color accent;
    if (isVerifying || verificationFailed || result == null) {
      accent = foreground;
    } else if (result!.matchesSelectedBarrier) {
      accent = optimal;
    } else {
      accent = result!.detectedBarrierIconCode != null ? caution : blocked;
    }

    final suggestedCode = result?.detectedBarrierIconCode;
    final showSuggestion = !isVerifying &&
        result != null &&
        !result!.matchesSelectedBarrier &&
        suggestedCode != null;

    return DecoratedBox(
      key: const Key('photo_verification_banner'),
      decoration: BoxDecoration(
        color: accent.withAlpha(28),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: accent,
          width: palette.usesPatternCue ? 3.0 : 2.0,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.auto_awesome, size: 20, color: accent),
                const SizedBox(width: 8),
                if (isVerifying)
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: foreground,
                    ),
                  )
                else if (verificationFailed || result == null)
                  Icon(Icons.cloud_off, size: 22, color: foreground)
                else ...[
                  Icon(
                    result!.matchesSelectedBarrier
                        ? Icons.verified
                        : Icons.cancel,
                    key: Key(
                      result!.matchesSelectedBarrier
                          ? 'photo_verify_match_icon'
                          : 'photo_verify_mismatch_icon',
                    ),
                    size: 24,
                    color: accent,
                  ),
                  const SizedBox(width: 8),
                  if (suggestedCode != null)
                    Icon(
                      PictogramIconMapper.iconForCode(suggestedCode),
                      size: 22,
                      color: foreground,
                    ),
                  const SizedBox(width: 6),
                  Text(
                    '${(result!.confidence * 100).round()}%',
                    style: TextStyle(
                      color: foreground,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ],
            ),
            if (showSuggestion)
              Material(
                color: Colors.transparent,
                child: InkWell(
                  key: const Key('apply_suggested_barrier_button'),
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => onApplySuggestedBarrier(suggestedCode),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: optimal.withAlpha(36),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: optimal, width: 2),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.swap_horiz, size: 18, color: optimal),
                          const SizedBox(width: 4),
                          Icon(
                            PictogramIconMapper.iconForCode(suggestedCode),
                            size: 20,
                            color: foreground,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

>>>>>>> Stashed changes
class _PhotoSourceButton extends StatelessWidget {
  final Key buttonKey;
  final IconData icon;
  final AccessibilityPalette palette;
  final bool isLoading;
  final bool isActive;
  final VoidCallback? onPressed;

  const _PhotoSourceButton({
    required this.buttonKey,
    required this.icon,
    required this.palette,
    required this.isLoading,
    required this.isActive,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final foreground = Color(palette.foregroundHex);
    final optimal = Color(palette.optimalHex);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: isActive ? optimal.withAlpha(38) : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isActive ? optimal : foreground,
          width: isActive ? 3.0 : 1.5,
        ),
      ),
      child: IconButton(
        key: buttonKey,
        icon: isLoading
            ? SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: optimal,
                ),
              )
            : Icon(
                icon,
                size: 26,
                color: isActive ? optimal : foreground,
              ),
        onPressed: onPressed,
      ),
    );
  }
}

class _SelectableIconChip extends StatelessWidget {
  final Key buttonKey;
  final bool selected;
  final AccessibilityPalette palette;
  final Color accentColor;
  final Widget child;
  final VoidCallback onTap;

  const _SelectableIconChip({
    required this.buttonKey,
    required this.selected,
    required this.palette,
    required this.accentColor,
    required this.child,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final foreground = Color(palette.foregroundHex);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: buttonKey,
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: selected ? accentColor.withAlpha(42) : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? accentColor : foreground.withAlpha(140),
              width: selected ? (palette.usesPatternCue ? 4.0 : 3.0) : 1.5,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _NumericStepperRow extends StatelessWidget {
  final IconData icon;
  final String valueLabel;
  final AccessibilityPalette palette;
  final VoidCallback? onDecrement;
  final VoidCallback? onIncrement;

  const _NumericStepperRow({
    required this.icon,
    required this.valueLabel,
    required this.palette,
    required this.onDecrement,
    required this.onIncrement,
  });

  @override
  Widget build(BuildContext context) {
    final foreground = Color(palette.foregroundHex);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: foreground.withAlpha(140),
          width: palette.usesPatternCue ? 2.5 : 1.5,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 22, color: foreground),
                const SizedBox(width: 8),
                Text(
                  valueLabel,
                  style: TextStyle(
                    color: foreground,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: Icon(Icons.remove, color: foreground, size: 22),
                  onPressed: onDecrement,
                ),
                IconButton(
                  icon: Icon(Icons.add, color: foreground, size: 22),
                  onPressed: onIncrement,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
