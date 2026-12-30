import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/archery_session.dart';
import '../theme/keman_theme.dart';

class TrendPoint {
  const TrendPoint({
    required this.entryId,
    required this.dateWib,
    required this.label,
    required this.totalScore,
    required this.averagePerArrow,
    required this.arrowCount,
    required this.distanceM,
  });

  final String entryId;
  final String dateWib;
  final String label;
  final double totalScore;
  final double averagePerArrow;
  final int arrowCount;
  final double distanceM;
}

String _formatIsoDateUtc(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// Menghitung tanggal awal jendela [days]-hari (inklusif) yang berakhir pada [endDateWib].
/// Menggunakan DateTime.utc agar bebas pergeseran DST atau zona waktu perangkat.
String computeWindowStartDateWib(String endDateWib, {int windowDays = 7}) {
  final parts = endDateWib.split('-');
  if (parts.length != 3) {
    return getDateDaysAgoWib(windowDays - 1);
  }
  final y = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  final d = int.tryParse(parts[2]);
  if (y == null || m == null || d == null) {
    return getDateDaysAgoWib(windowDays - 1);
  }
  final endUtc = DateTime.utc(y, m, d);
  final startUtc = endUtc.subtract(Duration(days: windowDays - 1));
  return _formatIsoDateUtc(startUtc);
}

/// Membangun daftar titik grafik kronologis untuk rentang 7 hari yang berakhir di [selectedDateWib].
List<TrendPoint> buildTrendPoints(
  List<ArcherySession> entries, {
  required String selectedDateWib,
  int windowDays = 7,
}) {
  final startDateWib = computeWindowStartDateWib(
    selectedDateWib,
    windowDays: windowDays,
  );

  final filtered = entries.where((entry) {
    return entry.dateWib.compareTo(startDateWib) >= 0 &&
        entry.dateWib.compareTo(selectedDateWib) <= 0;
  }).toList();

  filtered.sort((a, b) {
    final dateCmp = a.dateWib.compareTo(b.dateWib);
    if (dateCmp != 0) {
      return dateCmp;
    }
    final createdCmp = a.createdAt.compareTo(b.createdAt);
    if (createdCmp != 0) {
      return createdCmp;
    }
    return a.id.compareTo(b.id);
  });

  final countsByDate = <String, int>{};
  for (final entry in filtered) {
    countsByDate[entry.dateWib] = (countsByDate[entry.dateWib] ?? 0) + 1;
  }

  final seenByDate = <String, int>{};
  return filtered.map((entry) {
    final mmdd = entry.dateWib.length >= 10
        ? entry.dateWib.substring(5, 10)
        : entry.dateWib;
    final totalOnDate = countsByDate[entry.dateWib] ?? 1;
    final seq = (seenByDate[entry.dateWib] ?? 0) + 1;
    seenByDate[entry.dateWib] = seq;

    final label = totalOnDate > 1 ? '$mmdd #$seq' : mmdd;
    return TrendPoint(
      entryId: entry.id,
      dateWib: entry.dateWib,
      label: label,
      totalScore: entry.totalScore,
      averagePerArrow: entry.averagePerArrow,
      arrowCount: entry.arrowCount,
      distanceM: entry.distanceM,
    );
  }).toList();
}

double computeTrendYAxisMax(List<TrendPoint> points) {
  if (points.isEmpty) {
    return 100;
  }
  var maxVal = 0.0;
  for (final point in points) {
    if (point.totalScore > maxVal) {
      maxVal = point.totalScore;
    }
  }
  if (maxVal <= 0) {
    return 100;
  }
  final padded = maxVal * 1.15;
  final step = padded <= 40
      ? 10.0
      : padded <= 120
          ? 20.0
          : padded <= 300
              ? 50.0
              : 100.0;
  return (padded / step).ceil() * step;
}

class ScoreTrendCard extends StatefulWidget {
  const ScoreTrendCard({
    super.key,
    required this.entries,
    required this.selectedDateWib,
    required this.onPickDate,
  });

  final List<ArcherySession> entries;
  final String selectedDateWib;
  final VoidCallback onPickDate;

  @override
  State<ScoreTrendCard> createState() => _ScoreTrendCardState();
}

class _ScoreTrendCardState extends State<ScoreTrendCard> {
  String? _selectedEntryId;

  @override
  Widget build(BuildContext context) {
    final palette = KemanPalette.of(context);
    final startDateWib = computeWindowStartDateWib(widget.selectedDateWib);
    final points = buildTrendPoints(
      widget.entries,
      selectedDateWib: widget.selectedDateWib,
    );

    int activeIndex = points.isEmpty ? -1 : points.length - 1;
    if (points.isNotEmpty && _selectedEntryId != null) {
      final matched = points.indexWhere((p) => p.entryId == _selectedEntryId);
      if (matched >= 0) {
        activeIndex = matched;
      }
    }

    final activePoint = activeIndex >= 0 ? points[activeIndex] : null;
    final yMax = computeTrendYAxisMax(points);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 8,
              children: <Widget>[
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Grafik Tren Latihan',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Total skor · $startDateWib s.d. ${widget.selectedDateWib}',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11.5,
                        color: palette.textSecondary,
                        fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    backgroundColor: palette.accentSoft,
                    foregroundColor: palette.accentTextLight,
                    side: BorderSide(color: palette.borderAccent),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onPressed: widget.onPickDate,
                  icon: const Icon(Icons.calendar_today_outlined, size: 15),
                  label: const Text('Pilih Tanggal'),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (points.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 28),
                decoration: BoxDecoration(
                  color: palette.input,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: palette.borderStrong),
                ),
                child: Column(
                  children: <Widget>[
                    Text(
                      'Belum ada data tren pada rentang ini',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Tidak ada sesi antara $startDateWib hingga ${widget.selectedDateWib}. Ketuk "Pilih Tanggal" untuk memilih tanggal lain.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              )
            else ...<Widget>[
              Container(
                height: 220,
                padding: const EdgeInsets.fromLTRB(8, 12, 12, 8),
                decoration: BoxDecoration(
                  color: palette.input,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: palette.borderSubtle),
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (details) => _selectNearestPoint(
                        details.localPosition.dx,
                        constraints.maxWidth,
                        points,
                      ),
                      child: CustomPaint(
                        size: Size(constraints.maxWidth, constraints.maxHeight),
                        painter: _ScoreTrendPainter(
                          points: points,
                          yMax: yMax,
                          activeIndex: activeIndex,
                          palette: palette,
                        ),
                      ),
                    );
                  },
                ),
              ),
              if (activePoint != null) ...<Widget>[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: palette.elevated,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: palette.borderSubtle),
                  ),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Text(
                        activePoint.dateWib,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                          color: palette.textPrimary,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                        ),
                      ),
                      Text(
                        '${formatNumberValue(activePoint.totalScore)} pts',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12.5,
                          color: palette.accent,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                        ),
                      ),
                      Text(
                        '${formatDecimalId(activePoint.averagePerArrow)} / panah',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11.5,
                          color: palette.textSecondary,
                          fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                        ),
                      ),
                      Text(
                        '${activePoint.arrowCount} panah · ${formatNumberValue(activePoint.distanceM)} m',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11.5,
                          color: palette.textSecondary,
                          fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  void _selectNearestPoint(
    double tapX,
    double totalWidth,
    List<TrendPoint> points,
  ) {
    if (points.isEmpty) {
      return;
    }
    if (points.length == 1) {
      setState(() => _selectedEntryId = points.first.entryId);
      return;
    }

    const leftPad = 42.0;
    const rightPad = 14.0;
    final plotWidth = math.max(1.0, totalWidth - leftPad - rightPad);

    var bestIdx = 0;
    var bestDist = double.infinity;
    for (var i = 0; i < points.length; i += 1) {
      final px = leftPad + (i / (points.length - 1)) * plotWidth;
      final dist = (tapX - px).abs();
      if (dist < bestDist) {
        bestDist = dist;
        bestIdx = i;
      }
    }

    setState(() => _selectedEntryId = points[bestIdx].entryId);
  }
}

class _ScoreTrendPainter extends CustomPainter {
  const _ScoreTrendPainter({
    required this.points,
    required this.yMax,
    required this.activeIndex,
    required this.palette,
  });

  final List<TrendPoint> points;
  final double yMax;
  final int activeIndex;
  final KemanPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    const leftPad = 42.0;
    const rightPad = 14.0;
    const topPad = 12.0;
    const bottomPad = 28.0;

    final plotWidth = math.max(1.0, size.width - leftPad - rightPad);
    final plotHeight = math.max(1.0, size.height - topPad - bottomPad);
    final plotBottom = topPad + plotHeight;

    final gridPaint = Paint()
      ..color = palette.borderSubtle
      ..strokeWidth = 1.0;

    // Garis grid horizontal & label sumbu Y (0, 1/3, 2/3, yMax)
    const steps = 3;
    for (var i = 0; i <= steps; i += 1) {
      final ratio = i / steps;
      final y = plotBottom - (ratio * plotHeight);
      canvas.drawLine(
        Offset(leftPad, y),
        Offset(leftPad + plotWidth, y),
        gridPaint,
      );

      final val = ratio * yMax;
      final label = val == val.roundToDouble()
          ? val.round().toString()
          : val.toStringAsFixed(0);
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 10.5,
            color: palette.textMuted,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: leftPad - 6);
      tp.paint(canvas, Offset(leftPad - tp.width - 6, y - tp.height / 2));
    }

    if (points.isEmpty) {
      return;
    }

    // Hitung koordinat setiap titik
    final coords = <Offset>[];
    for (var i = 0; i < points.length; i += 1) {
      final x = points.length == 1
          ? leftPad + plotWidth / 2
          : leftPad + (i / (points.length - 1)) * plotWidth;
      final yRatio = yMax > 0 ? (points[i].totalScore / yMax).clamp(0.0, 1.0) : 0.0;
      final y = plotBottom - (yRatio * plotHeight);
      coords.add(Offset(x, y));
    }

    // Area fill lembut di bawah garis
    if (coords.length >= 2) {
      final linePath = Path()..moveTo(coords.first.dx, coords.first.dy);
      for (var i = 1; i < coords.length; i += 1) {
        linePath.lineTo(coords[i].dx, coords[i].dy);
      }

      final areaPath = Path.from(linePath)
        ..lineTo(coords.last.dx, plotBottom)
        ..lineTo(coords.first.dx, plotBottom)
        ..close();

      final areaPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[palette.chartGlowTop, palette.chartGlowBottom],
        ).createShader(Rect.fromLTWH(leftPad, topPad, plotWidth, plotHeight));
      canvas.drawPath(areaPath, areaPaint);

      final linePaint = Paint()
        ..color = palette.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(linePath, linePaint);
    } else {
      // Satu titik: gambar garis horizontal halus sebagai referensi skor
      final baselinePaint = Paint()
        ..color = palette.chartBaseline
        ..strokeWidth = 1.4;
      canvas.drawLine(
        Offset(leftPad, coords.first.dy),
        Offset(leftPad + plotWidth, coords.first.dy),
        baselinePaint,
      );
    }

    // Garis panduan vertikal halus untuk titik aktif
    if (activeIndex >= 0 && activeIndex < coords.length) {
      final activePt = coords[activeIndex];
      final guidePaint = Paint()
        ..color = palette.chartGuide
        ..strokeWidth = 1.0;
      canvas.drawLine(
        Offset(activePt.dx, topPad),
        Offset(activePt.dx, plotBottom),
        guidePaint,
      );
    }

    // Gambar titik data
    for (var i = 0; i < coords.length; i += 1) {
      final pt = coords[i];
      final isActive = i == activeIndex;

      if (isActive) {
        canvas.drawCircle(
          pt,
          8.5,
          Paint()..color = palette.chartActiveHalo,
        );
        canvas.drawCircle(pt, 4.8, Paint()..color = palette.accent);
        canvas.drawCircle(
          pt,
          4.8,
          Paint()
            ..color = palette.textPrimary
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4,
        );
      } else {
        canvas.drawCircle(pt, 4.0, Paint()..color = palette.surface);
        canvas.drawCircle(
          pt,
          4.0,
          Paint()
            ..color = palette.accent
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0,
        );
      }
    }

    // Label sumbu X (hindari tumpang tindih saat titik banyak)
    final maxLabels = math.max(2, (plotWidth / 54).floor());
    final stride = points.length <= maxLabels
        ? 1
        : (points.length / maxLabels).ceil();

    for (var i = 0; i < points.length; i += 1) {
      final isEdge = i == 0 || i == points.length - 1;
      if (!isEdge && i % stride != 0 && i != activeIndex) {
        continue;
      }
      final tp = TextPainter(
        text: TextSpan(
          text: points[i].label,
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 10,
            color: i == activeIndex ? palette.accentTextLight : palette.textMuted,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final rawX = coords[i].dx - tp.width / 2;
      final clampedX = rawX.clamp(leftPad - 4, size.width - tp.width);
      tp.paint(canvas, Offset(clampedX, plotBottom + 8));
    }
  }

  @override
  bool shouldRepaint(covariant _ScoreTrendPainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.yMax != yMax ||
        oldDelegate.activeIndex != activeIndex ||
        oldDelegate.palette != palette;
  }
}
