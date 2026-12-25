import 'package:material_ui/material_ui.dart';

import '../data/backend.dart';
import '../models.dart';
import 'common.dart';

/// One category's matches, loaded a page at a time.
class MatchListScreen extends StatefulWidget {
  const MatchListScreen({
    super.key,
    required this.backend,
    required this.groupId,
    required this.category,
  });

  final Backend backend;
  final String groupId;
  final ItemCategory category;

  @override
  State<MatchListScreen> createState() => _MatchListScreenState();
}

class _MatchListScreenState extends State<MatchListScreen> {
  static const _pageSize = 20;
  final _matches = <ItemMatch>[];
  var _loading = false;
  var _more = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  // shortcut: pages are not refreshed by other members' swipes while open;
  // subscribe to the query once Firestore is connected.
  Future<void> _load() async {
    if (_loading) return;
    _loading = true;
    await attempt(context, () async {
      final page = await widget.backend.matches(
        widget.groupId,
        category: widget.category,
        offset: _matches.length,
        limit: _pageSize,
      );
      if (!mounted) return;
      setState(() {
        _matches.addAll(page);
        _more = page.length == _pageSize;
      });
    });
    _loading = false;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.category.label)),
    body: ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      itemCount: _matches.length + (_more ? 1 : 0),
      itemBuilder: (context, i) {
        if (i == _matches.length) {
          return TextButton(onPressed: _load, child: const Text('Load more'));
        }
        final ItemMatch(:item, :yesCount) = _matches[i];
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Card(
            child: ItemTile(
              item,
              subtitle: '$yesCount yes • ★ ${item.rating} • ${item.priceLabel}',
            ),
          ),
        );
      },
    ),
  );
}
