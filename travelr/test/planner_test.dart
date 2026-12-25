import 'package:flutter_test/flutter_test.dart';
import 'package:travelr/models.dart';
import 'package:travelr/planner.dart';

const at = (lat: 40.6, lng: 14.6);

ItemMatch match(
  String id,
  ItemCategory category,
  double price, [
  int votes = 1,
]) => ItemMatch(
  Item(
    id: id,
    category: category,
    name: id,
    price: price,
    rating: 4,
    location: at,
  ),
  votes,
);

TripPlan plan(List<ItemMatch> matches, {double limit = 10000}) => planTrip(
  matches: matches,
  days: 3,
  members: 4,
  priceLimit: limit,
  airport: at,
);

void main() {
  test('votes beat price, and cost covers rooms, nights and people', () {
    final result = plan([
      match('dear', ItemCategory.hotel, 200, 3),
      match('cheap', ItemCategory.hotel, 50),
      match('car', ItemCategory.car, 10),
      match('see', ItemCategory.attraction, 5),
    ]);
    expect(result.hotel!.id, 'dear');
    // 200 × 2 rooms × 2 nights + 10 × 3 days + 5 × 4 people.
    expect(result.totalCost, 850);
    expect(result.days, hasLength(3));
    expect(result.changes, isEmpty);
  });

  test('over the limit swaps in cheaper matches and says so', () {
    final result = plan([
      match('dear', ItemCategory.hotel, 200, 3),
      match('cheap', ItemCategory.hotel, 50),
    ], limit: 500);
    expect(result.hotel!.id, 'cheap');
    expect(result.changes, ['dear → cheap']);
    expect(result.overBy, 0);
  });

  test('reports how far over when nothing cheaper exists', () {
    final result = plan([match('only', ItemCategory.hotel, 200)], limit: 500);
    expect(result.overBy, 300);
  });

  test('empty categories are reported, not filled', () {
    final result = plan([match('see', ItemCategory.attraction, 0)]);
    expect(result.hotel, isNull);
    expect(result.car, isNull);
    expect(result.notes, hasLength(3));
    expect(result.days.expand((d) => d).map((i) => i.id), ['see']);
  });

  test('matches that do not fit the days are counted', () {
    final result = plan([
      for (var i = 0; i < 11; i++) match('a$i', ItemCategory.attraction, 0),
    ]);
    expect(result.days.map((d) => d.length), [3, 3, 3]);
    expect(
      result.notes,
      contains('2 matched attractions did not fit in 3 days.'),
    );
  });
}
