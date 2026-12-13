import 'package:flutter/material.dart';

import '../models.dart';
import '../notifications.dart';
import '../settings.dart';

/// Pick which categories and regions you get notifications for, plus the server address.
class AlertsScreen extends StatefulWidget {
  final Settings settings;
  final List<Category> categories;
  final VoidCallback onServerChanged;
  const AlertsScreen({super.key, required this.settings, required this.categories, required this.onServerChanged});

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  Settings get s => widget.settings;
  late Set<String> _cats = s.notifyCategories;
  late Set<String> _regions = s.notifyRegions;
  late bool _on = s.notificationsOn;
  late List<String> _words = List.of(s.watchWords);
  final _wordCtrl = TextEditingController();

  @override
  void dispose() {
    _wordCtrl.dispose();
    super.dispose();
  }

  Future<void> _addWord() async {
    final w = _wordCtrl.text.trim();
    if (w.length < 2 || _words.any((e) => e.toLowerCase() == w.toLowerCase())) return;
    setState(() => _words = [..._words, w]);
    _wordCtrl.clear();
    await s.setWatchWords(_words);
  }

  Future<void> _removeWord(String w) async {
    setState(() => _words = _words.where((e) => e != w).toList());
    await s.setWatchWords(_words);
  }

  Future<void> _setOn(bool v) async {
    if (v) {
      final granted = await requestPermission();
      if (!granted) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Notifikationer er slået fra for appen i telefonens indstillinger')),
          );
        }
        return;
      }
      if (_cats.isEmpty) {
        _cats = {'food', 'children'};
        await s.setNotifyCategories(_cats);
      }
      await s.setLastCheck(DateTime.now().toUtc().toIso8601String());
      await s.setNotificationsOn(true);
      await scheduleBackgroundCheck();
    } else {
      await s.setNotificationsOn(false);
      await cancelBackgroundCheck();
    }
    setState(() => _on = v);
  }

  Future<void> _toggleCat(String id, bool v) async {
    setState(() => v ? _cats.add(id) : _cats.remove(id));
    await s.setNotifyCategories(_cats);
  }

  Future<void> _toggleRegion(String id, bool v) async {
    if (!v && _regions.length == 1) return;
    setState(() => v ? _regions.add(id) : _regions.remove(id));
    await s.setNotifyRegions(_regions);
  }

  Future<void> _editServer() async {
    final ctrl = TextEditingController(text: s.serverUrl);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Server-adresse'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.url,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'https://recalls.eksempel.dk'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuller')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: const Text('Gem')),
        ],
      ),
    );
    if (result == null) return;
    var url = result.trim();
    if (url.isNotEmpty && !url.startsWith('http')) url = 'https://$url';
    await s.setServerUrl(url);
    setState(() {});
    widget.onServerChanged();
  }

  Future<void> _test() async {
    if (!await requestPermission()) return;
    await initNotifications();
    await showRecallNotification(2, '⚠️ Test: Tilbagekaldelse', 'Sådan ser en notifikation ud, når et produkt kaldes tilbage.', '');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Notifikationer')),
      body: ListView(
        children: [
          SwitchListTile(
            title: const Text('Få besked om nye tilbagekaldelser', style: TextStyle(fontWeight: FontWeight.w600)),
            subtitle: const Text('Appen tjekker cirka hver halve time'),
            value: _on,
            onChanged: _setOn,
          ),
          const Divider(),
          _header(theme, 'Kategorier', 'Vælg hvilke slags produkter du vil have besked om'),
          for (final c in widget.categories)
            CheckboxListTile(
              enabled: _on,
              secondary: Icon(c.iconData, color: categoryColor(c.id)),
              title: Text(c.name),
              subtitle: c.count > 0 ? Text('${c.count} tilbagekaldelser') : null,
              value: _cats.contains(c.id),
              onChanged: (v) => _toggleCat(c.id, v ?? false),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: [
              TextButton(
                onPressed: _on
                    ? () async {
                        setState(() => _cats = widget.categories.map((c) => c.id).toSet());
                        await s.setNotifyCategories(_cats);
                      }
                    : null,
                child: const Text('Vælg alle'),
              ),
              TextButton(
                onPressed: _on
                    ? () async {
                        setState(() => _cats = {});
                        await s.setNotifyCategories(_cats);
                      }
                    : null,
                child: const Text('Fravælg alle'),
              ),
            ]),
          ),
          const Divider(),
          _header(theme, 'Overvågede ord', 'Få altid besked, når et mærke, en butik eller et produkt nævnes, uanset kategori'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: TextField(
              controller: _wordCtrl,
              enabled: _on,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: 'Fx Lidl, IKEA, Arla, babymos',
                border: const OutlineInputBorder(),
                isDense: true,
                suffixIcon: IconButton(icon: const Icon(Icons.add), onPressed: _on ? _addWord : null),
              ),
              onSubmitted: (_) => _addWord(),
            ),
          ),
          if (_words.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(spacing: 8, runSpacing: 4, children: [
                for (final w in _words) InputChip(label: Text(w), onDeleted: () => _removeWord(w)),
              ]),
            ),
          const SizedBox(height: 8),
          const Divider(),
          _header(theme, 'Områder', 'Tilbagekaldelser fra disse myndigheder'),
          for (final e in regions.entries)
            CheckboxListTile(
              enabled: _on,
              title: Text(e.value),
              subtitle: Text(switch (e.key) {
                'DK' => 'Fødevarestyrelsen + danske anmeldelser i EU Safety Gate',
                'EU' => 'EU Safety Gate, øvrige EU-lande',
                _ => 'CPSC og FDA',
              }),
              value: _regions.contains(e.key),
              onChanged: (v) => _toggleRegion(e.key, v ?? false),
            ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.notifications_active_outlined),
            title: const Text('Send en test-notifikation'),
            onTap: _test,
          ),
          ListTile(
            leading: const Icon(Icons.dns_outlined),
            title: const Text('Server'),
            subtitle: Text(s.serverUrl.isEmpty ? 'Ikke sat op' : s.serverUrl),
            trailing: const Icon(Icons.edit_outlined),
            onTap: _editServer,
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _header(ThemeData theme, String title, String sub) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          Text(sub, style: theme.textTheme.bodySmall),
        ]),
      );
}
