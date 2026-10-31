import 'package:flutter/material.dart';

import '../../controllers/confinement_controller.dart';
import '../../controllers/confinement_logger.dart';
import '../../models/confinement_models.dart';
import 'confinement_ui.dart';
import 'package_form_screen.dart';

class ConfinementPackagesScreen extends StatefulWidget {
  const ConfinementPackagesScreen({super.key});

  @override
  State<ConfinementPackagesScreen> createState() => _ConfinementPackagesState();
}

class _ConfinementPackagesState extends State<ConfinementPackagesScreen> {
  final ConfinementController ctrl = ConfinementController();
  late Future<List<ConfinementPackage>> future;

  @override
  void initState() {
    super.initState();
    ConfinementLogger.info('PACKAGE.SCREEN', 'Initializing package list');
    future = ctrl.packages();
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

  Future<void> archive(
    ConfinementPackage package, {
    bool permanent = false,
  }) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          permanent ? 'Delete package permanently?' : 'Archive package?',
        ),
        content: Text(
          permanent
              ? 'Only packages without booking history can be permanently removed.'
              : 'Archived packages are hidden from customers and kept for records.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(permanent ? 'Delete' : 'Archive'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (yes != true) {
      ConfinementLogger.info('PACKAGE.SCREEN', 'Removal cancelled');
      return;
    }

    try {
      await ctrl.removePackage(package.id, permanent: permanent);
      if (!mounted) return;
      ConfUI.success(
        context,
        permanent ? 'Package deleted' : 'Package archived',
      );
      refresh();
    } catch (error, stack) {
      ConfinementLogger.error('PACKAGE.SCREEN', error, stack);
      if (!mounted) return;
      ConfUI.error(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ConfUI.page(
      title: 'Manage Packages',
      actions: [
        IconButton(
          tooltip: 'Refresh',
          onPressed: refresh,
          icon: const Icon(Icons.refresh),
        ),
      ],
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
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
                          const Icon(
                            Icons.error_outline,
                            size: 40,
                            color: ConfUI.purple,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            '${snapshot.error}',
                            textAlign: TextAlign.center,
                          ),
                          TextButton(
                            onPressed: refresh,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final packages = snapshot.data ?? <ConfinementPackage>[];
                if (packages.isEmpty) {
                  return Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Image.asset(
                            'assets/images/bunny/bunny_hi.png',
                            height: 105,
                            errorBuilder: (context, error, stack) => const Icon(
                              Icons.inventory_2_outlined,
                              size: 65,
                              color: ConfUI.purple,
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'No packages yet',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: ConfUI.navy,
                            ),
                          ),
                          const SizedBox(height: 10),
                          ConfUI.button(
                            'Add your first package',
                            () => open(),
                            icon: Icons.add,
                          ),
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
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
                    itemCount: packages.length,
                    itemBuilder: (context, index) {
                      final package = packages[index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: ConfUI.card(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      package.name,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        color: ConfUI.navy,
                                      ),
                                    ),
                                  ),
                                  ConfUI.pill(
                                    package.status,
                                    color: package.status == 'active'
                                        ? Colors.green
                                        : ConfUI.purple,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 7),
                              Text(
                                package.description,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: ConfUI.muted,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 13),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  ConfUI.pill(
                                    'RM ${package.price.toStringAsFixed(2)}',
                                  ),
                                  ConfUI.pill(
                                    '${package.duration} days',
                                    color: ConfUI.purple,
                                  ),
                                  ConfUI.pill(
                                    '${package.capacity} capacity',
                                    color: ConfUI.purple,
                                  ),
                                  ConfUI.pill(
                                    package.availability,
                                    color: package.availability == 'available'
                                        ? Colors.green
                                        : Colors.orange,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Text(
                                '${ConfUI.date(package.from)} – ${ConfUI.date(package.until)}',
                                style: const TextStyle(
                                  color: ConfUI.muted,
                                  fontSize: 11,
                                ),
                              ),
                              const Divider(height: 25),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  OutlinedButton.icon(
                                    onPressed: () => open(package),
                                    icon: const Icon(
                                      Icons.edit_outlined,
                                      size: 17,
                                    ),
                                    label: const Text('Edit'),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: package.status == 'archived'
                                        ? null
                                        : () => archive(package),
                                    icon: const Icon(
                                      Icons.archive_outlined,
                                      size: 17,
                                    ),
                                    label: const Text('Archive'),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: () =>
                                        archive(package, permanent: true),
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      size: 17,
                                    ),
                                    label: const Text('Delete'),
                                  ),
                                ],
                              ),
                            ],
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
