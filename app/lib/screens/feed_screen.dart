import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../saved.dart';
import '../settings.dart';
import '../widgets/recall_card.dart';
import 'detail_screen.dart';

class FeedScreen extends StatefulWidget {
  final Settings settings;
  final List<Category> categories;
  final VoidCallback onOpenSettings;
  final SavedRecalls saved;
  final DateTime? newSince;
  const FeedScreen({super.key, required this.settings, required this.categories, required this.onOpenSettings, required this.saved, this.newSince});

  @override
  State<FeedScreen> createState() => FeedScreenState();
}

class FeedScreenState extends State<FeedScreen> {
  final _scroll = ScrollController();
  final _search = TextEditingController();
  Timer? _debounce;
  final List<Recall> _items = [];
  String? _category; // null = all
  bool _loading = false;
  bool _done = false;
  String? _error;

  Api get _api => Api(widget.settings.serverUrl);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 600) _loadMore();
    });
    reload();
  }

  @override
  void dispose() {
    _scroll.dispose();
    _search.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> reload() async {
    setState(() {
      _items.clear();
      _done = false;
      _error = null;
    });
    await _loadMore();
  }

  Future<void> _loadMore() async {
    if (_loading || _done || !_api.configured) return;
    setState(() => _loading = true);
    try {
      final page = await _api.recalls(
        categories: _category == null ? const [] : [_category!],
        regions: widget.settings.feedRegions,
        offset: _items.length,
        query: _search.text,
      );
      if (!mounted) return;
      setState(() {
        final known = _items.map((e) => e.id).toSet();
        _items.addAll(page.where((r) => !known.contains(r.id)));
        _done = page.length < 30;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _onSearch(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), reload);
  }

  Future<void> _toggleRegion(String id) async {
    final set = widget.settings.feedRegions;
    if (set.contains(id)) {
      if (set.length == 1) return;
      set.remove(id);
    } else {
      set.add(id);
    }
    await widget.settings.setFeedRegions(set);
    reload();
  }

  void _open(Recall r) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => DetailScreen(recall: r, recallId: r.id, api: _api, saved: widget.saved)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (!_api.configured) {
      return Scaffold(
        appBar: AppBar(title: const Text('Tilbagekaldelser')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.dns_outlined, size: 56),
              const SizedBox(height: 16),
              const Text('Appen mangler adressen på din Recalls-server.', textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(onPressed: widget.onOpenSettings, child: const Text('Indtast server')),
            ]),
          ),
        ),
      );
    }

    final regionSet = widget.settings.feedRegions;
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: reload,
        child: CustomScrollView(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverAppBar.medium(title: const Text('Tilbagekaldelser'), floating: true),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: SearchBar(
                  controller: _search,
                  hintText: 'Søg efter produkt eller mærke',
                  leading: const Icon(Icons.search),
                  elevation: const WidgetStatePropertyAll(0.0),
                  onChanged: _onSearch,
                  trailing: [
                    if (_search.text.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _search.clear();
                          reload();
                        },
                      ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    for (final e in regions.entries)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: FilterChip(
                          label: Text(e.value),
                          selected: regionSet.contains(e.key),
                          onSelected: (_) => _toggleRegion(e.key),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: const Text('Alle'),
                        selected: _category == null,
                        onSelected: (_) {
                          setState(() => _category = null);
                          reload();
                        },
                      ),
                    ),
                    for (final c in widget.categories)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          avatar: Icon(c.iconData, size: 18),
                          label: Text(c.name),
                          selected: _category == c.id,
                          onSelected: (_) {
                            setState(() => _category = c.id);
                            reload();
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (_error != null && _items.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.cloud_off, size: 48),
                      const SizedBox(height: 12),
                      Text('Kunne ikke hente tilbagekaldelser\n$_error', textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      OutlinedButton(onPressed: reload, child: const Text('Prøv igen')),
                    ]),
                  ),
                ),
              )
            else if (_items.isEmpty && !_loading)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: Text('Ingen tilbagekaldelser fundet', style: theme.textTheme.bodyLarge)),
              )
            else
              SliverList.builder(
                itemCount: _items.length + 1,
                itemBuilder: (_, i) {
                  if (i == _items.length) {
                    return Padding(
                      padding: const EdgeInsets.all(24),
                      child: Center(child: _loading ? const CircularProgressIndicator() : const SizedBox.shrink()),
                    );
                  }
                  final r = _items[i];
                  final since = widget.newSince;
                  final isNew = since != null && r.firstSeenAt != null && r.firstSeenAt!.isAfter(since);
                  return RecallCard(recall: r, isNew: isNew, onTap: () => _open(r));
                },
              ),
          ],
        ),
      ),
    );
  }
}
