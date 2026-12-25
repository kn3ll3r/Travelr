import 'package:flutter_test/flutter_test.dart';
import 'package:travelr/models.dart';
import 'package:travelr/planner.dart';

const at = (lat: 40.6, lng: 14.6);

ItemMatch match(
  String id,
  ItemCategory category,
  double? price, [
  int votes = 1,
]) => ItemMatch(
  Item(
    id: id,
    category: category,
    name: id,
    price: price == null ? null : Price(price),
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

  test('an unknown price is reported and never picked as cheaper', () {
    final result = plan([
      match('dear', ItemCategory.hotel, 200, 3),
      match('mystery', ItemCategory.hotel, null),
    ], limit: 500);
    expect(result.hotel!.id, 'dear');
    expect(result.changes, isEmpty);
    expect(result.unpriced, 0);

    final only = plan([match('mystery', ItemCategory.hotel, null)]);
    expect(only.hotel!.id, 'mystery');
    expect(only.unpriced, 1);
    expect(only.totalLabel, r'$0+');
    expect(
      only.notes,
      contains('1 price is unknown, so the total will be higher.'),
    );
  });

  test('sold out, ranged and foreign prices', () {
    Item hotel(String id, Price price, {bool soldOut = false}) => Item(
      id: id,
      category: ItemCategory.hotel,
      name: id,
      location: at,
      price: price,
      soldOut: soldOut,
    );
    final gone = plan([
      ItemMatch(hotel('gone', const Price(10), soldOut: true), 4),
      ItemMatch(hotel('range', const Price(50, max: 150)), 1),
    ]);
    expect(gone.hotel!.id, 'range');
    // The middle, 100 × 2 rooms × 2 nights.
    expect(gone.totalCost, 400);
    expect(gone.notes, contains('1 matched but sold out on your dates.'));

    final foreign = plan([
      ItemMatch(hotel('euro', const Price(90, currency: 'EUR')), 1),
    ]);
    expect(foreign.totalCost, 0);
    expect(foreign.unpriced, 1);
  });

  test('labels say what is unknown instead of guessing', () {
    Item food({Price? price, double? rating, int? count}) => Item(
      id: 'x',
      category: ItemCategory.restaurant,
      name: 'x',
      location: at,
      price: price,
      rating: rating,
      ratingCount: count,
    );
    expect(food().summary, 'Price not listed • No rating yet');
    expect(food(price: const Price(0)).priceLabel, 'Free');
    expect(
      food(
        price: const Price(1200, max: 1500, currency: 'EUR'),
        rating: 4.5,
        count: 87,
      ).summary,
      startsWith('€1,200–€1,500 '),
    );
    expect(food(rating: 4.5, count: 87).ratingLabel, '4.5 (87)');
  });
}
