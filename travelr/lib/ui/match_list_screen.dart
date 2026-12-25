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
  final _matches = <ItemMatch>[];
  Object? _next;
  Object? _error;
  var _loading = false;
  var _done = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  // shortcut: pages are not refreshed by other members' swipes while open;
  // subscribe to the query once Firestore is connected.
  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    MatchPage? page;
    Object? error;
    try {
      page = await widget.backend.matches(
        widget.groupId,
        category: widget.category,
        after: _next,
      );
    } on Exception catch (e) {
      error = e;
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = error;
      if (page == null) return;
      _matches.addAll(page.matches);
      _next = page.next;
      _done = page.next == null;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.category.label)),
    body: ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      itemCount: _matches.length + (_done ? 0 : 1),
      itemBuilder: (context, i) {
        if (i == _matches.length) {
          if (_error case final error?) {
            return LoadError(error: error, onRetry: _load);
          }
          return _loading
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(12),
                    child: CircularProgressIndicator(),
                  ),
                )
              : TextButton(onPressed: _load, child: const Text('Load more'));
        }
        final ItemMatch(:item, :yesCount) = _matches[i];
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Card(
            child: ItemTile(item, subtitle: '$yesCount yes • ${item.summary}'),
          ),
        );
      },
    ),
  );
}
