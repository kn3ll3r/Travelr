import 'package:material_ui/material_ui.dart';

import '../data/backend.dart';
import '../models.dart';
import 'group_form_screen.dart';
import 'group_screen.dart';
import 'theme.dart';

class GroupsScreen extends StatelessWidget {
  const GroupsScreen({super.key, required this.backend});

  final Backend backend;

  void _open(NavigatorState navigator, String groupId) => navigator.push(
    MaterialPageRoute<void>(
      builder: (_) => GroupScreen(backend: backend, groupId: groupId),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Groups')),
    // Listens itself: routes don't rebuild when their navigator's parent does.
    body: ListenableBuilder(
      listenable: backend,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
        children: [
          if (backend.myGroups == null)
            const Center(child: CircularProgressIndicator()),
          for (final group in backend.myGroups ?? const <Group>[])
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: context.colors.primaryContainer,
                    child: Icon(Icons.groups, color: context.colors.primary),
                  ),
                  title: Text(
                    group.settings.name,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    '${group.settings.destination.country} • '
                    '${group.settings.days} days',
                    style: TextStyle(color: context.colors.onSurfaceVariant),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _open(Navigator.of(context), group.id),
                ),
              ),
            ),
        ],
      ),
    ),
    floatingActionButton: FloatingActionButton.extended(
      icon: const Icon(Icons.add),
      label: const Text('New group'),
      onPressed: () async {
        final navigator = Navigator.of(context);
        final id = await navigator.push<String>(
          MaterialPageRoute(builder: (_) => GroupFormScreen(backend: backend)),
        );
        if (id != null) _open(navigator, id);
      },
    ),
  );
}
