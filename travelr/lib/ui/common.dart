import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../data/backend.dart';
import '../models.dart';
import 'theme.dart';

/// Runs a backend write and shows a refusal as a snack bar.
Future<bool> attempt(
  BuildContext context,
  Future<void> Function() action,
) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await action();
    return true;
  } on BackendException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
    return false;
  }
}

Future<bool> confirm(
  BuildContext context,
  String title,
  String message,
  String action,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

IconData categoryIcon(ItemCategory category) => switch (category) {
  ItemCategory.hotel => Icons.hotel,
  ItemCategory.attraction => Icons.landscape,
  ItemCategory.restaurant => Icons.restaurant,
  ItemCategory.car => Icons.directions_car,
};

/// The item's photo, or a colored stand-in when it has none.
class ItemImage extends StatelessWidget {
  const ItemImage(this.item, {super.key, this.iconSize = 32});

  final Item item;
  final double iconSize;

  @override
  Widget build(BuildContext context) => switch (item.image) {
    null => _standIn(context),
    final image => Image.asset(
      image,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => _standIn(context),
    ),
  };

  Widget _standIn(BuildContext context) {
    // The category sets the color; the item shifts it slightly.
    final base = HSLColor.fromColor(context.categoryColor(item.category));
    final hue = (base.hue + item.id.hashCode % 31 - 15) % 360;
    Color shade(double light) =>
        HSLColor.fromAHSL(1, hue, min(base.saturation, 0.42), light).toColor();
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [shade(0.8), shade(0.55)],
        ),
      ),
      child: Center(
        child: Icon(
          categoryIcon(item.category),
          size: iconSize,
          color: Colors.white,
        ),
      ),
    );
  }
}

/// A user's initial in a colored circle.
class UserAvatar extends StatelessWidget {
  const UserAvatar(this.name, {super.key, this.radius = 16});

  final String name;
  final double radius;

  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: radius,
    backgroundColor: context.categoryColor(
      ItemCategory.values[name.hashCode % ItemCategory.values.length],
    ),
    child: Text(
      name.isEmpty ? '?' : name.characters.first.toUpperCase(),
      textScaler: TextScaler.noScaling,
      style: TextStyle(
        color: Colors.white,
        fontSize: radius * 0.9,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

/// A row for an item that opens its details.
class ItemTile extends StatelessWidget {
  const ItemTile(this.item, {super.key, this.subtitle});

  final Item item;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
    leading: ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        width: 60,
        height: 40,
        child: ItemImage(item, iconSize: 22),
      ),
    ),
    title: Text(
      item.name,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
    ),
    subtitle: Text(
      subtitle ?? '${item.priceLabel} • ★ ${item.rating}',
      style: TextStyle(fontSize: 13, color: context.colors.onSurfaceVariant),
    ),
    trailing: const Icon(Icons.arrow_outward, size: 20),
    onTap: () => showItemDetails(context, item),
  );
}

void showItemDetails(BuildContext context, Item item) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    clipBehavior: Clip.antiAlias,
    backgroundColor: context.colors.surfaceContainerLow,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) => SafeArea(child: ItemDetails(item)),
  );
}

/// Everything about an item, for a panel at the bottom of the screen.
class ItemDetails extends StatelessWidget {
  const ItemDetails(this.item, {super.key});

  final Item item;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      // Outside the scroll view, so there is always a part to drag down by.
      SizedBox(height: 200, child: ItemImage(item, iconSize: 64)),
      Flexible(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Text(
                item.name,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text('${item.priceLabel} • ★ ${item.rating}'),
              if (item.tags.isNotEmpty) Text(item.tags.join(', ')),
              Text(item.description),
            ],
          ),
        ),
      ),
    ],
  );
}
