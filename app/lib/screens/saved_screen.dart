import 'package:flutter/material.dart';

import '../api.dart';
import '../saved.dart';
import '../widgets/recall_card.dart';
import 'detail_screen.dart';

class SavedScreen extends StatelessWidget {
  final SavedRecalls saved;
  final Api Function() api;
  const SavedScreen({super.key, required this.saved, required this.api});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Gemte')),
      body: ListenableBuilder(
        listenable: saved,
        builder: (context, _) {
          final items = saved.items;
          if (items.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.bookmark_border, size: 56),
                  SizedBox(height: 12),
                  Text('Gem tilbagekaldelser for produkter, du har derhjemme, så du kan finde dem igen.',
                      textAlign: TextAlign.center),
                ]),
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.only(top: 6, bottom: 24),
            itemCount: items.length,
            itemBuilder: (_, i) {
              final r = items[i];
              return Dismissible(
                key: ValueKey(r.id),
                direction: DismissDirection.endToStart,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 24),
                  color: Theme.of(context).colorScheme.errorContainer,
                  child: const Icon(Icons.delete_outline),
                ),
                onDismissed: (_) => saved.toggle(r),
                child: RecallCard(
                  recall: r,
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => DetailScreen(recall: r, recallId: r.id, api: api(), saved: saved),
                  )),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
