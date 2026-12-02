import 'package:boundingbox/api/api_admin.dart';
import 'package:boundingbox/constants.dart';
import 'package:boundingbox/models/admin_data.dart';
import 'package:boundingbox/widgets/admin_controls.dart';
import 'package:boundingbox/widgets/drawer.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AdminStatsScreen extends StatefulWidget {
  const AdminStatsScreen({super.key});

  @override
  State<AdminStatsScreen> createState() => _AdminStatsScreenState();
}

class _AdminStatsScreenState extends State<AdminStatsScreen> {
  late Future<AdminStatsExport> _future;

  @override
  void initState() {
    super.initState();
    _future = ApiAdmin().getStats();
  }

  void _reload() => setState(() => _future = ApiAdmin().getStats());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(applicationName)),
      drawer: const AppDrawer(),
      body: FutureBuilder<AdminStatsExport>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return AdminLoadError(error: snapshot.error!, onRetry: _reload);
          }
          if (!snapshot.hasData) {
            return AdminLoadError(
              error: StateError('Brak danych statystyk.'),
              onRetry: _reload,
            );
          }

          return _buildStats(snapshot.data!);
        },
      ),
    );
  }

  Widget _buildStats(AdminStatsExport stats) {
    final theme = Theme.of(context);
    final generatedAt = DateTime.parse(stats.values['generatedAtUtc']!);
    return RefreshIndicator(
      onRefresh: () async {
        _reload();
        await _future;
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Kondycja systemu',
                  style: theme.textTheme.headlineSmall,
                ),
              ),
              IconButton(
                tooltip: 'Odśwież statystyki',
                onPressed: _reload,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          Text(
            'Dane z ${_formatDateTime(generatedAt)}',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          _StatsGroup(
            title: 'Użytkownicy',
            icon: Icons.people_outline,
            stats: stats,
            metrics: const [
              ('users.total', 'Łącznie'),
              ('users.active', 'Aktywni'),
              ('users.admin', 'Administratorzy'),
              ('users.blocked', 'Zablokowani'),
              ('users.deleted', 'Usunięci'),
            ],
          ),
          _StatsGroup(
            title: 'Media',
            icon: Icons.perm_media_outlined,
            stats: stats,
            metrics: const [
              ('media.total', 'Łącznie'),
              ('media.deleted', 'Usunięte'),
              ('media.notRequested', 'Bez analizy'),
              ('media.pending', 'Oczekujące'),
              ('media.processing', 'Przetwarzane'),
              ('media.completed', 'Przeanalizowane'),
              ('media.failed', 'Błąd analizy'),
            ],
          ),
          _StatsGroup(
            title: 'Dane rozpoznawania',
            icon: Icons.document_scanner_outlined,
            stats: stats,
            metrics: const [
              ('registrations.total', 'Rejestracje'),
              ('ratings.total', 'Oceny'),
            ],
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: stats.fileUrl));
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Skopiowano link do pliku CSV.')),
              );
            },
            icon: const Icon(Icons.content_copy),
            label: const Text('Kopiuj link do eksportu CSV'),
          ),
          const SizedBox(height: 8),
          Text(
            'Link do eksportu jest podpisany i wygasa po 24 godzinach.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  static String _formatDateTime(DateTime value) {
    final local = value.toLocal();
    String twoDigits(int number) => number.toString().padLeft(2, '0');
    return '${twoDigits(local.day)}.${twoDigits(local.month)}.${local.year} '
        '${twoDigits(local.hour)}:${twoDigits(local.minute)}';
  }
}

class _StatsGroup extends StatelessWidget {
  const _StatsGroup({
    required this.title,
    required this.icon,
    required this.stats,
    required this.metrics,
  });

  final String title;
  final IconData icon;
  final AdminStatsExport stats;
  final List<(String, String)> metrics;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(top: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text(title, style: theme.textTheme.titleLarge),
              ],
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth > 680 ? 3 : 2;
                final itemWidth =
                    (constraints.maxWidth - (columns - 1) * 12) / columns;
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final (key, label) in metrics)
                      SizedBox(
                        width: itemWidth,
                        child: _MetricTile(
                          label: label,
                          value: int.parse(stats.values[key]!),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.bodySmall),
          const SizedBox(height: 6),
          Text(
            value.toString(),
            style: theme.textTheme.headlineSmall?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
