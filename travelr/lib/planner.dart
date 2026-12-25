/// Rule-based Smart Plan. Pure Dart, no AI.
library;

import 'dart:math';

import 'models.dart';

const _stopsPerDay = 3;
const _areaKm = 8.0;

/// Straight-line distance.
// shortcut: ignores roads; use a routing API once maps are connected.
double distanceKm(GeoPoint a, GeoPoint b) {
  double rad(double d) => d * pi / 180;
  final h =
      pow(sin(rad(b.lat - a.lat) / 2), 2) +
      cos(rad(a.lat)) * cos(rad(b.lat)) * pow(sin(rad(b.lng - a.lng) / 2), 2);
  return 12742 * asin(sqrt(h));
}

TripPlan planTrip({
  required List<ItemMatch> matches,
  required int days,
  required int members,
  required double priceLimit,
  required GeoPoint airport,
  String currency = 'USD',
}) {
  final soldOut = matches.where((m) => m.item.soldOut).length;
  matches = [
    for (final m in matches)
      if (!m.item.soldOut) m,
  ];

  // Null when unknown. An amount in another currency can't be added up either.
  double? priceOf(Item i) =>
      i.price?.currency == currency ? i.price!.estimate : null;

  final votes = {for (final m in matches) m.item.id: m.yesCount};
  List<Item> of(ItemCategory c) {
    final list = [
      for (final m in matches)
        if (m.item.category == c) m.item,
    ];
    list.sort((a, b) {
      final byVotes = votes[b.id]!.compareTo(votes[a.id]!);
      return byVotes != 0 ? byVotes : (b.rating ?? 0).compareTo(a.rating ?? 0);
    });
    return list;
  }

  final hotels = of(ItemCategory.hotel);
  final cars = of(ItemCategory.car);
  final attractions = of(ItemCategory.attraction);
  final restaurants = of(ItemCategory.restaurant);
  final notes = [
    for (final c in ItemCategory.values)
      if (of(c).isEmpty) 'No matches for ${c.label.toLowerCase()} yet.',
  ];

  // Hotel: votes lead, price and distance to the attractions break close calls.
  Item? hotel;
  if (hotels.isNotEmpty) {
    double far(Item h) => attractions.isEmpty
        ? 0
        : attractions
                  .map((a) => distanceKm(h.location, a.location))
                  .reduce((x, y) => x + y) /
              attractions.length;
    final maxPrice = hotels.map((h) => priceOf(h) ?? 0).reduce(max);
    final maxFar = hotels.map(far).reduce(max);
    double score(Item h) =>
        votes[h.id]! -
        // An unknown price counts as the highest, so it never wins on price.
        0.4 * (maxPrice == 0 ? 0 : (priceOf(h) ?? maxPrice) / maxPrice) -
        0.4 * (maxFar == 0 ? 0 : far(h) / maxFar);
    hotel = hotels.reduce((a, b) => score(b) > score(a) ? b : a);
  }
  var car = cars.firstOrNull;
  final base = hotel?.location ?? airport;

  // Days: seed each with the most wanted attraction left, add its neighbours.
  final plan = List.generate(days, (_) => <Item>[]);
  final left = [...attractions];
  for (final day in plan) {
    if (left.isEmpty) break;
    final seed = left.removeAt(0);
    final near = left
        .where((a) => distanceKm(seed.location, a.location) <= _areaKm)
        .take(_stopsPerDay - 1)
        .toList();
    day
      ..add(seed)
      ..addAll(near);
    left.removeWhere(near.contains);
  }
  if (left.isNotEmpty) {
    notes.add('${left.length} matched attractions did not fit in $days days.');
  }

  // One restaurant per day: the most voted nearby, otherwise the nearest.
  final tables = [...restaurants];
  for (final day in plan) {
    if (tables.isEmpty) break;
    final anchor = day.lastOrNull?.location ?? base;
    double away(Item r) => distanceKm(anchor, r.location);
    final pick =
        tables.where((r) => away(r) <= _areaKm).firstOrNull ??
        tables.reduce((a, b) => away(b) < away(a) ? b : a);
    tables.remove(pick);
    day.add(pick);
  }

  final rooms = (members / 2).ceil();
  double cost(Item i) =>
      (priceOf(i) ?? 0) *
      switch (i.category) {
        ItemCategory.hotel => rooms * (days - 1),
        ItemCategory.car => days,
        ItemCategory.attraction || ItemCategory.restaurant => members,
      };
  List<Item> chosen() => [?hotel, ?car, for (final day in plan) ...day];
  double total() => chosen().fold(0, (sum, i) => sum + cost(i));

  // Over the limit: swap in cheaper matches, losing as few votes as possible.
  final changes = <String>[];
  while (total() > priceLimit) {
    final used = {
      ?hotel?.id,
      ?car?.id,
      for (final d in plan) ...d.map((i) => i.id),
    };
    final swaps = <(Item, Item)>[
      for (final old in [?hotel, ?car, for (final d in plan) ...d])
        for (final m in matches)
          if (m.item.category == old.category &&
              !used.contains(m.item.id) &&
              // Not a saving if nobody knows what it costs.
              priceOf(m.item) != null &&
              cost(m.item) < cost(old))
            (old, m.item),
    ];
    if (swaps.isEmpty) break;
    int lost((Item, Item) s) => votes[s.$1.id]! - votes[s.$2.id]!;
    double saved((Item, Item) s) => cost(s.$1) - cost(s.$2);
    final (old, next) = swaps.reduce(
      (a, b) => lost(b) < lost(a) || (lost(b) == lost(a) && saved(b) > saved(a))
          ? b
          : a,
    );
    changes.add('${old.name} → ${next.name}');
    if (old.id == hotel?.id) {
      hotel = next;
    } else if (old.id == car?.id) {
      car = next;
    } else {
      for (final day in plan) {
        final at = day.indexOf(old);
        if (at >= 0) day[at] = next;
      }
    }
  }

  // Order each day by nearest next stop, starting and ending at the hotel.
  final start = hotel?.location ?? airport;
  var km = 2 * distanceKm(airport, start);
  for (final day in plan) {
    final todo = [...day];
    day.clear();
    var here = start;
    while (todo.isNotEmpty) {
      final next = todo.reduce(
        (a, b) =>
            distanceKm(here, b.location) < distanceKm(here, a.location) ? b : a,
      );
      todo.remove(next);
      day.add(next);
      km += distanceKm(here, next.location);
      here = next.location;
    }
    km += distanceKm(here, start);
  }

  final unpriced = chosen().where((i) => priceOf(i) == null).length;
  if (unpriced > 0) {
    notes.add(
      unpriced == 1
          ? '1 price is unknown, so the total will be higher.'
          : '$unpriced prices are unknown, so the total will be higher.',
    );
  }
  if (soldOut > 0) {
    notes.add('$soldOut matched but sold out on your dates.');
  }

  return TripPlan(
    days: plan,
    hotel: hotel,
    car: car,
    totalCost: total(),
    distanceKm: km,
    priceLimit: priceLimit,
    changes: changes,
    notes: notes,
    airport: airport,
    currency: currency,
    unpriced: unpriced,
  );
}
