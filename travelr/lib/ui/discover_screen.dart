import 'dart:math';

import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../data/backend.dart';
import '../models.dart';
import 'common.dart';
import 'details_drawer.dart';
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

  /// Identifies the top card, so the buttons can send it off.
  String? _topId;
  var _topCard = GlobalKey<_SwipeCardState>();

  /// Votes on their way to the server, as "group/item". Their cards are hidden
  /// meanwhile, and come back if the vote fails.
  final _voting = <String>{};
  var _undoing = false;

  /// Fetches more once fewer cards than this are left.
  static const _low = 4;
  var _loading = false;
  Object? _loadError;

  Backend get _backend => widget.backend;

  Future<void> _load(String groupId, Set<ItemCategory> categories) async {
    if (!mounted) return;
    Object? error;
    try {
      await _backend.loadDeck(groupId, categories: categories);
    } on Exception catch (e) {
      error = e;
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _loadError = error;
    });
  }

  Future<void> _vote(String groupId, String itemId, bool liked) async {
    final vote = '$groupId/$itemId';
    setState(() {
      _voting.add(vote);
      _loadError = null;
    });
    final saved = await attempt(
      context,
      () => _backend.swipe(groupId, itemId, liked: liked),
    );
    _voting.remove(vote);
    if (!mounted) return;
    setState(() {
      // A fresh card, since the old one has left the screen.
      if (!saved) _topId = null;
    });
  }

  Future<void> _undo(String groupId) async {
    setState(() => _undoing = true);
    await attempt(context, () => _backend.undoSwipe(groupId));
    if (mounted) setState(() => _undoing = false);
  }

  /// "All" stands alone; picking every category one by one turns into it.
  void _toggle(ItemCategory? category) => setState(() {
    _loadError = null;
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
    final group = _backend.group(_groupId ?? '') ?? groups?.firstOrNull;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Travelr'),
        actions: [
          if (group != null)
            SizedBox(
              width: 150,
              child: DropdownButton<String>(
                value: group.id,
                isExpanded: true,
                underline: const SizedBox(),
                alignment: Alignment.centerRight,
                onChanged: (id) => setState(() {
                  _groupId = id;
                  _loadError = null;
                }),
                items: [
                  for (final g in groups ?? const <Group>[])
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
      body: groups == null
          ? const Center(child: CircularProgressIndicator())
          : group == null
          ? const Center(
              child: Text('Create or join a group to start swiping.'),
            )
          : _deck(group),
    );
  }

  Widget _deck(Group group) {
    final fetched = _backend.deck(group.id, categories: _categories);
    final deck = [
      for (final item in fetched.items)
        if (!_voting.contains('${group.id}/${item.id}')) item,
    ];
    if (fetched.hasMore &&
        deck.length < _low &&
        !_loading &&
        _loadError == null) {
      _loading = true;
      final categories = {..._categories};
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _load(group.id, categories),
      );
    }
    final top = deck.firstOrNull;

    final topId = '${group.id}/${top?.id}';
    if (topId != _topId) {
      _topId = topId;
      _topCard = GlobalKey();
    }
    final card = _topCard;

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      child: DetailsDrawer(
        // Around the whole stack, so it also works from on top of the buttons.
        item: top,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (deck.length > 2)
              const _StackEdge(inset: 24, bottom: 0, shade: 0.16),
            if (deck.length > 1) ...[
              const _StackEdge(inset: 12, bottom: 6, shade: 0.25),
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _Card(deck[1]),
              ),
            ],
            if (top == null)
              if (_loadError case final error?)
                LoadError(
                  error: error,
                  onRetry: () => setState(() => _loadError = null),
                )
              else if (fetched.hasMore || _voting.isNotEmpty)
                const Center(child: CircularProgressIndicator())
              else
                const Center(child: Text('No more cards here.'))
            else
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _SwipeCard(
                  key: card,
                  item: top,
                  onSwiped: (liked) => _vote(group.id, top.id, liked),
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
                    color: context.colors.primary,
                    large: true,
                    onPressed: top == null
                        ? null
                        : () => card.currentState?.send(liked: false),
                  ),
                  _RoundButton(
                    tooltip: 'Undo',
                    icon: Icons.undo,
                    onPressed:
                        _backend.canUndo(group.id) &&
                            !_undoing &&
                            _voting.isEmpty
                        ? () => _undo(group.id)
                        : null,
                  ),
                  _RoundButton(
                    tooltip: 'Yes',
                    icon: Icons.favorite,
                    color: AppColors.like,
                    large: true,
                    onPressed: top == null
                        ? null
                        : () => card.currentState?.send(liked: true),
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

class _CategoryBar extends StatelessWidget {
  const _CategoryBar({required this.selected, required this.onSelect});

  /// Empty means all.
  final Set<ItemCategory> selected;
  final ValueChanged<ItemCategory?> onSelect;

  bool _on(ItemCategory? c) =>
      c == null ? selected.isEmpty : selected.contains(c);

  @override
  Widget build(BuildContext context) => Material(
    color: context.colors.surfaceContainerLow.withValues(alpha: 0.88),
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
                          style: TextStyle(
                            fontSize: 14,
                            color: context.colors.onSurfaceVariant,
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

  /// How far the color is from the page's, from 0 to 1.
  final double shade;

  @override
  Widget build(BuildContext context) => Positioned(
    left: inset,
    right: inset,
    bottom: bottom,
    height: 40,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: Color.lerp(
          context.colors.surface,
          context.colors.onSurface,
          shade,
        ),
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
    this.color,
    this.large = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;
  final Color? color;
  final bool large;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    icon: Icon(icon),
    iconSize: large ? 32 : 21,
    onPressed: onPressed,
    style: IconButton.styleFrom(
      fixedSize: Size.square(large ? 58 : 42),
      backgroundColor: context.colors.surfaceContainerLow,
      disabledBackgroundColor: context.colors.surfaceContainerLow,
      foregroundColor: color ?? context.colors.onSurfaceVariant,
      elevation: 3,
      shadowColor: Colors.black38,
    ),
  );
}

/// The top card. It tilts towards the side it is dragged to.
class _SwipeCard extends StatefulWidget {
  const _SwipeCard({super.key, required this.item, required this.onSwiped});

  final Item item;

  /// Called once the card has left the screen. It has to be replaced then.
  final void Function(bool liked) onSwiped;

  @override
  State<_SwipeCard> createState() => _SwipeCardState();
}

class _SwipeCardState extends State<_SwipeCard>
    with SingleTickerProviderStateMixin {
  static const _maxTilt = 10 * pi / 180;

  /// How far the card is dragged: -1 is fully left, 1 is fully right.
  final _drag = ValueNotifier<double>(0);

  /// Carries the card away when a button is pressed.
  late final _flight = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  )..addListener(() => _drag.value = _side * _progress);
  var _side = 0;

  double get _progress => Curves.easeInOut.transform(_flight.value);

  /// Tilts the card and slides it off, as if it had been swiped.
  Future<void> send({required bool liked}) async {
    // Already on its way, by a button or by hand.
    if (_flight.value > 0 || _drag.value != 0) return;
    _side = liked ? 1 : -1;
    await _flight.forward();
    if (mounted) widget.onSwiped(liked);
  }

  @override
  void dispose() {
    _flight.dispose();
    _drag.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _flight,
    builder: (context, card) => FractionalTranslation(
      // Further than its width, since the tilt leaves a corner behind.
      translation: Offset(_side * _progress * 1.3, 0),
      child: IgnorePointer(ignoring: _flight.value > 0, child: card),
    ),
    child: _dismissible(),
  );

  Widget _dismissible() => Dismissible(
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
    final color = yes ? AppColors.swipeYes : context.swipeNo;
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
              color.withValues(alpha: 0.22 * strength.abs()),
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
            child: _facts(),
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
      Row(
        spacing: 8,
        children: [
          Expanded(
            child: Text(
              item.priceLabel,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (item.source case final source?)
            Text(
              source.provider,
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
        ],
      ),
      Row(
        spacing: 8,
        children: [
          _pill(
            Colors.white24,
            const Icon(Icons.star, size: 15, color: Color(0xFFFFB938)),
            item.ratingLabel,
          ),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              // Shrinks rather than wraps when text is large.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: _pill(
                  const Color(0xCC000000),
                  const Icon(
                    Icons.keyboard_arrow_up,
                    size: 17,
                    color: Colors.white,
                  ),
                  'Swipe up for details',
                ),
              ),
            ),
          ),
        ],
      ),
    ],
  );

  Widget _pill(Color color, Icon icon, String text) => DecoratedBox(
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 3,
        children: [
          icon,
          Text(
            text,
            maxLines: 1,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    ),
  );
}
