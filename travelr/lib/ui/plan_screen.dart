import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/backend.dart';
import '../models.dart';
import 'common.dart';
import 'theme.dart';

class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key, required this.backend, required this.groupId});

  final Backend backend;
  final String groupId;

  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  late var _plan = widget.backend.smartPlan(widget.groupId);
  late final _settings = widget.backend.group(widget.groupId)?.settings;
  late final _name = _settings?.name ?? 'Trip';

  String _summary(TripPlan plan) => [
    '$_name: ${plan.days.length} days, about ${plan.totalLabel}',
    if (plan.hotel case final hotel?) 'Hotel: ${hotel.name}',
    if (plan.car case final car?) 'Car: ${car.name}',
    for (final (i, day) in plan.days.indexed)
      'Day ${i + 1}: '
          '${day.isEmpty ? 'free' : day.map((s) => s.name).join(', ')}',
  ].join('\n');

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _plan,
    builder: (context, snapshot) {
      final plan = snapshot.data;
      return Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Smart Trip Plan', style: TextStyle(fontSize: 18)),
              Text(
                [_name, ?_settings?.destination.country].join(' • '),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  color: context.colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
          actions: [
            if (plan != null)
              IconButton(
                tooltip: 'Copy summary to share',
                icon: const Icon(Icons.ios_share),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: _summary(plan)));
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(const SnackBar(content: Text('Plan copied.')));
                },
              ),
          ],
        ),
        body: snapshot.connectionState != ConnectionState.done
            ? const Center(child: CircularProgressIndicator())
            : snapshot.hasError
            ? LoadError(
                error: snapshot.error,
                onRetry: () => setState(() {
                  _plan = widget.backend.smartPlan(widget.groupId);
                }),
              )
            : plan == null
            ? const Center(child: CircularProgressIndicator())
            : _body(context, plan),
      );
    },
  );

  Widget _body(BuildContext context, TripPlan plan) {
    Widget section(String title, List<Item> items) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 18, bottom: 7),
          child: Text(
            title.toUpperCase(),
            style: TextStyle(
              fontSize: 13,
              color: context.colors.onSurfaceVariant,
            ),
          ),
        ),
        Card(
          child: Column(
            children: [
              if (items.isEmpty) const ListTile(title: Text('Free day')),
              for (final (i, item) in items.indexed) ...[
                if (i > 0) const Divider(indent: 86),
                ItemTile(item),
              ],
            ],
          ),
        ),
      ],
    );
    Widget stat(String value, String label) => Expanded(
      child: Column(
        children: [
          Text(
            value,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: context.colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            height: 200,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Semantics(
                  label: 'Map of the route',
                  child: CustomPaint(
                    painter: _MapPainter(
                      plan,
                      dark: context.isDark,
                      colorOf: context.categoryColor,
                    ),
                  ),
                ),
                const Positioned(left: 10, bottom: 10, child: _Legend()),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  stat('${plan.distanceKm.round()} km', 'Distance'),
                  const VerticalDivider(width: 1),
                  stat('${plan.days.length} days', 'Duration'),
                  const VerticalDivider(width: 1),
                  stat(plan.totalLabel, 'Est. total'),
                ],
              ),
            ),
          ),
        ),
        if (plan.overBy > 0)
          ListTile(
            leading: const Icon(Icons.warning_amber),
            title: Text(
              'Over the ${formatMoney(plan.priceLimit, plan.currency)} limit '
              'by ${formatMoney(plan.overBy.ceil(), plan.currency)}',
            ),
          ),
        for (final change in plan.changes)
          ListTile(
            leading: const Icon(Icons.swap_horiz),
            title: Text('Swapped to save money: $change'),
          ),
        for (final note in plan.notes)
          ListTile(leading: const Icon(Icons.info_outline), title: Text(note)),
        if (plan.hotel case final hotel?) section('Hotel', [hotel]),
        if (plan.car case final car?) section('Rental car', [car]),
        for (final (i, day) in plan.days.indexed) section('Day ${i + 1}', day),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.colors.surfaceContainerLow.withValues(alpha: 0.8),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 5,
        children: [
          for (final category in [
            ItemCategory.hotel,
            ItemCategory.attraction,
            ItemCategory.restaurant,
          ]) ...[
            CircleAvatar(
              radius: 4,
              backgroundColor: context.categoryColor(category),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Text(category.label, style: const TextStyle(fontSize: 11)),
            ),
          ],
        ],
      ),
    ),
  );
}

/// Schematic stand-in for the Google Maps view: route and pins, no terrain.
class _MapPainter extends CustomPainter {
  _MapPainter(this.plan, {required this.dark, required this.colorOf});

  final TripPlan plan;
  final bool dark;
  final Color Function(ItemCategory) colorOf;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = Color(dark ? 0xFF22404F : 0xFFBFE3F4),
    );
    final hotel = plan.hotel?.location;
    final route = [
      plan.airport,
      ?hotel,
      for (final day in plan.days) ...[
        for (final stop in day) stop.location,
        ?hotel,
      ],
      plan.airport,
    ];
    final minLat = route.map((p) => p.lat).reduce(min);
    final maxLat = route.map((p) => p.lat).reduce(max);
    final minLng = route.map((p) => p.lng).reduce(min);
    final maxLng = route.map((p) => p.lng).reduce(max);
    // Room for the pins above their points, and for the legend at the bottom.
    final area = Rect.fromLTRB(22, 36, size.width - 22, size.height - 46);
    Offset at(GeoPoint p) => Offset(
      area.left + (p.lng - minLng) / max(maxLng - minLng, 0.01) * area.width,
      area.top + (maxLat - p.lat) / max(maxLat - minLat, 0.01) * area.height,
    );

    final line = Path()..moveTo(at(route.first).dx, at(route.first).dy);
    for (final p in route.skip(1)) {
      line.lineTo(at(p).dx, at(p).dy);
    }
    canvas.drawPath(
      line,
      Paint()
        ..color = Color(dark ? 0xFF7FA6F2 : 0xFF3B6FD4)
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3,
    );
    _pin(canvas, at(plan.airport), Icons.flight, const Color(0xFF63676E));
    for (final day in plan.days) {
      for (final stop in day) {
        _pin(
          canvas,
          at(stop.location),
          categoryIcon(stop.category),
          colorOf(stop.category),
        );
      }
    }
    if (hotel != null) {
      _pin(canvas, at(hotel), Icons.hotel, colorOf(ItemCategory.hotel));
    }
  }

  /// A map pin whose tip touches [tip].
  void _pin(Canvas canvas, Offset tip, IconData icon, Color color) {
    const radius = 10.0;
    final center = tip.translate(0, -17);
    final paint = Paint()..color = color;
    canvas.drawPath(
      Path()
        ..moveTo(tip.dx, tip.dy)
        ..lineTo(center.dx - 8, center.dy + 6)
        ..lineTo(center.dx + 8, center.dy + 6)
        ..close(),
      paint,
    );
    canvas.drawCircle(center, radius, paint);
    final glyph = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          fontSize: 12,
          color: Colors.white,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    glyph.paint(canvas, center - glyph.size.center(Offset.zero));
    glyph.dispose();
  }

  @override
  bool shouldRepaint(_MapPainter old) => old.plan != plan || old.dark != dark;
}
