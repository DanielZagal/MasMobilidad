/// Module: app/widgets/barrier_report_sheet.dart
/// Responsibility: 100% icon-driven modal bottom sheet for submitting
///   architectural barrier reports with severity, numeric clearance/slope/step
///   steppers, map coordinate picking, and optional WebP photographic evidence.
/// +Movilidad Spec Alignment:
///   - Section 2, 4, 5 & 6: Captures standardized barrier & severity
///     pictograms plus numeric physical measurements without prose text.
/// Verification: Covered by `test/widget_test.dart`.
library;

import 'package:flutter/material.dart';
import 'package:mas_mobilidad/backend/backend.dart';

import '../app_controller.dart';
import '../app_theme.dart';
import 'pictogram_badge.dart';

/// Modal bottom sheet enabling icon-only citizen reporting of architectural
/// barriers along the active pedestrian route.
class BarrierReportSheet extends StatefulWidget {
  /// Application controller receiving submitted barrier reports.
  final AppController controller;

  /// Creates a [BarrierReportSheet] bound to [controller].
  const BarrierReportSheet({
    super.key,
    required this.controller,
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
  bool _attachSampleWebp = false;
  bool _isSubmitting = false;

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
        attachSampleWebpEvidence: _attachSampleWebp,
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

  void _pickOnMap() {
    widget.controller.startPickingReportLocation();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.controller.palette;
    final background = Color(palette.backgroundHex);
    final foreground = Color(palette.foregroundHex);
    final optimal = Color(palette.optimalHex);
    final hasPickedPin = widget.controller.pickedReportCoordinate != null;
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
          maxHeight: MediaQuery.sizeOf(context).height * 0.86,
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
                      Icon(
                        PictogramIconMapper.iconForProfile(
                          widget.controller.mobilityProfile,
                        ),
                        size: 22,
                        color: optimal,
                      ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        key: const Key('pick_location_on_map_button'),
                        icon: Icon(
                          Icons.edit_location_alt,
                          size: 26,
                          color: hasPickedPin ? optimal : foreground,
                        ),
                        onPressed: _pickOnMap,
                      ),
                      IconButton(
                        icon: Icon(Icons.close, size: 26, color: foreground),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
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
                        size: 28,
                        color: foreground,
                      ),
                      onTap: () => setState(() => _selectedBarrierCode = code),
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
                        size: 36,
                        iconSize: 19,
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
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: _attachSampleWebp
                          ? optimal.withAlpha(38)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: _attachSampleWebp ? optimal : foreground,
                        width: _attachSampleWebp ? 3.0 : 1.5,
                      ),
                    ),
                    child: IconButton(
                      key: const Key('attach_webp_toggle'),
                      icon: Icon(
                        Icons.add_a_photo,
                        size: 28,
                        color: _attachSampleWebp ? optimal : foreground,
                      ),
                      onPressed: () => setState(
                        () => _attachSampleWebp = !_attachSampleWebp,
                      ),
                    ),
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
                                color: MasMobilidadTheme.contrastOn(optimal),
                              ),
                            )
                          : Icon(
                              Icons.check_circle,
                              size: 32,
                              color: MasMobilidadTheme.contrastOn(optimal),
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
            NumericMetricChip(
              icon: icon,
              value: valueLabel,
              color: foreground,
              iconSize: 22,
              fontSize: 15,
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
