/// Hand-made stub data for one destination. Prices and ratings are invented.
library;

import '../models.dart';

const sampleDestinations = [
  Destination('Italy', 'Naples (NAP)', (lat: 40.886, lng: 14.291)),
];

/// Each option matches the tag of the same name on the items below. Names are
/// unique across categories, since a user's choices are stored as one set.
const samplePreferences = {
  ItemCategory.hotel: ['Pool', 'Sea view', 'Garden', 'Low cost', 'Luxury'],
  ItemCategory.restaurant: ['Pizza', 'Seafood', 'Traditional', 'Fine dining'],
  ItemCategory.attraction: [
    'Nature',
    'Museums',
    'History',
    'Beaches',
    'Food experiences',
    'Nightlife',
  ],
  ItemCategory.car: ['Small', 'Convertible', 'SUV', 'Van'],
};

const _amalfi = (lat: 40.634, lng: 14.602);
const _positano = (lat: 40.628, lng: 14.485);
const _ravello = (lat: 40.649, lng: 14.612);
const _praiano = (lat: 40.612, lng: 14.533);
const _sorrento = (lat: 40.626, lng: 14.376);
const _pompeii = (lat: 40.751, lng: 14.487);
const _capri = (lat: 40.551, lng: 14.242);

Item _item(
  String id,
  ItemCategory category,
  String name,
  double? price,
  double? rating,
  GeoPoint location,
  Set<String> tags, {
  double? maxPrice,
  List<String> morePhotos = const [],
}) => Item(
  id: id,
  category: category,
  name: name,
  price: price == null ? null : Price(price, max: maxPrice),
  rating: rating,
  location: location,
  tags: tags,
  description: 'Sample listing for testing.',
  photos: [
    for (final photo in [id, ...morePhotos])
      ItemPhoto('assets/stub/$photo.jpg'),
  ],
);

Item _hotel(
  String id,
  String name,
  double price,
  double rating,
  GeoPoint at,
  Set<String> tags, {
  List<String> morePhotos = const [],
}) => _item(
  id,
  ItemCategory.hotel,
  name,
  price,
  rating,
  at,
  tags,
  morePhotos: morePhotos,
);
Item _car(String id, String name, double price, double rating, String tag) =>
    _item(
      id,
      ItemCategory.car,
      name,
      price,
      rating,
      sampleDestinations.first.location,
      {tag},
    );
Item _food(
  String id,
  String name,
  double? price,
  double rating,
  GeoPoint at,
  Set<String> tags, {
  double? maxPrice,
}) => _item(
  id,
  ItemCategory.restaurant,
  name,
  price,
  rating,
  at,
  tags,
  maxPrice: maxPrice,
);
Item _see(
  String id,
  String name,
  double price,
  double? rating,
  GeoPoint at,
  String tag,
) => _item(id, ItemCategory.attraction, name, price, rating, at, {tag});

/// A few have gaps, as real listings do: several photos (h1), a price range
/// (r2), no price (r4) and no rating (a21).
final sampleItems = <Item>[
  _hotel(
    'h1',
    'Azure Cliff Hotel',
    245,
    4.9,
    _positano,
    {'Pool', 'Sea view', 'Luxury'},
    morePhotos: ['a1', 'a8'],
  ),
  _hotel('h2', 'Lemon Grove Inn', 150, 4.6, _amalfi, {'Garden'}),
  _hotel('h3', 'Villa Belvedere', 310, 4.8, _ravello, {
    'Garden',
    'Sea view',
    'Luxury',
  }),
  _hotel('h4', 'Marina Rooms', 95, 4.1, _praiano, {'Low cost'}),
  _hotel('h5', 'Sorrento Terrace', 130, 4.4, _sorrento, {'Pool', 'Sea view'}),
  _car('c1', 'Fiat 500 Cabrio', 58, 4.7, 'Convertible'),
  _car('c2', 'Fiat Panda', 35, 4.2, 'Small'),
  _car('c3', 'Jeep Renegade', 72, 4.5, 'SUV'),
  _car('c4', 'Seven-seat van', 110, 4.3, 'Van'),
  _food('r1', 'Trattoria del Porto', 35, 4.6, _amalfi, {'Traditional'}),
  _food('r2', 'La Terrazza Gialla', 50, 4.8, _positano, {
    'Fine dining',
    'Seafood',
  }, maxPrice: 90),
  _food('r3', 'Pizzeria Nonna Rosa', 18, 4.5, _sorrento, {'Pizza'}),
  _food('r4', 'Giardino di Ravello', null, 4.7, _ravello, {'Fine dining'}),
  _food('r5', 'Scoglio Blu', 45, 4.4, _praiano, {'Seafood'}),
  _food('r6', 'Forno Antico', 15, 4.3, _pompeii, {'Pizza', 'Traditional'}),
  _food('r7', 'Faraglioni Table', 85, 4.6, _capri, {'Fine dining', 'Seafood'}),
  _see('a1', 'Positano Sunset Trail', 0, 4.9, _positano, 'Nature'),
  _see('a2', 'Amalfi Cathedral', 5, 4.7, _amalfi, 'History'),
  _see('a3', 'Path of the Gods', 0, 4.9, _praiano, 'Nature'),
  _see('a4', 'Villa Rufolo Gardens', 10, 4.7, _ravello, 'Nature'),
  _see('a5', 'Villa Cimbrone', 12, 4.8, _ravello, 'History'),
  _see('a6', 'Pompeii ruins', 20, 4.8, _pompeii, 'History'),
  _see('a7', 'Blue Grotto', 25, 4.5, _capri, 'Nature'),
  _see('a8', 'Spiaggia Grande', 0, 4.4, _positano, 'Beaches'),
  _see('a9', 'Fiordo di Furore', 0, 4.3, _praiano, 'Beaches'),
  _see('a10', 'Paper Museum', 8, 4.2, _amalfi, 'Museums'),
  _see('a11', 'Emerald Grotto', 10, 4.1, _praiano, 'Nature'),
  _see('a12', 'Correale Museum', 9, 4.0, _sorrento, 'Museums'),
  _see('a13', 'Marina Grande', 0, 4.5, _sorrento, 'Beaches'),
  _see('a14', 'Valle delle Ferriere', 0, 4.6, _amalfi, 'Nature'),
  _see('a15', 'Limoncello tasting', 30, 4.6, _sorrento, 'Food experiences'),
  _see('a16', 'Cooking class', 80, 4.8, _amalfi, 'Food experiences'),
  _see('a17', 'Boat tour of the coast', 75, 4.8, _positano, 'Beaches'),
  _see('a18', 'Monte Solaro chairlift', 14, 4.7, _capri, 'Nature'),
  _see('a19', 'Herculaneum', 16, 4.7, _pompeii, 'History'),
  _see('a20', 'Beach club evening', 40, 4.0, _positano, 'Nightlife'),
  _see('a21', 'Coral and Cameo Museum', 5, null, _ravello, 'Museums'),
  _see('a22', 'Ravello Festival concert', 45, 4.6, _ravello, 'Nightlife'),
  _see('a23', 'Minori Roman villa', 0, 4.1, _amalfi, 'History'),
];
