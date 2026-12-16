import 'package:material_ui/material_ui.dart';

import '../../models/confinement_models.dart';
import 'confinement_ui.dart';

class ProviderPackageDetailsScreen extends StatelessWidget {
  const ProviderPackageDetailsScreen({super.key, required this.package});

  final ConfinementPackage package;

  @override
  Widget build(BuildContext context) {
    final services = package.services
        .split(RegExp(r'[,\n]'))
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList();

    return ConfUI.page(
      title: 'Package Details',
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PackageCoverPhoto(url: package.coverUrl),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _cleanText(package.name),
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: ConfUI.navy,
                    ),
                  ),
                ),
                ConfUI.pill(
                  package.status,
                  color: package.status == 'active' ? Colors.green : ConfUI.purple,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              _cleanText(package.description),
              style: const TextStyle(fontSize: 14, color: ConfUI.muted, height: 1.5),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ConfUI.pill('RM ${package.price.toStringAsFixed(2)}'),
                ConfUI.pill('${package.duration} days', color: ConfUI.purple),
                ConfUI.pill('${package.capacity} capacity', color: ConfUI.purple),
                ConfUI.pill(
                  package.availability,
                  color: package.availability == 'available' ? Colors.green : Colors.orange,
                ),
              ],
            ),
            const SizedBox(height: 20),
            const Text(
              'Booking Window',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: ConfUI.navy,
              ),
            ),
            const SizedBox(height: 10),
            ConfUI.card(
              child: Row(
                children: [
                  const Icon(Icons.calendar_today_outlined, color: ConfUI.purple),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '${ConfUI.date(package.from)} – ${ConfUI.date(package.until)}',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Included Services',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: ConfUI.navy,
              ),
            ),
            const SizedBox(height: 10),
            if (services.isEmpty)
              const Text('No service list provided.', style: TextStyle(color: ConfUI.muted))
            else
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: services
                    .map(
                      (service) => Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8F2FA),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.check_circle_outline, size: 18, color: ConfUI.purple),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                _cleanText(service),
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              ),
          ],
        ),
      ),
    );
  }


}

String _cleanText(String value) {
  return value
      .replaceAll(RegExp(r'\s*\(demo\)\s*', caseSensitive: false), ' ')
      .replaceAll(RegExp(r'\bfyp demo\b', caseSensitive: false), '')
      .replaceAll(RegExp(r'\bdemo\b', caseSensitive: false), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

class PackageCoverPhoto extends StatelessWidget {
  const PackageCoverPhoto({super.key, required this.url});
  final String url;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(14),
    child: AspectRatio(aspectRatio: 16 / 9, child: url.trim().isEmpty
      ? _fallback('No package photo')
      : Image.network(url.trim(), fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _fallback('Photo unavailable'))),
  );
  Widget _fallback(String label) => Container(
    color: const Color(0xFFF1EAF7),
    child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Icon(Icons.bed_outlined, size: 38, color: ConfUI.purple),
      const SizedBox(height: 8), Text(label, style: const TextStyle(color: ConfUI.muted)),
    ])),
  );
}
