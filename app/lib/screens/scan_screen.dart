import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../api.dart';
import '../models.dart';
import '../saved.dart';
import '../widgets/recall_card.dart';
import 'detail_screen.dart';

/// Scan a product's barcode (or type it) to see if it has been recalled.
class ScanScreen extends StatefulWidget {
  final Api Function() api;
  final SavedRecalls saved;
  final bool active;
  const ScanScreen({super.key, required this.api, required this.saved, required this.active});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final _manual = TextEditingController();
  bool _scanning = false;
  bool _busy = false;
  String? _code;
  List<Recall>? _results;
  String? _error;

  @override
  void didUpdateWidget(covariant ScanScreen old) {
    super.didUpdateWidget(old);
    if (!widget.active && _scanning) setState(() => _scanning = false);
  }

  @override
  void dispose() {
    _manual.dispose();
    super.dispose();
  }

  Future<void> _lookup(String raw) async {
    if (_busy) return;
    final code = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (code.length < 8) {
      setState(() => _error = 'Stregkoden skal være 8-14 cifre');
      return;
    }
    setState(() {
      _scanning = false;
      _busy = true;
      _code = code;
      _error = null;
      _results = null;
    });
    HapticFeedback.mediumImpact();
    try {
      final r = await widget.api().barcode(code);
      if (mounted) setState(() => _results = r);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Tjek et produkt')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: AspectRatio(
                aspectRatio: 4 / 3,
                child: _scanning && widget.active
                    ? Stack(fit: StackFit.expand, children: [
                        MobileScanner(
                          onDetect: (capture) {
                            for (final b in capture.barcodes) {
                              final v = b.rawValue;
                              if (v != null && RegExp(r'^\d{8,14}$').hasMatch(v)) {
                                _lookup(v);
                                return;
                              }
                            }
                          },
                        ),
                        Center(
                          child: Container(
                            width: 240,
                            height: 120,
                            decoration: BoxDecoration(
                              border: Border.all(color: Colors.white, width: 3),
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                        Positioned(
                          top: 8,
                          right: 8,
                          child: IconButton.filledTonal(
                            icon: const Icon(Icons.close),
                            onPressed: () => setState(() => _scanning = false),
                          ),
                        ),
                      ])
                    : Material(
                        color: theme.colorScheme.primaryContainer,
                        child: InkWell(
                          onTap: () => setState(() => _scanning = true),
                          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Icon(Icons.qr_code_scanner, size: 72, color: theme.colorScheme.onPrimaryContainer),
                            const SizedBox(height: 12),
                            Text('Tryk for at scanne stregkoden',
                                style: theme.textTheme.titleMedium?.copyWith(color: theme.colorScheme.onPrimaryContainer)),
                          ]),
                        ),
                      ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _manual,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Eller skriv stregkoden',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(icon: const Icon(Icons.search), onPressed: () => _lookup(_manual.text)),
              ),
              onSubmitted: _lookup,
            ),
          ),
          const SizedBox(height: 16),
          if (_busy) const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator())),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            ),
          if (_results != null && _results!.isEmpty)
            Card(
              margin: const EdgeInsets.all(16),
              color: Colors.green.withValues(alpha: 0.15),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(children: [
                  const Icon(Icons.verified, color: Colors.green, size: 36),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Ingen tilbagekaldelser fundet for $_code.\n'
                      'Bemærk: ikke alle tilbagekaldelser oplyser stregkoden, så tjek også navnet i søgningen.',
                    ),
                  ),
                ]),
              ),
            ),
          if (_results != null && _results!.isNotEmpty) ...[
            Card(
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              color: theme.colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(children: [
                  Icon(Icons.dangerous, color: theme.colorScheme.onErrorContainer, size: 36),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text('Produktet $_code er kaldt tilbage!',
                        style: TextStyle(color: theme.colorScheme.onErrorContainer, fontWeight: FontWeight.w700)),
                  ),
                ]),
              ),
            ),
            for (final r in _results!)
              RecallCard(
                recall: r,
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => DetailScreen(recall: r, recallId: r.id, api: widget.api(), saved: widget.saved),
                )),
              ),
          ],
        ],
      ),
    );
  }
}
