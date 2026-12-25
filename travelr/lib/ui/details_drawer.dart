import 'package:material_ui/material_ui.dart';

import '../models.dart';
import 'common.dart';
import 'theme.dart';

/// Lets an upward swipe on [child] pull up the details of [item]. The panel
/// follows the finger, both on the way up and on the way back down.
class DetailsDrawer extends StatefulWidget {
  const DetailsDrawer({super.key, required this.item, required this.child});

  /// Nothing can be pulled up while this is null.
  final Item? item;
  final Widget child;

  @override
  State<DetailsDrawer> createState() => _DetailsDrawerState();
}

class _DetailsDrawerState extends State<DetailsDrawer>
    with SingleTickerProviderStateMixin {
  static const _flick = 300.0;

  final _portal = OverlayPortalController();
  final _panel = GlobalKey();

  /// How much of the panel is up, from 0 to 1.
  late final _raised = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 250),
  );

  /// Kept while the panel is up, even if the deck moves on.
  Item? _item;
  var _raisedAtStart = 0.0;
  var _dragged = 0.0;
  var _dragging = false;

  @override
  void dispose() {
    _raised.dispose();
    super.dispose();
  }

  void _start(DragStartDetails _) {
    _raised.stop();
    _raisedAtStart = _raised.value;
    _dragged = 0;
    _dragging = true;
  }

  void _update(DragUpdateDetails details) {
    _dragged += details.delta.dy;
    if (!_portal.isShowing) {
      if (_dragged >= 0 || widget.item == null) return;
      setState(() => _item = widget.item);
      _portal.show();
      // The height is a guess until the panel has been laid out once.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _dragging) _follow();
      });
    }
    _follow();
  }

  void _follow() {
    final height =
        _panel.currentContext?.size?.height ??
        MediaQuery.sizeOf(context).height / 2;
    _raised.value = _raisedAtStart - _dragged / height;
  }

  void _end(DragEndDetails details) {
    _dragging = false;
    if (!_portal.isShowing) return;
    final velocity = details.primaryVelocity ?? 0;
    _settle(
      up: velocity.abs() > _flick
          ? velocity < 0
          // A slow drag only has to go a fifth of the way.
          : _raised.value > (_raisedAtStart < 0.5 ? 0.2 : 0.8),
    );
  }

  Future<void> _settle({required bool up}) async {
    if (up) {
      _raised.animateTo(1, curve: Curves.easeOutCubic);
      return;
    }
    await _raised.animateBack(0, curve: Curves.easeOutCubic);
    if (mounted) setState(_portal.hide);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_portal.isShowing,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _settle(up: false);
    },
    child: OverlayPortal(
      controller: _portal,
      // Above the footer too.
      overlayLocation: OverlayChildLocation.rootOverlay,
      overlayChildBuilder: _overlay,
      child: _draggable(widget.child),
    ),
  );

  Widget _draggable(Widget child) => GestureDetector(
    onVerticalDragStart: _start,
    onVerticalDragUpdate: _update,
    onVerticalDragEnd: _end,
    child: child,
  );

  Widget _overlay(BuildContext context) => AnimatedBuilder(
    animation: _raised,
    builder: (context, panel) => Stack(
      children: [
        ModalBarrier(
          color: Colors.black.withValues(alpha: 0.54 * _raised.value),
          semanticsLabel: 'Close details',
          onDismiss: () => _settle(up: false),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: FractionalTranslation(
            translation: Offset(0, 1 - _raised.value),
            child: panel,
          ),
        ),
      ],
    ),
    child: _draggable(
      ConstrainedBox(
        key: _panel,
        constraints: BoxConstraints(
          maxWidth: 640,
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
        ),
        child: Material(
          color: context.colors.surfaceContainerLow,
          clipBehavior: Clip.antiAlias,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          child: SafeArea(top: false, child: ItemDetails(_item!)),
        ),
      ),
    ),
  );
}
