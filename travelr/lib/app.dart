import 'package:material_ui/material_ui.dart';

import 'data/backend.dart';
import 'theme_setting.dart';
import 'ui/auth_screen.dart';
import 'ui/discover_screen.dart';
import 'ui/groups_screen.dart';
import 'ui/profile_screen.dart';
import 'ui/theme.dart';

class TravelrApp extends StatelessWidget {
  const TravelrApp({super.key, required this.backend, required this.theme});

  final Backend backend;
  final ThemeSetting theme;

  static final _light = buildTheme(Brightness.light);
  static final _dark = buildTheme(Brightness.dark);

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: theme,
    builder: (context, mode, home) => MaterialApp(
      title: 'Travelr',
      // The debug ribbon would cover the header buttons.
      debugShowCheckedModeBanner: false,
      theme: _light,
      darkTheme: _dark,
      themeMode: mode,
      home: home,
    ),
    child: ListenableBuilder(
      listenable: backend,
      builder: (context, _) => switch (backend.authStep) {
        AuthStep.loading => const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        ),
        AuthStep.signedIn => _Home(backend: backend, theme: theme),
        _ => AuthScreen(backend: backend),
      },
    ),
  );
}

class _Home extends StatefulWidget {
  const _Home({required this.backend, required this.theme});

  final Backend backend;
  final ThemeSetting theme;

  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  static const _groupsTab = 1;
  final _groupsNavigator = GlobalKey<NavigatorState>();
  var _tab = 0;

  void _select(int tab) {
    if (tab == _groupsTab && _tab == _groupsTab) {
      _groupsNavigator.currentState?.popUntil((route) => route.isFirst);
    }
    setState(() => _tab = tab);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: IndexedStack(
      index: _tab,
      children: [
        DiscoverScreen(backend: widget.backend),
        // Its own navigator, so the footer stays on the group and plan pages.
        NavigatorPopHandler<Object?>(
          enabled: _tab == _groupsTab,
          onPopWithResult: (_) => _groupsNavigator.currentState?.maybePop(),
          child: Navigator(
            key: _groupsNavigator,
            onGenerateRoute: (settings) => MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => GroupsScreen(backend: widget.backend),
            ),
          ),
        ),
        ProfileScreen(backend: widget.backend, theme: widget.theme),
      ],
    ),
    bottomNavigationBar: _Footer(selected: _tab, onSelect: _select),
  );
}

class _Footer extends StatelessWidget {
  const _Footer({required this.selected, required this.onSelect});

  final int selected;
  final ValueChanged<int> onSelect;

  static const _tabs = [
    (label: 'Discover', icon: Icons.home_outlined, active: Icons.home),
    (label: 'Groups', icon: Icons.groups_outlined, active: Icons.groups),
    (label: 'Profile', icon: Icons.person_outline, active: Icons.person),
  ];

  @override
  Widget build(BuildContext context) => Material(
    color: context.colors.surfaceContainerLow,
    shape: Border(top: BorderSide(color: context.colors.outlineVariant)),
    child: SafeArea(
      top: false,
      child: Row(
        children: [
          for (final (i, tab) in _tabs.indexed)
            Expanded(
              child: Semantics(
                button: true,
                selected: i == selected,
                child: InkWell(
                  onTap: () => onSelect(i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: _tab(
                      context,
                      tab.label,
                      tab.icon,
                      tab.active,
                      i == selected,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );

  Widget _tab(
    BuildContext context,
    String label,
    IconData icon,
    IconData active,
    bool on,
  ) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(
        on ? active : icon,
        size: 22,
        color: on ? context.colors.primary : context.colors.onSurfaceVariant,
      ),
      Text(
        label,
        maxLines: 1,
        style: TextStyle(
          fontSize: 11,
          height: 1.2,
          fontWeight: on ? FontWeight.w600 : FontWeight.w500,
          color: on ? context.colors.primary : context.colors.onSurfaceVariant,
        ),
      ),
    ],
  );
}
