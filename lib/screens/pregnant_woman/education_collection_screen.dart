import 'package:material_ui/material_ui.dart';
import '../../models/education_model.dart';
import '../../services/education_interaction_service.dart';
import '../../utils/app_styles.dart';
import 'education_detail_screen.dart';

class EducationCollectionScreen extends StatefulWidget {
  final List<EducationResource> resources;
  const EducationCollectionScreen({super.key, required this.resources});
  @override
  State<EducationCollectionScreen> createState() => _EducationCollectionScreenState();
}

class _EducationCollectionScreenState extends State<EducationCollectionScreen> {
  final EducationInteractionService service = EducationInteractionService();
  Set<String> saved = <String>{};
  Set<String> liked = <String>{};
  bool loading = true;
  int selected = 0;
  String error = '';

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    if (mounted) setState(() { loading = true; error = ''; });
    try {
      final s = await service.savedIds();
      final l = await service.likedIds();
      if (mounted) setState(() { saved = s; liked = l; });
    } catch (_) {
      if (mounted) setState(() => error = 'Sign in to view your collection, or try again.');
    } finally { if (mounted) setState(() => loading = false); }
  }

  @override
  Widget build(BuildContext context) {
    final ids = selected == 0 ? saved : liked;
    final items = widget.resources.where((r) => ids.contains(r.id)).toList();
    return Scaffold(backgroundColor: const Color(0xFFFFFAFD),
      appBar: AppBar(backgroundColor: Colors.white,
        title: const Text('My Collection', style: TextStyle(
          color: AppStyles.navy, fontWeight: FontWeight.w800))),
      body: Column(children: [
        Container(color: Colors.white, padding: const EdgeInsets.all(12),
          child: Row(children: [
            for (var i = 0; i < 2; i++) Expanded(child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: InkWell(onTap: () => setState(() => selected = i),
                borderRadius: BorderRadius.circular(12),
                child: Container(padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(color: selected == i
                    ? const Color(0xFFFFE7F0) : const Color(0xFFF7F5F7),
                    borderRadius: BorderRadius.circular(12)),
                  child: Text(i == 0 ? 'Saved (${saved.length})' : 'Liked (${liked.length})',
                    textAlign: TextAlign.center, style: TextStyle(
                      color: selected == i ? AppStyles.pink : AppStyles.navy,
                      fontWeight: FontWeight.w700))),
              ))),
          ])),
        Expanded(child: loading
          ? const Center(child: CircularProgressIndicator(color: AppStyles.pink))
          : error.isNotEmpty ? Center(child: TextButton(onPressed: _load, child: Text(error)))
          : RefreshIndicator(onRefresh: _load,
            child: ListView.builder(padding: const EdgeInsets.all(16),
              itemCount: items.isEmpty ? 1 : items.length,
              itemBuilder: (context, index) {
                if (items.isEmpty) {
                  return const Padding(
                  padding: EdgeInsets.only(top: 110),
                  child: Center(child: Text('Nothing here yet. Explore articles to build your collection.')));
                }
                final r = items[index];
                return Card(color: Colors.white, elevation: 0,
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: ListTile(contentPadding: const EdgeInsets.all(10),
                    leading: ClipRRect(borderRadius: BorderRadius.circular(10),
                      child: SizedBox(width: 72, height: 76,
                        child: r.coverUrl.isEmpty
                          ? const ColoredBox(color: Color(0xFFFFE7F0),
                              child: Icon(Icons.auto_stories_rounded, color: AppStyles.pink))
                          : Image.network(r.coverUrl, fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => const Icon(Icons.auto_stories_rounded)))),
                    title: Text(r.title, maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: AppStyles.navy, fontWeight: FontWeight.w800)),
                    subtitle: Padding(padding: const EdgeInsets.only(top: 6),
                      child: Text(r.category, style: const TextStyle(color: AppStyles.pink))),
                    trailing: const Icon(Icons.chevron_right_rounded, color: AppStyles.navy),
                    onTap: () async {
                      await Navigator.push<void>(context, MaterialPageRoute(
                        builder: (_) => EducationDetailScreen(resource: r)));
                      if (mounted) await _load();
                    },
                  ),
                );
              })),
        ),
      ]),
    );
  }
}
