import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../models.dart';
import '../saved.dart';
import '../widgets/recall_image.dart';

class DetailScreen extends StatefulWidget {
  final Recall? recall;
  final String recallId;
  final Api api;
  final SavedRecalls? saved;

  const DetailScreen({super.key, this.recall, required this.recallId, required this.api, this.saved});

  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  Recall? _recall;
  String? _error;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _recall = widget.recall;
    if (_recall == null) _load();
  }

  Future<void> _load() async {
    try {
      final r = await widget.api.recall(widget.recallId);
      if (mounted) setState(() => _recall = r);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString() == '404' ? 'Tilbagekaldelsen findes ikke længere' : e.toString());
    }
  }

  Future<void> _open(String url) async {
    final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Kunne ikke åbne linket')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = _recall;
    if (r == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: _error != null ? Text(_error!) : const CircularProgressIndicator()),
      );
    }
    final theme = Theme.of(context);
    final cat = categoryById(r.category);
    final color = categoryColor(r.category);
    final images = r.images.isEmpty ? <String?>[null] : r.images.map<String?>((e) => e).toList();

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 300,
            pinned: true,
            actions: [
              if (widget.saved != null)
                ListenableBuilder(
                  listenable: widget.saved!,
                  builder: (_, __) {
                    final isSaved = widget.saved!.contains(r.id);
                    return IconButton.filledTonal(
                      tooltip: isSaved ? 'Fjern fra gemte' : 'Gem',
                      icon: Icon(isSaved ? Icons.bookmark : Icons.bookmark_border),
                      onPressed: () => widget.saved!.toggle(r),
                    );
                  },
                ),
              IconButton.filledTonal(
                tooltip: 'Del',
                icon: const Icon(Icons.share),
                onPressed: () => Share.share('⚠️ Tilbagekaldt: ${r.title}\n\n${r.description}\n\n${r.url}', subject: r.title),
              ),
              const SizedBox(width: 8),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  PageView.builder(
                    itemCount: images.length,
                    onPageChanged: (i) => setState(() => _page = i),
                    itemBuilder: (_, i) {
                      final img = RecallImage(url: images[i], category: r.category, fit: BoxFit.contain, iconSize: 80);
                      return Container(
                        color: theme.colorScheme.surfaceContainerHighest,
                        child: i == 0 ? Hero(tag: 'img-${r.id}', child: img) : img,
                      );
                    },
                  ),
                  if (images.length > 1)
                    Positioned(
                      bottom: 12,
                      left: 0,
                      right: 0,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(
                          images.length,
                          (i) => Container(
                            width: 8,
                            height: 8,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: i == _page ? theme.colorScheme.primary : Colors.white70,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    if (r.serious)
                      Chip(
                        avatar: Icon(Icons.warning_rounded, size: 18, color: theme.colorScheme.onError),
                        label: Text('Alvorlig risiko', style: TextStyle(color: theme.colorScheme.onError, fontWeight: FontWeight.w700)),
                        backgroundColor: theme.colorScheme.error,
                        side: BorderSide.none,
                      ),
                    Chip(
                      avatar: Icon(cat.iconData, size: 18, color: color),
                      label: Text(cat.name),
                      side: BorderSide(color: color.withValues(alpha: 0.4)),
                    ),
                    Chip(label: Text(regions[r.region] ?? r.region)),
                    Chip(label: Text(formatDate(r.publishedAt))),
                  ]),
                  const SizedBox(height: 12),
                  Text(r.title, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                  if (r.brand != null) ...[
                    const SizedBox(height: 4),
                    Text(r.brand!, style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                  ],
                  if (r.hazard != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.errorContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(children: [
                        Icon(Icons.warning_amber_rounded, color: theme.colorScheme.onErrorContainer),
                        const SizedBox(width: 10),
                        Expanded(child: Text(r.hazard!, style: TextStyle(color: theme.colorScheme.onErrorContainer, fontWeight: FontWeight.w600))),
                      ]),
                    ),
                  ],
                  if (r.facts.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Tjek dit produkt',
                            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800, color: theme.colorScheme.onPrimaryContainer)),
                        const SizedBox(height: 8),
                        for (final f in r.facts)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Icon(factIcon(f.label), size: 20, color: theme.colorScheme.onPrimaryContainer),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(f.label, style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onPrimaryContainer)),
                                  SelectableText(f.value,
                                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: theme.colorScheme.onPrimaryContainer)),
                                ]),
                              ),
                            ]),
                          ),
                      ]),
                    ),
                  ],
                  if (r.description.isNotEmpty && r.sections.isEmpty) ...[
                    const SizedBox(height: 16),
                    SelectableText(r.description, style: theme.textTheme.bodyLarge),
                  ],
                  for (final sec in r.sections) ...[
                    const SizedBox(height: 20),
                    Text(sec.title, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    SelectableText(sec.text, style: theme.textTheme.bodyLarge?.copyWith(height: 1.4)),
                  ],
                  if (r.sections.isEmpty && r.details != null && r.details != r.description) ...[
                    const SizedBox(height: 20),
                    Text('Detaljer', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    SelectableText(r.details!, style: theme.textTheme.bodyMedium),
                  ],
                  const SizedBox(height: 20),
                  Text('Kilde: ${r.sourceName}${r.country.isNotEmpty ? ' (${r.country})' : ''}',
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline)),
                  const SizedBox(height: 12),
                  if (r.url.isNotEmpty)
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () => _open(r.url),
                        icon: const Icon(Icons.open_in_new),
                        label: const Text('Se hele tilbagekaldelsen'),
                      ),
                    ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
