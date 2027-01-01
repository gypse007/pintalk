import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'theme.dart';
import 'ui/tactile.dart';

enum DistanceUnit { metric, imperial }

/// Global persisted Distance & GPS Calibration settings.
class DistanceCalibration {
  static const _unitKey = 'cal_unit';
  static const _scaleKey = 'cal_scale';
  static const _offsetKey = 'cal_offset_m';
  static const _accKey = 'cal_min_acc_m';

  static final ValueNotifier<DistanceUnit> unit =
      ValueNotifier(DistanceUnit.metric);
  static final ValueNotifier<double> scaleFactor = ValueNotifier(1.0);
  static final ValueNotifier<double> offsetMeters = ValueNotifier(0.0);
  static final ValueNotifier<double> maxAccuracyMeters = ValueNotifier(50.0);

  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    unit.value = p.getString(_unitKey) == 'imperial'
        ? DistanceUnit.imperial
        : DistanceUnit.metric;
    scaleFactor.value = (p.getDouble(_scaleKey) ?? 1.0).clamp(0.85, 1.15);
    offsetMeters.value = (p.getDouble(_offsetKey) ?? 0.0).clamp(-25.0, 25.0);
    maxAccuracyMeters.value = (p.getDouble(_accKey) ?? 50.0).clamp(10.0, 100.0);
  }

  static Future<void> save({
    DistanceUnit? newUnit,
    double? newScale,
    double? newOffset,
    double? newMaxAcc,
  }) async {
    final p = await SharedPreferences.getInstance();
    if (newUnit != null) {
      unit.value = newUnit;
      await p.setString(_unitKey, newUnit.name);
    }
    if (newScale != null) {
      final s = newScale.clamp(0.85, 1.15);
      scaleFactor.value = s;
      await p.setDouble(_scaleKey, s);
    }
    if (newOffset != null) {
      final o = newOffset.clamp(-25.0, 25.0);
      offsetMeters.value = o;
      await p.setDouble(_offsetKey, o);
    }
    if (newMaxAcc != null) {
      final a = newMaxAcc.clamp(10.0, 100.0);
      maxAccuracyMeters.value = a;
      await p.setDouble(_accKey, a);
    }
  }

  static Future<void> reset() => save(
        newUnit: DistanceUnit.metric,
        newScale: 1.0,
        newOffset: 0.0,
        newMaxAcc: 50.0,
      );

  /// Applies the user's calibration scale and zero-offset to a raw distance.
  static double adjust(double rawMeters) {
    final adj = (rawMeters * scaleFactor.value) + offsetMeters.value;
    return adj < 0 ? 0 : adj;
  }

  /// Formats a raw meter distance using the calibrated settings and unit.
  static String format(double rawMeters) {
    final m = adjust(rawMeters);
    if (unit.value == DistanceUnit.imperial) {
      final ft = m * 3.28084;
      if (ft < 1000) return '${ft.round()} ft';
      final mi = m / 1609.344;
      return '${mi.toStringAsFixed(2)} mi';
    }
    if (m < 1000) return '${m.round()} m';
    return '${(m / 1000).toStringAsFixed(1)} km';
  }

  static String get summary {
    final u = unit.value == DistanceUnit.metric ? 'Metric' : 'Imperial';
    final s = '${scaleFactor.value.toStringAsFixed(2)}×';
    final o = offsetMeters.value == 0
        ? ''
        : ' · ${offsetMeters.value > 0 ? '+' : ''}${offsetMeters.value.round()} m';
    return '$u · $s$o';
  }
}

/// Interactive Distance & GPS Calibration screen.
class DistanceCalibrationScreen extends StatefulWidget {
  const DistanceCalibrationScreen({super.key});

  @override
  State<DistanceCalibrationScreen> createState() =>
      _DistanceCalibrationScreenState();
}

class _DistanceCalibrationScreenState extends State<DistanceCalibrationScreen> {
  DistanceUnit _unit = DistanceCalibration.unit.value;
  double _scale = DistanceCalibration.scaleFactor.value;
  double _offset = DistanceCalibration.offsetMeters.value;
  double _maxAcc = DistanceCalibration.maxAccuracyMeters.value;

  bool _sampling = false;
  Position? _lastFix;
  String? _fixError;

  Future<void> _sampleGps() async {
    setState(() {
      _sampling = true;
      _fixError = null;
    });
    try {
      final perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        await Geolocator.requestPermission();
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.best,
          timeLimit: Duration(seconds: 12),
        ),
      );
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() {
        _lastFix = pos;
        _sampling = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _fixError = 'Could not get a GPS fix right now. Try outdoors.';
        _sampling = false;
      });
    }
  }

  Future<void> _save() async {
    HapticFeedback.mediumImpact();
    await DistanceCalibration.save(
      newUnit: _unit,
      newScale: _scale,
      newOffset: _offset,
      newMaxAcc: _maxAcc,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Distance calibration saved.')),
    );
    Navigator.of(context).pop();
  }

  Future<void> _reset() async {
    HapticFeedback.selectionClick();
    await DistanceCalibration.reset();
    if (!mounted) return;
    setState(() {
      _unit = DistanceUnit.metric;
      _scale = 1.0;
      _offset = 0.0;
      _maxAcc = 50.0;
    });
  }

  String _preview(double rawMeters) {
    final adj = (rawMeters * _scale + _offset).clamp(0.0, double.infinity);
    if (_unit == DistanceUnit.imperial) {
      final ft = adj * 3.28084;
      if (ft < 1000) return '${ft.round()} ft';
      return '${(adj / 1609.344).toStringAsFixed(2)} mi';
    }
    if (adj < 1000) return '${adj.round()} m';
    return '${(adj / 1000).toStringAsFixed(2)} km';
  }

  @override
  Widget build(BuildContext context) {
    final acc = _lastFix?.accuracy;
    final accGood = acc != null && acc <= 15;

    return Scaffold(
      backgroundColor: AppColors.cream,
      appBar: AppBar(
        title: const Text(
          'Distance Calibration',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 19),
        ),
        actions: [
          TextButton(
            onPressed: _reset,
            child: const Text(
              'Reset',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: AppColors.orangeDark,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            // Live GPS Check Card
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.callBar,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'LIVE GPS CHECK',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                            color: AppColors.mint,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          acc == null
                              ? (_fixError ?? 'Tap Measure to check live accuracy')
                              : 'Accuracy: ±${acc.round()} m (${accGood ? 'Strong' : 'Fair'})',
                          style: tabularStyle(
                            const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.green,
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    onPressed: _sampling ? null : _sampleGps,
                    child: Text(_sampling ? 'Fixing…' : 'Measure'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Units
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'DISPLAY UNITS',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.7,
                      color: AppColors.inkSubtle,
                    ),
                  ),
                  const SizedBox(height: 8),
                  LiquidSegmentBar(
                    labels: const ['Metric (m / km)', 'Imperial (ft / mi)'],
                    selected: _unit == DistanceUnit.metric ? 0 : 1,
                    onSelected: (i) => setState(() => _unit =
                        i == 0 ? DistanceUnit.metric : DistanceUnit.imperial),
                    activeTextColor: AppColors.ink,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Scale & Offset Sliders
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sliderHead(
                    'SCALE FACTOR',
                    '${_scale.toStringAsFixed(2)}×',
                  ),
                  Slider(
                    value: _scale,
                    min: 0.85,
                    max: 1.15,
                    divisions: 30,
                    activeColor: AppColors.green,
                    onChanged: (v) => setState(() => _scale = v),
                  ),
                  const Divider(height: 16),
                  _sliderHead(
                    'ZERO OFFSET',
                    '${_offset > 0 ? '+' : ''}${_offset.round()} m',
                  ),
                  Slider(
                    value: _offset,
                    min: -25,
                    max: 25,
                    divisions: 50,
                    activeColor: AppColors.green,
                    onChanged: (v) => setState(() => _offset = v),
                  ),
                  const Divider(height: 16),
                  _sliderHead(
                    'GPS ACCURACY FILTER',
                    'Ignore > ${_maxAcc.round()} m',
                  ),
                  Slider(
                    value: _maxAcc,
                    min: 10,
                    max: 100,
                    divisions: 18,
                    activeColor: AppColors.green,
                    onChanged: (v) => setState(() => _maxAcc = v),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Live Preview Card
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.greenSoft,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.greenBorder),
              ),
              child: Row(
                children: [
                  _previewCell('100 m raw', _preview(100)),
                  _previewCell('500 m raw', _preview(500)),
                  _previewCell('1 km raw', _preview(1000)),
                ],
              ),
            ),
            const SizedBox(height: 18),

            TactilePress(
              onTap: _save,
              child: Container(
                height: 50,
                decoration: BoxDecoration(
                  color: AppColors.green,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Center(
                  child: Text(
                    'Save Calibration',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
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

  Widget _sliderHead(String label, String value) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.7,
              color: AppColors.inkSubtle,
            ),
          ),
          Text(
            value,
            style: tabularStyle(
              const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: AppColors.greenDark,
              ),
            ),
          ),
        ],
      );

  Widget _previewCell(String label, String val) => Expanded(
        child: Column(
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: AppColors.muted,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              val,
              style: tabularStyle(
                const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: AppColors.greenDark,
                ),
              ),
            ),
          ],
        ),
      );
}
