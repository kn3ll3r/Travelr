import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/backend.dart';
import '../data/demo_tools.dart';
import '../models.dart';
import 'common.dart';
import 'group_form_screen.dart';
import 'match_list_screen.dart';
import 'plan_screen.dart';
import 'theme.dart';

class GroupScreen extends StatelessWidget {
  const GroupScreen({super.key, required this.backend, required this.groupId});

  final Backend backend;
  final String groupId;

  void _push(BuildContext context, Widget screen) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));

  void _invite(BuildContext context, Group group) {
    final link = 'https://travelr.example/join/${group.inviteCode}';
    showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Invite people'),
        content: SelectableText(link),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: link));
              Navigator.pop(dialog);
            },
            child: const Text('Copy link'),
          ),
          if (backend case final DemoTools demo)
            TextButton(
              onPressed: () {
                Navigator.pop(dialog);
                attempt(context, () => demo.addDemoMember(groupId));
              },
              child: const Text('Add demo member'),
            ),
        ],
      ),
    );
  }

  /// Confirms, leaves the page, then runs a delete or exit.
  Future<void> _leave(
    BuildContext context,
    String title,
    String message,
    String action,
    Future<void> Function(String) run,
  ) async {
    if (!await confirm(context, title, message, action)) return;
    if (!context.mounted) return;
    if (await attempt(context, () => run(groupId)) && context.mounted) {
      Navigator.pop(context);
    }
  }

  Future<void> _transfer(BuildContext context, Group group) async {
    final others = [
      for (final m in backend.members(groupId))
        if (m.id != group.ownerId) m,
    ];
    final next = await showDialog<Member>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: const Text('New owner'),
        children: [
          if (others.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text('Invite someone first.'),
            ),
          for (final m in others)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialog, m),
              child: Text(m.name),
            ),
        ],
      ),
    );
    if (next != null && context.mounted) {
      await attempt(context, () => backend.transferOwnership(groupId, next.id));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: backend,
    builder: (context, _) {
      final group = backend.group(groupId);
      // Briefly true while popping after a delete or exit.
      if (group == null) return Scaffold(appBar: AppBar());
      final owner = group.ownerId == backend.currentUser?.id;
      return Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                group.settings.name,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 18),
              ),
              Row(
                spacing: 2,
                children: [
                  Icon(
                    Icons.location_on,
                    size: 13,
                    color: context.colors.onSurfaceVariant,
                  ),
                  Flexible(
                    child: Text(
                      group.settings.destination.country,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                        color: context.colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton.icon(
              onPressed: () => _invite(context, group),
              icon: const Icon(Icons.person_add, size: 17),
              label: const Text('Add'),
              style: TextButton.styleFrom(
                backgroundColor: context.colors.primaryContainer,
                visualDensity: VisualDensity.compact,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            const SizedBox(width: 4),
            PopupMenuButton<VoidCallback>(
              tooltip: 'Group options',
              icon: const Icon(Icons.settings_outlined, size: 20),
              style: IconButton.styleFrom(
                backgroundColor: context.colors.surfaceContainerHigh,
                visualDensity: VisualDensity.compact,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onSelected: (run) => run(),
              itemBuilder: (_) => [
                if (owner) ...[
                  PopupMenuItem(
                    value: () => _push(
                      context,
                      GroupFormScreen(backend: backend, group: group),
                    ),
                    child: const Text('Trip settings'),
                  ),
                  PopupMenuItem(
                    value: () => _transfer(context, group),
                    child: const Text('Transfer ownership'),
                  ),
                  PopupMenuItem(
                    value: () => _leave(
                      context,
                      'Delete group?',
                      'This permanently removes its swipes and matches.',
                      'Delete',
                      backend.deleteGroup,
                    ),
                    child: const Text('Delete group'),
                  ),
                ] else
                  PopupMenuItem(
                    value: () => _leave(
                      context,
                      'Exit group?',
                      'Your swipes will be removed.',
                      'Exit',
                      backend.exitGroup,
                    ),
                    child: const Text('Exit group'),
                  ),
              ],
            ),
            const SizedBox(width: 12),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            const Divider(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: _Members(
                          members: backend.members(groupId),
                          ownerId: group.ownerId,
                        ),
                      ),
                    ),
                  ),
                  GradientPill(
                    icon: Icons.auto_awesome,
                    label: 'Smart Plan',
                    onTap: () => _push(
                      context,
                      PlanScreen(backend: backend, groupId: groupId),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(),
            for (final category in ItemCategory.values)
              _CategoryCard(
                category: category,
                summary: backend.matchSummary(groupId, category),
                onTap: () => _push(
                  context,
                  MatchListScreen(
                    backend: backend,
                    groupId: groupId,
                    category: category,
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
}

/// Overlapping avatars that open the full member list.
class _Members extends StatelessWidget {
  const _Members({required this.members, required this.ownerId});

  final List<Member> members;
  final String ownerId;

  static const _shown = 4;
  static const _step = 22.0;

  void _showAll(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: context.colors.surfaceContainerLow,
    builder: (_) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final m in members)
              ListTile(
                leading: UserAvatar(m.name),
                title: Text(m.name),
                trailing: m.id == ownerId ? const Text('Owner') : null,
              ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final shown = members.take(_shown).toList();
    final more = members.length - shown.length;
    return Tooltip(
      message: 'Members',
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: () => _showAll(context),
        child: SizedBox(
          height: 48,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 4,
            children: [
              SizedBox(
                width: 30 + _step * (shown.length - 1),
                height: 30,
                child: Stack(
                  children: [
                    for (final (i, m) in shown.indexed)
                      Positioned(
                        left: i * _step,
                        child: CircleAvatar(
                          radius: 15,
                          backgroundColor: context.colors.surface,
                          child: UserAvatar(m.name, radius: 13),
                        ),
                      ),
                  ],
                ),
              ),
              if (more > 0)
                Text('+$more', style: const TextStyle(fontSize: 13)),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({
    required this.category,
    required this.summary,
    required this.onTap,
  });

  final ItemCategory category;

  /// Null until it has loaded.
  final ({int count, Item? top})? summary;
  final VoidCallback onTap;

  /// A sheet of the pile peeking out above the card.
  Widget _sheet(BuildContext context, double top, double inset, double angle) =>
      Positioned(
        top: top,
        left: inset,
        right: inset,
        height: 40,
        child: Transform.rotate(
          angle: angle,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: context.colors.surfaceContainerLow,
              border: Border.all(color: context.colors.outlineVariant),
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final top = summary?.top;
    final count = summary?.count ?? 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 12, 22, 6),
      child: Stack(
        children: [
          if (count > 2) _sheet(context, 2, 18, 0.012),
          if (count > 1) _sheet(context, 5, 10, -0.012),
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Card(
              child: InkWell(
                onTap: top == null ? null : onTap,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 9,
                    children: [_title(context), ..._topPick(context, top)],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _title(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          category.label,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      if (summary case (:final count, top: _))
        DecoratedBox(
          decoration: BoxDecoration(
            color: context.categoryColor(category),
            borderRadius: BorderRadius.circular(5),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            child: Text(
              count == 1 ? '1 Match' : '$count Matches',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
    ],
  );

  List<Widget> _topPick(BuildContext context, Item? top) => top == null
      ? [
          Text(
            summary == null ? 'Loading…' : 'Nothing matched yet',
            style: TextStyle(color: context.colors.onSurfaceVariant),
          ),
        ]
      : [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(height: 94, child: ItemImage(top)),
          ),
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    text: top.name,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                    children: [
                      TextSpan(
                        text:
                            ' • ${[top.priceLabel, ?top.source?.provider].join(' • ')}',
                        style: const TextStyle(fontWeight: FontWeight.w400),
                      ),
                    ],
                  ),
                  style: const TextStyle(fontSize: 13),
                ),
              ),
              Text(
                'View list ›',
                style: TextStyle(
                  fontSize: 13,
                  color: context.colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ];
}
