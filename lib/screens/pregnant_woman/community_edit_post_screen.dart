import 'dart:developer' as developer;
import 'package:material_ui/material_ui.dart';
import '../../models/community_model.dart';
import '../../services/community_service.dart';
import '../../utils/app_styles.dart';
import '../../widgets/snackbar.dart';
import '../../widgets/success_dialog.dart';

class CommunityEditPostScreen extends StatefulWidget {
  const CommunityEditPostScreen({super.key, required this.post});
  final CommunityPost post;
  @override
  State<CommunityEditPostScreen> createState() => _CommunityEditPostScreenState();
}

class _CommunityEditPostScreenState extends State<CommunityEditPostScreen> {
  final CommunityService service = CommunityService();
  late final TextEditingController title;
  late final TextEditingController content;
  bool busy = false;
  @override
  void initState() {
    super.initState();
    title = TextEditingController(text: widget.post.title);
    content = TextEditingController(text: widget.post.content);
  }
  @override
  void dispose() { title.dispose(); content.dispose(); super.dispose(); }

  Future<void> save() async {
    if (busy) return;
    if (widget.post.authorId != service.uid) {
      MomEaseSnackBar.showError(context, message: 'You can only edit your own post.');
      return;
    }
    final t = title.text.trim(), c = content.text.trim();
    if (t.isEmpty || t.length > 120 || c.isEmpty || c.length > 500) {
      MomEaseSnackBar.showError(context, message: 'Title: 1–120 characters. Description: 1–500 characters.');
      return;
    }
    setState(() => busy = true);
    try {
      await service.updateOwnPost(widget.post.id, title: t, content: c);
      widget.post.updatedAt = DateTime.now().toUtc();
      if (!mounted) return;
      await MomEaseSuccessDialog.show(context, title: 'Post Updated!', message: 'Your changes have been saved.');
      if (mounted) Navigator.of(context).pop(true);
    } catch (e, st) {
      developer.log('Community edit failed', name: 'MomEase.Community', error: e, stackTrace: st);
      if (mounted) MomEaseSnackBar.showError(context, message: 'Unable to update your post.');
    } finally { if (mounted) setState(() => busy = false); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    appBar: AppBar(
      backgroundColor: Colors.white, elevation: 0, centerTitle: true,
      title: const Text('Edit Post', style: TextStyle(color: AppStyles.navy, fontWeight: FontWeight.w700)),
      leading: IconButton(icon: const Icon(Icons.chevron_left, color: AppStyles.navy, size: 30), onPressed: busy ? null : () => Navigator.pop(context)),
    ),
    body: SafeArea(child: ListView(padding: const EdgeInsets.all(20), children: [
      const Text('Post Title', style: TextStyle(fontWeight: FontWeight.w700, color: AppStyles.navy)),
      const SizedBox(height: 8),
      TextField(controller: title, maxLength: 120, textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(border: OutlineInputBorder(), hintText: 'Enter post title')),
      const SizedBox(height: 14),
      const Text('Description', style: TextStyle(fontWeight: FontWeight.w700, color: AppStyles.navy)),
      const SizedBox(height: 8),
      TextField(controller: content, maxLength: 500, minLines: 5, maxLines: 10,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(border: OutlineInputBorder(), hintText: 'Write your post...')),
      const SizedBox(height: 16),
      const Text('Existing photos or video will be kept.', style: TextStyle(color: Colors.grey)),
      const SizedBox(height: 24),
      SizedBox(height: 50, child: ElevatedButton(
        onPressed: busy ? null : save,
        style: ElevatedButton.styleFrom(backgroundColor: AppStyles.pink, foregroundColor: Colors.white),
        child: Text(busy ? 'Saving...' : 'Save Changes'),
      )),
    ])),
  );
}
