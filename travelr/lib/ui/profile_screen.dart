import 'package:material_ui/material_ui.dart';

import '../data/backend.dart';
import '../models.dart';
import '../theme_setting.dart';
import 'common.dart';
import 'theme.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.backend, required this.theme});

  final Backend backend;
  final ThemeSetting theme;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _code = TextEditingController();

  /// Preferences as just tapped, until the backend has them.
  Set<String>? _chosen;
  var _saving = false;

  Backend get _backend => widget.backend;

  /// Saves one at a time, so quick taps can't overwrite each other.
  Future<void> _choose(Set<String> preferences) async {
    setState(() => _chosen = preferences);
    if (_saving) return;
    _saving = true;
    Set<String>? sent;
    var saved = true;
    while (saved && mounted && !identical(sent, _chosen)) {
      final next = sent = _chosen!;
      saved = await attempt(context, () => _backend.savePreferences(next));
    }
    _saving = false;
    if (mounted) setState(() => _chosen = null);
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    final messenger = ScaffoldMessenger.of(context);
    if (await attempt(context, () => _backend.joinGroup(_code.text))) {
      _code.clear();
      messenger.showSnackBar(const SnackBar(content: Text('Joined.')));
    }
  }

  Future<void> _delete() async {
    if (await confirm(
          context,
          'Delete account?',
          'This removes your account and swipes. It cannot be undone.',
          'Delete',
        ) &&
        mounted) {
      await attempt(context, _backend.deleteAccount);
    }
  }

  Widget _darkMode() => Card(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 4,
        children: [
          const Row(
            spacing: 8,
            children: [
              Icon(Icons.dark_mode_outlined, size: 20),
              Expanded(
                child: Text(
                  'Dark mode',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          ValueListenableBuilder(
            valueListenable: widget.theme,
            builder: (context, mode, _) => SegmentedButton<ThemeMode>(
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(
                selectedBackgroundColor: context.colors.primaryContainer,
                selectedForegroundColor: context.colors.onSurface,
                side: BorderSide(color: context.colors.outlineVariant),
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              segments: const [
                ButtonSegment(value: ThemeMode.dark, label: Text('On')),
                ButtonSegment(value: ThemeMode.light, label: Text('Off')),
                ButtonSegment(
                  value: ThemeMode.system,
                  label: Text('Auto'),
                  tooltip: 'Same as the device',
                ),
              ],
              selected: {mode},
              onSelectionChanged: (choice) =>
                  widget.theme.choose(choice.single),
            ),
          ),
        ],
      ),
    ),
  );

  /// One card of options, such as everything about hotels.
  Widget _subject(
    Set<String> chosen,
    ItemCategory category,
    List<String> options,
  ) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 4,
          children: [
            Row(
              spacing: 8,
              children: [
                Icon(
                  categoryIcon(category),
                  size: 20,
                  color: context.categoryColor(category),
                ),
                Expanded(
                  child: Text(
                    category.label,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              children: [
                for (final option in options)
                  FilterChip(
                    label: Text(option),
                    selected: chosen.contains(option),
                    onSelected: (on) => _choose(
                      on ? {...chosen, option} : chosen.difference({option}),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final user = _backend.currentUser!;
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(user.name, style: Theme.of(context).textTheme.headlineSmall),
          Text(user.email),
          const SizedBox(height: 16),
          _darkMode(),
          const SizedBox(height: 16),
          const Text('What do you like? This changes the order of your cards.'),
          for (final MapEntry(key: category, value: options)
              in _backend.preferenceOptions.entries)
            _subject(_chosen ?? user.preferences, category, options),
          const SizedBox(height: 16),
          TextField(
            controller: _code,
            decoration: InputDecoration(
              labelText: 'Invite code or link',
              suffixIcon: TextButton(
                onPressed: _join,
                child: const Text('Join group'),
              ),
            ),
          ),
          const SizedBox(height: 32),
          OutlinedButton(
            onPressed: () => attempt(context, _backend.signOut),
            child: const Text('Sign out'),
          ),
          TextButton(onPressed: _delete, child: const Text('Delete account')),
        ],
      ),
    );
  }
}
