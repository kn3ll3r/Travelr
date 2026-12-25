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

  // By value, since a group and the list of destinations load separately.
  @override
  bool operator ==(Object other) =>
      other is Destination &&
      other.country == country &&
      other.airport == airport;

  @override
  int get hashCode => Object.hash(country, airport);
}

const _symbols = {'USD': r'$', 'EUR': '€', 'GBP': '£', 'ILS': '₪'};

String currencySymbol(String currency) => _symbols[currency] ?? '$currency ';

/// A whole amount, such as "$1,780" or "CHF 90".
String formatMoney(num amount, String currency) {
  final digits = amount.round().toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+$)'),
    (_) => ',',
  );
  return '${currencySymbol(currency)}$digits';
}

/// What an item costs per [ItemCategory.priceUnit]: exact, or a range up to
/// [max].
class Price {
  const Price(this.amount, {this.max, this.currency = 'USD'});
  final double amount;
  final double? max;
  final String currency;

  /// One number to plan with: the middle of a range.
  double get estimate => max == null ? amount : (amount + max!) / 2;

  String get label => max != null
      ? '${formatMoney(amount, currency)}–${formatMoney(max!, currency)}'
      : amount == 0
      ? 'Free'
      : formatMoney(amount, currency);
}

class ItemPhoto {
  const ItemPhoto(this.location, {this.author, this.authorUrl});

  /// A web address, or the path of a photo bundled with the app.
  final String location;

  /// Who to credit, if the provider asks for it.
  final String? author;
  final String? authorUrl;

  bool get onWeb => location.startsWith('https://');
}

/// Where an item comes from, for the credit and the link providers ask for.
class ItemSource {
  const ItemSource({required this.provider, required this.id, this.url});

  /// As it should be shown, such as "Google Maps".
  final String provider;

  /// The provider's own id for the item.
  final String id;

  /// The page to view or book it.
  final String? url;
}

/// A card, in one format whichever provider it comes from.
class Item {
  const Item({
    required this.id,
    required this.category,
    required this.name,
    required this.location,
    this.price,
    this.rating,
    this.ratingCount,
    this.description = '',
    this.tags = const {},
    this.country = 'Italy',
    this.photos = const [],
    this.source,
    this.soldOut = false,
  });

  final String id;
  final ItemCategory category;
  final String name;
  final String description;

  /// For the group's dates and size where that matters. Null if unknown.
  final Price? price;

  /// Out of 5. Null if nobody has rated it.
  final double? rating;
  final int? ratingCount;
  final GeoPoint location;

  /// Named like the backend's preference options, not the provider's types.
  final Set<String> tags;
  final String country;

  /// Best first.
  final List<ItemPhoto> photos;

  /// Null for hand-made items.
  final ItemSource? source;

  /// Not available on the group's dates.
  final bool soldOut;

  String get priceLabel {
    if (soldOut) return 'Sold out on your dates';
    final price = this.price;
    if (price == null) return 'Price not listed';
    return price.label == 'Free'
        ? 'Free'
        : '${price.label} ${category.priceUnit}';
  }

  String get ratingLabel => switch ((rating, ratingCount)) {
    (null, _) => 'No rating yet',
    (final rating?, null) => '$rating',
    (final rating?, final count?) => '$rating ($count)',
  };

  /// Price, rating and, as providers ask, where they come from.
  String get summary => [
    priceLabel,
    rating == null ? ratingLabel : '★ $ratingLabel',
    ?source?.provider,
  ].join(' • ');
}

/// What the other people in a group may know about someone.
class Member {
  const Member({required this.id, required this.name});

  final String id;
  final String name;
}

/// The signed-in user.
class AppUser extends Member {
  const AppUser({
    required super.id,
    required super.name,
    required this.email,
    this.preferences = const {},
  });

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
    this.currency = 'USD',
  });

  final String name;
  final Destination destination;
  final DateTime start;
  final DateTime end;

  /// For the whole group and trip, excluding flights.
  final double priceLimit;
  final String currency;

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
    this.currency = 'USD',
    this.unpriced = 0,
  });

  /// One entry per trip day, each an ordered list of stops.
  final List<List<Item>> days;
  final Item? hotel;
  final Item? car;
  final double totalCost;
  final String currency;

  /// Planned items whose price is unknown, and so missing from [totalCost].
  final int unpriced;
  final double distanceKm;
  final double priceLimit;

  /// Cheaper swaps made to meet the price limit.
  final List<String> changes;

  /// Missing categories and matches that did not fit.
  final List<String> notes;
  final GeoPoint airport;

  /// Ends in a plus when some prices are missing.
  String get totalLabel =>
      '${formatMoney(totalCost, currency)}${unpriced > 0 ? '+' : ''}';

  double get overBy => totalCost > priceLimit ? totalCost - priceLimit : 0;
}
