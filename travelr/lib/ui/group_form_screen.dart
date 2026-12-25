import 'package:material_ui/material_ui.dart';

import '../data/backend.dart';
import '../models.dart';
import 'common.dart';

/// Creates a group, or edits [group]. Pops with the group id.
class GroupFormScreen extends StatefulWidget {
  const GroupFormScreen({super.key, required this.backend, this.group});

  final Backend backend;
  final Group? group;

  @override
  State<GroupFormScreen> createState() => _GroupFormScreenState();
}

class _GroupFormScreenState extends State<GroupFormScreen> {
  final _form = GlobalKey<FormState>();
  late final TripSettings? _old = widget.group?.settings;
  late final _name = TextEditingController(text: _old?.name);
  late final _price = TextEditingController(
    text: _old?.priceLimit.round().toString(),
  );
  late Destination? _destination =
      _old?.destination ?? widget.backend.destinations.firstOrNull;
  late final _currency = _old?.currency ?? 'USD';
  var _saving = false;
  late var _dates = _old == null
      ? null
      : DateTimeRange(start: _old.start, end: _old.end);

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    super.dispose();
  }

  Future<void> _pickDates() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final start = _dates?.start;
    final picked = await showDateRangePicker(
      context: context,
      initialDateRange: _dates,
      // An existing trip may already have started.
      firstDate: start != null && start.isBefore(today) ? start : today,
      lastDate: DateTime(today.year + 3),
    );
    if (picked != null) setState(() => _dates = picked);
  }

  Future<void> _save() async {
    final dates = _dates;
    final destination = _destination;
    if (!_form.currentState!.validate()) return;
    if (dates == null || destination == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Pick the trip dates.')));
      return;
    }
    final settings = TripSettings(
      name: _name.text.trim(),
      destination: destination,
      start: dates.start,
      end: dates.end,
      priceLimit: double.parse(_price.text.trim()),
      currency: _currency,
    );
    var id = widget.group?.id;
    setState(() => _saving = true);
    final saved = await attempt(context, () async {
      if (id == null) {
        id = await widget.backend.createGroup(settings);
      } else {
        await widget.backend.updateGroup(id!, settings);
      }
    });
    if (!mounted) return;
    setState(() => _saving = false);
    if (saved) Navigator.pop(context, id);
  }

  @override
  Widget build(BuildContext context) {
    final dates = _dates;
    final format = MaterialLocalizations.of(context).formatMediumDate;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.group == null ? 'New group' : 'Trip settings'),
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              key: const ValueKey('Group name'),
              controller: _name,
              decoration: const InputDecoration(labelText: 'Group name'),
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Enter a name' : null,
            ),
            // Listens, since the list may arrive after the page has opened.
            ListenableBuilder(
              listenable: widget.backend,
              builder: (context, _) => DropdownButtonFormField<Destination>(
                initialValue: _destination,
                decoration: const InputDecoration(
                  labelText: 'Country and arrival airport',
                ),
                items: [
                  // The group's own may no longer be on offer.
                  for (final d in {
                    ?_old?.destination,
                    ...widget.backend.destinations,
                  })
                    DropdownMenuItem(
                      value: d,
                      child: Text('${d.country}, ${d.airport}'),
                    ),
                ],
                validator: (d) => d == null ? 'Choose a destination' : null,
                onChanged: (d) => _destination = d,
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.date_range),
              title: Text(
                dates == null
                    ? 'Trip dates'
                    : '${format(dates.start)} – ${format(dates.end)}',
              ),
              onTap: _pickDates,
            ),
            TextFormField(
              key: const ValueKey('Price limit'),
              controller: _price,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Price limit',
                prefixText: '${currencySymbol(_currency).trim()} ',
                helperText: 'Whole group, whole trip, without flights',
              ),
              validator: (v) {
                final n = double.tryParse(v?.trim() ?? '');
                return n != null && n > 0 && n.isFinite
                    ? null
                    : 'Enter an amount above zero';
              },
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
