/// Plain data classes shared by the backend, the planner and the UI.
library;

enum ItemCategory {
  hotel('Hotels', '/ night'),
  attraction('Attractions', '/ person'),
  restaurant('Restaurants', '/ person'),
  car('Rental cars', '/ day');

  const ItemCategory(this.label, this.priceUnit);
  final String label;
  final String priceUnit;
}

typedef GeoPoint = ({double lat, double lng});

/// A country and arrival airport the app has items for.
class Destination {
  const Destination(this.country, this.airport, this.location);
  final String country;
  final String airport;
  final GeoPoint location;
}

class Item {
  const Item({
    required this.id,
    required this.category,
    required this.name,
    required this.price,
    required this.rating,
    required this.location,
    this.description = '',
    this.tags = const {},
    this.country = 'Italy',
    this.image,
  });

  final String id;
  final ItemCategory category;
  final String name;
  final String description;

  /// US dollars, per [ItemCategory.priceUnit].
  final double price;
  final double rating;
  final GeoPoint location;
  final Set<String> tags;
  final String country;

  /// Asset path of a photo, if there is one.
  final String? image;

  String get priceLabel =>
      price == 0 ? 'Free' : '\$${price.round()} ${category.priceUnit}';
}

class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    this.preferences = const {},
  });

  final String id;
  final String name;
  final String email;
  final Set<String> preferences;
}

/// The settings an owner chooses when creating or editing a group.
class TripSettings {
  const TripSettings({
    required this.name,
    required this.destination,
    required this.start,
    required this.end,
    required this.priceLimit,
  });

  final String name;
  final Destination destination;
  final DateTime start;
  final DateTime end;

  /// US dollars for the whole group and trip, excluding flights.
  final double priceLimit;

  /// Calendar days, counting both ends. UTC so a clock change can't skew it.
  int get days =>
      DateTime.utc(
        end.year,
        end.month,
        end.day,
      ).difference(DateTime.utc(start.year, start.month, start.day)).inDays +
      1;
}

class Group {
  const Group({
    required this.id,
    required this.ownerId,
    required this.memberIds,
    required this.inviteCode,
    required this.settings,
  });

  final String id;
  final String ownerId;
  final List<String> memberIds;
  final String inviteCode;
  final TripSettings settings;
}

class ItemMatch {
  const ItemMatch(this.item, this.yesCount);
  final Item item;
  final int yesCount;
}

class TripPlan {
  const TripPlan({
    required this.days,
    required this.hotel,
    required this.car,
    required this.totalCost,
    required this.distanceKm,
    required this.priceLimit,
    required this.changes,
    required this.notes,
    required this.airport,
  });

  /// One entry per trip day, each an ordered list of stops.
  final List<List<Item>> days;
  final Item? hotel;
  final Item? car;
  final double totalCost;
  final double distanceKm;
  final double priceLimit;

  /// Cheaper swaps made to meet the price limit.
  final List<String> changes;

  /// Missing categories and matches that did not fit.
  final List<String> notes;
  final GeoPoint airport;

  double get overBy => totalCost > priceLimit ? totalCost - priceLimit : 0;
}
