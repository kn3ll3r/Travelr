import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/backend.dart';
import '../models.dart';
import 'theme.dart';

/// What to tell the user when a backend call fails.
String errorText(Object? error) => error is BackendException
    ? error.message
    : 'Could not reach the server. Check your connection and try again.';

/// Opens a web page outside the app.
Future<void> openLink(BuildContext context, String url) async {
  final messenger = ScaffoldMessenger.of(context);
  final uri = Uri.tryParse(url);
  try {
    // Links come from providers, so nothing but web pages.
    if (uri != null &&
        uri.isScheme('https') &&
        await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      return;
    }
  } on Exception catch (_) {
    // No browser. Falls through to the message.
  }
  messenger.showSnackBar(
    const SnackBar(content: Text('Could not open the link.')),
  );
}

/// Stands in for content that failed to load.
class LoadError extends StatelessWidget {
  const LoadError({super.key, this.error, required this.onRetry});

  final Object? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          Text(errorText(error), textAlign: TextAlign.center),
          TextButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    ),
  );
}

/// Runs a backend call and shows a failure as a snack bar.
Future<bool> attempt(
  BuildContext context,
  Future<void> Function() action,
) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await action();
    return true;
  } on Exception catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(errorText(e))));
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

/// The item's [photo], or its first one. A colored stand-in shows when there is
/// none, and while it loads.
class ItemImage extends StatelessWidget {
  const ItemImage(this.item, {super.key, this.photo, this.iconSize = 32});

  final Item item;
  final ItemPhoto? photo;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final shown = photo ?? item.photos.firstOrNull;
    if (shown == null) return _standIn(context);
    return Image(
      image: shown.onWeb
          ? NetworkImage(shown.location)
          : AssetImage(shown.location),
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      excludeFromSemantics: true,
      loadingBuilder: (_, image, progress) =>
          progress == null ? image : _standIn(context),
      errorBuilder: (_, _, _) => _standIn(context),
    );
  }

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
      subtitle ?? item.summary,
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
      SizedBox(height: 200, child: _Photos(item)),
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
              Text(item.summary),
              if (item.tags.isNotEmpty) Text(item.tags.join(', ')),
              if (item.description.isNotEmpty) Text(item.description),
              if (item.source case ItemSource(:final provider, :final url?))
                OutlinedButton.icon(
                  onPressed: () => openLink(context, url),
                  icon: const Icon(Icons.open_in_new, size: 18),
                  label: Text('View on $provider'),
                ),
            ],
          ),
        ),
      ),
    ],
  );
}

/// An item's photos side by side, each with the credit its author is owed.
class _Photos extends StatefulWidget {
  const _Photos(this.item);

  final Item item;

  @override
  State<_Photos> createState() => _PhotosState();
}

class _PhotosState extends State<_Photos> {
  var _page = 0;

  @override
  Widget build(BuildContext context) {
    final photos = widget.item.photos;
    if (photos.isEmpty) return ItemImage(widget.item, iconSize: 64);
    return Stack(
      fit: StackFit.expand,
      children: [
        PageView(
          onPageChanged: (page) => setState(() => _page = page),
          children: [
            for (final photo in photos)
              ItemImage(widget.item, photo: photo, iconSize: 64),
          ],
        ),
        if (photos[_page] case ItemPhoto(:final author?, :final authorUrl))
          Positioned(
            left: 8,
            right: 72,
            bottom: 8,
            child: Align(
              alignment: Alignment.bottomLeft,
              child: GestureDetector(
                onTap: authorUrl == null
                    ? null
                    : () => openLink(context, authorUrl),
                child: _label('Photo: $author'),
              ),
            ),
          ),
        if (photos.length > 1)
          Positioned(
            right: 8,
            bottom: 8,
            child: _label('${_page + 1} / ${photos.length}'),
          ),
      ],
    );
  }

  Widget _label(String text) => DecoratedBox(
    decoration: BoxDecoration(
      color: Colors.black54,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: Colors.white, fontSize: 12),
      ),
    ),
  );
}
