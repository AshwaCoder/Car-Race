import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/car_spec.dart';
import '../models/progress_data.dart';
import '../rendering/car_painter.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';

class GarageScreen extends StatefulWidget {
  final ProgressData progress;
  final StorageService storage;
  final ValueChanged<ProgressData> onProgressChanged;

  const GarageScreen({
    super.key,
    required this.progress,
    required this.storage,
    required this.onProgressChanged,
  });

  @override
  State<GarageScreen> createState() => _GarageScreenState();
}

class _GarageScreenState extends State<GarageScreen>
    with SingleTickerProviderStateMixin {
  late String _viewingCarId;
  late ProgressData _data;
  late final AnimationController _spinController;

  @override
  void initState() {
    super.initState();
    _data = widget.progress;
    _viewingCarId = _data.selectedCarId;
    _spinController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat();
  }

  @override
  void dispose() {
    _spinController.dispose();
    super.dispose();
  }

  void _selectLivery(String carId, int idx) {
    final map = Map<String, int>.from(_data.carLiveries);
    map[carId] = idx;
    final next = _data.copyWith(carLiveries: map);
    setState(() => _data = next);
    widget.storage.save(next);
    widget.onProgressChanged(next);
  }

  void _equipCar(String carId) {
    if (!_data.isUnlocked(carId)) return;
    final next = _data.copyWith(selectedCarId: carId);
    setState(() => _data = next);
    widget.storage.save(next);
    widget.onProgressChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final car = CarCatalog.byId(_viewingCarId);
    final unlocked = _data.isUnlocked(car.id);
    final equipped = _data.selectedCarId == car.id;
    final liveryIndex = _data.liveryFor(car.id);
    final size = MediaQuery.of(context).size;
    final isPortrait = size.height >= size.width;

    Widget buildCarCard(CarSpec spec) {
      final isUnlocked = _data.isUnlocked(spec.id);
      final isViewing = spec.id == _viewingCarId;
      final isEq = _data.selectedCarId == spec.id;
      return Material(
        color: isViewing ? AppTheme.surfaceRaised : AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: () => setState(() => _viewingCarId = spec.id),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: isPortrait ? 132 : null,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isViewing ? AppTheme.accentRed : AppTheme.border,
                width: isViewing ? 1.8 : 1.0,
              ),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 46,
                  height: 30,
                  child: Opacity(
                    opacity: isUnlocked ? 1.0 : 0.4,
                    child: CarPreviewWidget(
                      spec: spec,
                      liveryIndex: _data.liveryFor(spec.id),
                      scale: 0.78,
                      angle: 0,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        spec.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isUnlocked ? Colors.white : AppTheme.textSecondary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        isEq ? 'EQUIPPED' : spec.archetype,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isEq ? AppTheme.accentEmerald : AppTheme.textSecondary,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!isUnlocked)
                  const Icon(Icons.lock_rounded, size: 14, color: AppTheme.textSecondary),
              ],
            ),
          ),
        ),
      );
    }

    final previewPanel = Container(
      padding: EdgeInsets.all(isPortrait ? 14 : 20),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    car.name.toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.4,
                    ),
                  ),
                  Text(
                    car.archetype,
                    style: const TextStyle(
                      color: AppTheme.accentAmber,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              if (!unlocked)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppTheme.bgDark,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppTheme.border),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.lock_outline_rounded, size: 14, color: AppTheme.accentAmber),
                      SizedBox(width: 4),
                      Text(
                        'LOCKED',
                        style: TextStyle(
                          color: AppTheme.accentAmber,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          Expanded(
            child: AnimatedBuilder(
              animation: _spinController,
              builder: (_, __) {
                final angle = -0.25 + math.sin(_spinController.value * math.pi * 2) * 0.25;
                return Center(
                  child: Opacity(
                    opacity: unlocked ? 1.0 : 0.48,
                    child: SizedBox(
                      width: 210,
                      height: 140,
                      child: CarPreviewWidget(
                        spec: car,
                        liveryIndex: liveryIndex,
                        scale: isPortrait ? 2.85 : 3.1,
                        angle: angle,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (int i = 0; i < car.liveries.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: GestureDetector(
                    onTap: () => _selectLivery(car.id, i),
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: liveryIndex == i ? Colors.white : Colors.transparent,
                          width: 2,
                        ),
                      ),
                      child: CircleAvatar(
                        radius: 13,
                        backgroundColor: car.liveries[i].primary,
                        child: Container(
                          width: 6,
                          height: 22,
                          color: car.liveries[i].stripe.withValues(alpha: 0.85),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            car.liveryAt(liveryIndex).name,
            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
          ),
        ],
      ),
    );

    final statsPanel = Container(
      padding: EdgeInsets.all(isPortrait ? 14 : 18),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: isPortrait ? MainAxisSize.min : MainAxisSize.max,
        children: [
          const Text(
            'PERFORMANCE',
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 12),
          _StatBar(label: 'TOP SPEED', value: car.speedRating, color: AppTheme.accentRed),
          const SizedBox(height: 10),
          _StatBar(label: 'ACCELERATION', value: car.accelRating, color: AppTheme.accentAmber),
          const SizedBox(height: 10),
          _StatBar(label: 'HANDLING', value: car.handlingRating, color: AppTheme.accentSky),
          const SizedBox(height: 10),
          _StatBar(label: 'DRIFT & NITRO', value: car.driftRating, color: AppTheme.accentEmerald),
          if (isPortrait) const SizedBox(height: 14) else const Spacer(),
          if (!unlocked)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.bgDark,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.border),
              ),
              child: Row(
                children: [
                  const Icon(Icons.lock_rounded, color: AppTheme.accentAmber, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      car.unlockHint,
                      style: const TextStyle(color: AppTheme.textPrimary, fontSize: 12),
                    ),
                  ),
                ],
              ),
            )
          else
            ElevatedButton.icon(
              onPressed: equipped ? null : () => _equipCar(car.id),
              icon: Icon(equipped ? Icons.check_circle_rounded : Icons.build_rounded),
              label: Text(
                equipped ? 'EQUIPPED' : 'EQUIP CAR',
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.4,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: equipped ? AppTheme.accentEmerald : AppTheme.accentRed,
                foregroundColor: Colors.white,
                disabledBackgroundColor: AppTheme.accentEmerald.withValues(alpha: 0.35),
                disabledForegroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('GARAGE')),
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(isPortrait ? 14 : 20, 4, isPortrait ? 14 : 20, 14),
          child: isPortrait
              ? Column(
                  children: [
                    SizedBox(
                      height: 62,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: CarCatalog.all.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (_, idx) => buildCarCard(CarCatalog.all[idx]),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Expanded(child: previewPanel),
                    const SizedBox(height: 12),
                    statsPanel,
                  ],
                )
              : Row(
                  children: [
                    SizedBox(
                      width: 230,
                      child: ListView.separated(
                        itemCount: CarCatalog.all.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, idx) => buildCarCard(CarCatalog.all[idx]),
                      ),
                    ),
                    const SizedBox(width: 20),
                    Expanded(flex: 5, child: previewPanel),
                    const SizedBox(width: 20),
                    Expanded(flex: 4, child: statsPanel),
                  ],
                ),
        ),
      ),
    );
  }
}

class _StatBar extends StatelessWidget {
  final String label;
  final double value;
  final Color color;

  const _StatBar({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.9,
              ),
            ),
            Text(
              '${(value * 100).round()}',
              style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w800),
            ),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: value.clamp(0.0, 1.0),
            minHeight: 8,
            backgroundColor: AppTheme.bgDark,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}
