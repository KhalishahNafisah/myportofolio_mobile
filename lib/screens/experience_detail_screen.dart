import 'package:flutter/material.dart';
import 'package:myportofolio_mobile/models/experience.dart';

class ExperienceDetailScreen extends StatelessWidget {
  const ExperienceDetailScreen({super.key, required this.experience});

  final Experience experience;

  String _formatDateTime(BuildContext context, DateTime? value) {
    if (value == null) return 'Tidak tersedia';
    final local = value.toLocal();
    final localizations = MaterialLocalizations.of(context);
    final date = localizations.formatMediumDate(local);
    final time = localizations.formatTimeOfDay(
      TimeOfDay.fromDateTime(local),
      alwaysUse24HourFormat: true,
    );
    return '$date $time';
  }

  @override
  Widget build(BuildContext context) {
    final category = experience.categoryDisplay.isNotEmpty
        ? experience.categoryDisplay
        : Experience.categories[experience.category] ?? experience.category;
    return Scaffold(
      appBar: AppBar(title: Text(experience.title)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (experience.thumbnail.isNotEmpty) ...[
                Image.network(
                  experience.thumbnail,
                  width: double.infinity,
                  height: 200,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) =>
                      const Text('Gambar tidak dapat dimuat.'),
                ),
                const SizedBox(height: 16),
              ],
              Text(
                experience.title,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text('Kategori: $category'),
              const SizedBox(height: 8),
              Text(
                'Status: ${experience.isOngoing ? "Masih berlangsung" : "Selesai"}',
              ),
              const SizedBox(height: 16),
              Text('Deskripsi', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              Text(experience.description),
              const SizedBox(height: 16),
              Text(
                'Waktu mulai: ${_formatDateTime(context, experience.startedAt)}',
              ),
              const SizedBox(height: 8),
              Text(
                'Waktu selesai: ${experience.endedAt == null ? "Masih berlangsung" : _formatDateTime(context, experience.endedAt)}',
              ),
              Text(
                'Tanggal dan jam ditampilkan dalam waktu lokal.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              SelectableText(
                'URL gambar: ${experience.thumbnail.isEmpty ? "-" : experience.thumbnail}',
              ),
              const SizedBox(height: 16),
              Text('Jumlah star: ${experience.starCount}'),
              const SizedBox(height: 8),
              Text(
                'Status star: ${experience.isStarred ? "Ditandai" : "Belum ditandai"}',
              ),
              const SizedBox(height: 16),
              SelectableText('ID: ${experience.id ?? "-"}'),
            ],
          ),
        ),
      ),
    );
  }
}
