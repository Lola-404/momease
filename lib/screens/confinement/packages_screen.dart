import 'package:material_ui/material_ui.dart';

import '../../controllers/confinement_controller.dart';
import '../../controllers/confinement_logger.dart';
import '../../models/confinement_models.dart';
import 'confinement_ui.dart';
import 'package_form_screen.dart';
import 'provider_package_details_screen.dart';

class ConfinementPackagesScreen extends StatefulWidget {
  const ConfinementPackagesScreen({super.key});

  @override
  State<ConfinementPackagesScreen> createState() => _ConfinementPackagesState();
}

class _ConfinementPackagesState extends State<ConfinementPackagesScreen> {
  final ConfinementController ctrl = ConfinementController();
  final TextEditingController searchController = TextEditingController();

  late Future<List<ConfinementPackage>> future;
  String query = '';

  @override
  void initState() {
    super.initState();
    ConfinementLogger.info('PACKAGE.SCREEN', 'Initializing package list');
    future = ctrl.packages();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  void refresh() {
    if (!mounted) return;
    ConfinementLogger.info('PACKAGE.SCREEN', 'Refreshing package list');
    setState(() {
      future = ctrl.packages();
    });
  }

  Future<void> open([ConfinementPackage? package]) async {
    ConfinementLogger.info(
      'PACKAGE.SCREEN',
      package == null ? 'Opening Add Package' : 'Opening Edit Package',
    );
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => PackageFormScreen(package: package)),
    );
    if (!mounted) return;
    if (changed == true) refresh();
  }

  Future<void> removePackage(ConfinementPackage package) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete package permanently?'),
        content: const Text('Only packages without booking history can be permanently removed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade600),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (!mounted || yes != true) return;

    try {
      await ctrl.removePackage(package.id, permanent: true);
      if (!mounted) return;
      ConfUI.success(context, 'Package deleted');
      refresh();
    } catch (error, stack) {
      ConfinementLogger.error('PACKAGE.SCREEN', error, stack);
      if (!mounted) return;
      ConfUI.error(context, error);
    }
  }

  void openDetails(ConfinementPackage package) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProviderPackageDetailsScreen(package: package),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ConfUI.page(
      title: 'Manage Packages',
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
            child: _SearchBar(
              controller: searchController,
              hintText: 'Search package',
              onChanged: (value) => setState(() => query = value.trim().toLowerCase()),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 8),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Your Packages',
                    style: TextStyle(
                      color: ConfUI.navy,
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton.filled(
                  tooltip: 'Add package',
                  style: IconButton.styleFrom(backgroundColor: ConfUI.pink),
                  onPressed: () => open(),
                  icon: const Icon(Icons.add, color: Colors.white),
                ),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<List<ConfinementPackage>>(
              future: future,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.error_outline, size: 40, color: ConfUI.purple),
                          const SizedBox(height: 12),
                          Text('${snapshot.error}', textAlign: TextAlign.center),
                          TextButton(onPressed: refresh, child: const Text('Retry')),
                        ],
                      ),
                    ),
                  );
                }

                final packages = (snapshot.data ?? <ConfinementPackage>[]).where((package) {
                  final searchSource = '${package.name} ${package.description} ${package.services}'.toLowerCase();
                  return query.isEmpty || searchSource.contains(query);
                }).toList();

                if (packages.isEmpty) {
                  return Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.inventory_2_outlined, size: 65, color: ConfUI.purple),
                          const SizedBox(height: 16),
                          const Text(
                            'No packages yet',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: ConfUI.navy),
                          ),
                          const SizedBox(height: 10),
                          ConfUI.button('Add your first package', () => open(), icon: Icons.add),
                        ],
                      ),
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async {
                    refresh();
                    await future;
                  },
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 30),
                    itemCount: packages.length,
                    itemBuilder: (context, index) {
                      final package = packages[index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () => openDetails(package),
                          child: ConfUI.card(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                PackageCoverPhoto(url: package.coverUrl),
                                const SizedBox(height: 14),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        _cleanText(package.name),
                                        style: const TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w800,
                                          color: ConfUI.navy,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        ConfUI.pill(
                                          package.status,
                                          color: package.status == 'active' ? Colors.green : ConfUI.purple,
                                        ),
                                        const SizedBox(height: 8),
                                        const Icon(Icons.chevron_right, color: ConfUI.muted),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  _cleanText(package.description),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: ConfUI.muted, fontSize: 12.5),
                                ),
                                const SizedBox(height: 14),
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
                                const SizedBox(height: 13),
                                Text(
                                  'Booking window: ${ConfUI.date(package.from)} – ${ConfUI.date(package.until)}',
                                  style: const TextStyle(
                                    color: ConfUI.muted,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const Divider(height: 25),
                                Row(
                                  children: [
                                    IconButton(
                                      tooltip: 'Edit package',
                                      onPressed: () => open(package),
                                      icon: const Icon(Icons.edit_outlined, color: ConfUI.purple),
                                    ),
                                    IconButton(
                                      tooltip: 'Delete package',
                                      onPressed: () => removePackage(package),
                                      icon: Icon(Icons.delete_outline, color: Colors.red.shade700),
                                    ),
                                    const Spacer(),
                                    Text(
                                      'Tap card to view details',
                                      style: TextStyle(
                                        color: Colors.grey.shade500,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchBar extends StatelessWidget {
  const _SearchBar({
    required this.controller,
    required this.hintText,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: const Color(0xFFEAE4EB)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        decoration: InputDecoration(
          hintText: hintText,
          prefixIcon: const Icon(Icons.search, color: ConfUI.muted),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                  },
                  icon: const Icon(Icons.close, color: ConfUI.muted),
                ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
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
