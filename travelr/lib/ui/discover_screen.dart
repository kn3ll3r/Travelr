import 'dart:math';

import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../data/backend.dart';
import '../models.dart';
import 'common.dart';
import 'theme.dart';

/// The swipe deck for one group at a time.
class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key, required this.backend});

  final Backend backend;

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  String? _groupId;

  /// Empty means all.
  var _categories = <ItemCategory>{};

  Backend get _backend => widget.backend;

  /// "All" stands alone; picking every category one by one turns into it.
  void _toggle(ItemCategory? category) => setState(() {
    if (category == null) {
      _categories = {};
      return;
    }
    if (!_categories.remove(category)) _categories.add(category);
    if (_categories.length == ItemCategory.values.length) _categories = {};
  });

  @override
  Widget build(BuildContext context) {
    final groups = _backend.myGroups;
    final group = _backend.group(_groupId ?? '') ?? groups.firstOrNull;
    return Scaffold(
      appBar: AppBar(
        title: Row(
          spacing: 10,
          children: [
            UserAvatar(_backend.currentUser?.name ?? ''),
            const Flexible(
              child: Text('Travelr', overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
        actions: [
          if (group != null)
            SizedBox(
              width: 150,
              child: DropdownButton<String>(
                value: group.id,
                isExpanded: true,
                underline: const SizedBox(),
                alignment: Alignment.centerRight,
                onChanged: (id) => setState(() => _groupId = id),
                items: [
                  for (final g in groups)
                    DropdownMenuItem(
                      value: g.id,
                      alignment: Alignment.centerRight,
                      child: Text(
                        g.settings.name,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(width: 16),
        ],
      ),
      body: group == null
          ? const Center(
              child: Text('Create or join a group to start swiping.'),
            )
          : _deck(group),
    );
  }

  Widget _deck(Group group) {
    final deck = _backend.deck(group.id, categories: _categories);
    final top = deck.firstOrNull;

    void swipe(Item item, bool liked) =>
        attempt(context, () => _backend.swipe(group.id, item.id, liked: liked));

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      child: _SwipeUp(
        // Around the whole stack, so it also works from on top of the buttons.
        onSwipeUp: top == null ? null : () => showItemDetails(context, top),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (deck.length > 2)
              const _StackEdge(inset: 24, bottom: 0, shade: 0xFFD3D4D6),
            if (deck.length > 1) ...[
              const _StackEdge(inset: 12, bottom: 6, shade: 0xFFBFC1C4),
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _Card(deck[1]),
              ),
            ],
            if (top == null)
              const Center(child: Text('No more cards here.'))
            else
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _SwipeCard(
                  key: ValueKey('${group.id}/${top.id}'),
                  item: top,
                  onSwiped: (liked) => swipe(top, liked),
                ),
              ),
            Positioned(
              top: 10,
              left: 10,
              right: 10,
              child: Center(
                child: _CategoryBar(selected: _categories, onSelect: _toggle),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 26,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 22,
                children: [
                  _RoundButton(
                    tooltip: 'No',
                    icon: Icons.close,
                    color: AppColors.coral,
                    large: true,
                    onPressed: top == null ? null : () => swipe(top, false),
                  ),
                  _RoundButton(
                    tooltip: 'Undo',
                    icon: Icons.undo,
                    onPressed: _backend.canUndo(group.id)
                        ? () => attempt(
                            context,
                            () => _backend.undoSwipe(group.id),
                          )
                        : null,
                  ),
                  _RoundButton(
                    tooltip: 'Yes',
                    icon: Icons.favorite,
                    color: AppColors.like,
                    large: true,
                    onPressed: top == null ? null : () => swipe(top, true),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Reports an upward swipe, whether it is a quick flick or a slow drag.
class _SwipeUp extends StatefulWidget {
  const _SwipeUp({required this.onSwipeUp, required this.child});

  final VoidCallback? onSwipeUp;
  final Widget child;

  @override
  State<_SwipeUp> createState() => _SwipeUpState();
}

class _SwipeUpState extends State<_SwipeUp> {
  static const _minDistance = 60.0;
  static const _minVelocity = 300.0;
  var _dy = 0.0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onVerticalDragStart: (_) => _dy = 0,
    onVerticalDragUpdate: (details) => _dy += details.delta.dy,
    onVerticalDragEnd: (details) {
      final velocity = details.primaryVelocity ?? 0;
      if (velocity < -_minVelocity ||
          (_dy < -_minDistance && velocity < _minVelocity)) {
        widget.onSwipeUp?.call();
      }
    },
    child: widget.child,
  );
}

class _CategoryBar extends StatelessWidget {
  const _CategoryBar({required this.selected, required this.onSelect});

  /// Empty means all.
  final Set<ItemCategory> selected;
  final ValueChanged<ItemCategory?> onSelect;

  bool _on(ItemCategory? c) =>
      c == null ? selected.isEmpty : selected.contains(c);

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.surface.withValues(alpha: 0.88),
    elevation: 3,
    shadowColor: Colors.black38,
    borderRadius: BorderRadius.circular(24),
    clipBehavior: Clip.antiAlias,
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.all(3),
      child: Row(
        spacing: 3,
        children: [
          for (final c in [null, ...ItemCategory.values])
            Semantics(
              button: true,
              selected: _on(c),
              child: _on(c)
                  ? GradientPill(
                      label: c?.label ?? 'All',
                      onTap: () => onSelect(c),
                    )
                  : InkWell(
                      borderRadius: BorderRadius.circular(24),
                      onTap: () => onSelect(c),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 9,
                        ),
                        child: Text(
                          c?.label ?? 'All',
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                    ),
            ),
        ],
      ),
    ),
  );
}

/// The visible bottom edge of a card further down the deck.
class _StackEdge extends StatelessWidget {
  const _StackEdge({
    required this.inset,
    required this.bottom,
    required this.shade,
  });

  final double inset;
  final double bottom;
  final int shade;

  @override
  Widget build(BuildContext context) => Positioned(
    left: inset,
    right: inset,
    bottom: bottom,
    height: 40,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: Color(shade),
        borderRadius: BorderRadius.circular(16),
      ),
    ),
  );
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.color = AppColors.muted,
    this.large = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;
  final Color color;
  final bool large;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    icon: Icon(icon),
    iconSize: large ? 32 : 21,
    onPressed: onPressed,
    style: IconButton.styleFrom(
      fixedSize: Size.square(large ? 58 : 42),
      backgroundColor: AppColors.surface,
      disabledBackgroundColor: AppColors.surface,
      foregroundColor: color,
      elevation: 3,
      shadowColor: Colors.black38,
    ),
  );
}

/// The top card. It tilts towards the side it is dragged to.
class _SwipeCard extends StatefulWidget {
  const _SwipeCard({super.key, required this.item, required this.onSwiped});

  final Item item;
  final ValueChanged<bool> onSwiped;

  @override
  State<_SwipeCard> createState() => _SwipeCardState();
}

class _SwipeCardState extends State<_SwipeCard> {
  static const _maxTilt = 10 * pi / 180;

  /// How far the card is dragged: -1 is fully left, 1 is fully right.
  final _drag = ValueNotifier<double>(0);

  @override
  void dispose() {
    _drag.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Dismissible(
    key: ValueKey(widget.item.id),
    // Without this the empty slot would shrink before the next card shows.
    resizeDuration: null,
    onUpdate: (details) =>
        _drag.value = details.direction == DismissDirection.startToEnd
        ? details.progress
        : -details.progress,
    onDismissed: (direction) =>
        widget.onSwiped(direction == DismissDirection.startToEnd),
    child: ValueListenableBuilder(
      valueListenable: _drag,
      // Lets a screen reader open the details without the swipe.
      child: Semantics(
        customSemanticsActions: {
          const CustomSemanticsAction(label: 'Show details'): () =>
              showItemDetails(context, widget.item),
        },
        child: _Card(widget.item),
      ),
      builder: (context, drag, card) {
        // Both peak before the card is let go, the color well before the tilt.
        final strength = (drag * 2).clamp(-1.0, 1.0);
        final flood = (drag * 5).clamp(-1.0, 1.0);
        return Transform.rotate(
          angle: strength * _maxTilt,
          alignment: Alignment.bottomCenter,
          child: Stack(
            fit: StackFit.expand,
            children: [card!, if (flood != 0) _tint(flood)],
          ),
        );
      },
    ),
  );

  /// Floods the side the card leans to: green for yes, red for no.
  Widget _tint(double strength) {
    final yes = strength > 0;
    final color = yes ? AppColors.swipeYes : AppColors.swipeNo;
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            begin: yes ? Alignment.centerRight : Alignment.centerLeft,
            end: yes ? Alignment.centerLeft : Alignment.centerRight,
            // Solid well past the edge, since that part leaves the screen.
            stops: const [0.45, 1],
            colors: [
              color.withValues(alpha: 0.55 * strength.abs()),
              color.withValues(alpha: 0),
            ],
          ),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card(this.item);

  final Item item;

  @override
  Widget build(BuildContext context) => Card(
    elevation: 4,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    child: Stack(
      fit: StackFit.expand,
      children: [
        ItemImage(item, iconSize: 96),
        Align(
          alignment: Alignment.bottomCenter,
          child: Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Color(0xD9000000)],
              ),
            ),
            // The bottom leaves room for the buttons laid over the card.
            padding: const EdgeInsets.fromLTRB(16, 64, 16, 88),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: 8,
              children: [
                Expanded(child: _facts()),
                // Bounded, so large text wraps here instead of
                // squeezing the name.
                const SizedBox(
                  width: 84,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 4,
                    children: [
                      Icon(
                        Icons.keyboard_arrow_up,
                        size: 24,
                        color: Colors.white,
                      ),
                      Text(
                        'Swipe up for details',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 11, color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  Widget _facts() => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 6,
    children: [
      Text(
        item.name,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
      ),
      Text(
        item.priceLabel,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
      DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white24,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 3,
            children: [
              const Icon(Icons.star, size: 15, color: Color(0xFFFFB938)),
              Text(
                '${item.rating}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}
