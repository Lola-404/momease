import 'dart:developer' as developer;
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../../models/education_model.dart';
import '../../services/education_interaction_service.dart';
import '../../services/education_comment_service.dart';
import '../../utils/app_styles.dart';
import 'education_share_sheet.dart';
import '../../widgets/snackbar.dart';

class EducationDetailScreen extends StatefulWidget {
  final EducationResource resource;
  const EducationDetailScreen({super.key, required this.resource});
  @override
  State<EducationDetailScreen> createState() => _EducationDetailScreenState();
}

class _EducationDetailScreenState extends State<EducationDetailScreen> {
  final EducationInteractionService interactions = EducationInteractionService();
  final EducationCommentService commentService = EducationCommentService();
  final TextEditingController commentInput = TextEditingController();
  bool liked = false, saved = false, busy = false, sending = false;
  bool loadingComments = false, commentsFailed = false;
  int likes = 0;
  List<EducationComment> comments = [];
  final ValueNotifier<int> _commentRevision = ValueNotifier<int>(0);

  void _refreshCommentSheet() => _commentRevision.value++;
  String? panel; // 'details' or 'comments'
  WebViewController? player;
  bool videoError = false;
  EducationResource get r => widget.resource;
  bool get isVideo => r.type == 'video';
  static const background = Color(0xFFFFFAFD);
  static const pink = AppStyles.pink;

  @override
  void initState() {
    super.initState();
    _loadInteractions();
    if (isVideo) _initializeVideo();
  }

  @override
  void dispose() {
    commentInput.dispose();
    _commentRevision.dispose();
    super.dispose();
  }

  void _log(String event, [Object? error]) {
    developer.log(event, name: 'MomEase.Learn.Detail', error: error?.runtimeType);
  }

  void _notify(String message, {bool error = false}) {
    if (!mounted) return;
    if (error) {
      MomEaseSnackBar.showError(context, message: message);
    } else {
      MomEaseSnackBar.showSuccess(context, message: message);
    }
  }

  Future<void> _loadInteractions() async {
    try {
      final data = await Future.wait<dynamic>([
        interactions.isLiked(r.id), interactions.isSaved(r.id), interactions.likeCount(r.id),
      ]);
      if (mounted) setState(() { liked = data[0] as bool; saved = data[1] as bool; likes = data[2] as int; });
    } catch (e) { _log('Interaction read failed', e); }
  }

  Future<void> _toggleLike() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final next = !liked;
      await interactions.setLiked(r.id, next);
      if (mounted) setState(() { liked = next; likes = (likes + (next ? 1 : -1)).clamp(0, 999999999); });
      _log('Like updated');
    } catch (e) { _log('Like update failed', e); _notify('Could not update like. Please sign in and retry.', error: true); }
    finally { if (mounted) setState(() => busy = false); }
  }

  Future<void> _toggleSave() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final next = !saved;
      await interactions.setSaved(r.id, next);
      if (mounted) setState(() => saved = next);
      _log('Bookmark updated');
      _notify(next ? 'Saved to My Collection' : 'Removed from My Collection');
    } catch (e) { _log('Bookmark update failed', e); _notify('Could not update collection.', error: true); }
    finally { if (mounted) setState(() => busy = false); }
  }

  Future<void> _share() async {
    final didSend = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFFFFBFD),
      showDragHandle: false,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (_) => EducationShareSheet(resource: r),
    );
    if (didSend == true) _notify('Successfully sent');
  }

  void _initializeVideo() {
    final uri = Uri.tryParse(r.videoUrl.trim());
    if (uri == null || uri.scheme != 'https' || uri.host != 'player.vimeo.com' ||
        !RegExp(r'^/video/[0-9]+/?$').hasMatch(uri.path)) {
      videoError = true;
      _log('Invalid Vimeo URL');
      return;
    }
    final embed = uri.replace(queryParameters: {...uri.queryParameters, 'autoplay': '1', 'playsinline': '1'});
    player = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (request) {
          final target = Uri.tryParse(request.url);
          if (target == null || target.scheme != 'https') return NavigationDecision.prevent;
          final host = target.host.toLowerCase();
          if (host == 'player.vimeo.com' || host == 'vimeo.com' || host.endsWith('.vimeo.com')) {
            return NavigationDecision.navigate;
          }
          return NavigationDecision.prevent;
        },
        onWebResourceError: (error) {
          if (error.isForMainFrame == true) {
            _log('Vimeo main frame failed');
            if (mounted) setState(() => videoError = true);
          }
        },
      ))
      ..loadRequest(embed);
    _log('Vimeo player initialized');
  }

   String get _publishedLabel {
     final dt = r.createdAt.toLocal();
     const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
       'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
     final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
     final minute = dt.minute.toString().padLeft(2, '0');
     final period = dt.hour >= 12 ? 'PM' : 'AM';
     return 'Published · ${dt.day} ${months[dt.month - 1]} ${dt.year}, $hour:$minute $period';
   }

  String get description {
    final lines = r.content.split('\n').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    for (final line in lines) {
      if (line.toUpperCase().startsWith('SOURCE:')) continue;
      final clean = line.replaceAll(RegExp(r'\s*Source:\s*https?://\S+', caseSensitive: false), '').trim();
      if (clean.length >= 30) return clean;
    }
    return 'Pregnancy knowledge and practical guidance.';
  }

  void _openPanel(String next) {
    if (!isVideo) return;
    setState(() => panel = next);
    if (next == 'comments') _loadComments();
  }

  void _closePanel() {
    FocusScope.of(context).unfocus();
    setState(() => panel = null);
  }

  Future<void> _loadComments() async {
    if (loadingComments) return;
    setState(() { loadingComments = true; commentsFailed = false; });
    _refreshCommentSheet();
    try {
      final result = await commentService.load(r.id);
      if (mounted) { setState(() => comments = result); _refreshCommentSheet(); }
    } catch (e) {
      developer.log('Comments unavailable', name: 'MomEase.Learn.Detail', error: e);
      if (mounted) { setState(() => commentsFailed = comments.isEmpty); _refreshCommentSheet(); }
    } finally { if (mounted) { setState(() => loadingComments = false); _refreshCommentSheet(); } }
  }

  Future<void> _sendComment() async {
    if (sending) return;
    final body = commentInput.text.trim();
    if (body.isEmpty) {
      MomEaseSnackBar.showInfo(context, message: 'Please write a comment.');
      return;
    }
    if (body.length > 1000) {
      MomEaseSnackBar.showError(context, message: 'Maximum 1000 characters.');
      return;
    }
    setState(() => sending = true);
    try {
      // Returning the inserted row ensures that the database accepted the post.
      final posted = await commentService.add(r.id, body);
      if (!mounted) return;
      commentInput.clear();
      FocusScope.of(context).unfocus();
      setState(() {
        commentsFailed = false;
        comments = [posted, ...comments.where((c) => c.id != posted.id)];
      });
      _refreshCommentSheet();
      MomEaseSnackBar.showSuccess(context, message: 'Comment posted successfully.');
      // Refresh separately: a read failure must not be reported as a send failure.
      await _loadComments();
    } catch (e, st) {
      developer.log('Comment submission failed', name: 'MomEase.Learn.Detail',
        error: e, stackTrace: st);
      if (mounted) {
        MomEaseSnackBar.showError(context,
          message: 'Unable to post comment. Please try again.');
      }
    } finally {
      if (mounted) { setState(() => sending = false); _refreshCommentSheet(); }
    }
  }

  Future<void> _openArticleComments() async {
    if (isVideo) return;
    // A separate modal shares the same comment state and services as Video.
    // ValueListenableBuilder refreshes the modal when an asynchronous request ends.
    _loadComments();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFFFFAFD),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheetContext) => FractionallySizedBox(
        heightFactor: 0.78,
        child: Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheetContext).bottom),
          child: ValueListenableBuilder<int>(
            valueListenable: _commentRevision,
            builder: (context, _, _) => Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 15, 12, 12),
                child: Row(children: [
                  const Expanded(child: Text('Comments', style: TextStyle(
                    fontSize: 19, fontWeight: FontWeight.w800, color: AppStyles.navy))),
                  IconButton(icon: const Icon(Icons.close_rounded, color: AppStyles.navy),
                    onPressed: () => Navigator.pop(sheetContext)),
                ]),
              ),
              const Divider(height: 1, color: Color(0xFFF0E4EA)),
              Expanded(child: _commentsBody()),
              _commentComposer(),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _videoPlayer() {
    return ColoredBox(
      color: Colors.black,
      child: Center(child: videoError || player == null
          ? const Text('Video unavailable', style: TextStyle(color: Colors.white70))
          : WebViewWidget(key: const ValueKey('persistent-vimeo-player'), controller: player!)),
    );
  }

  Widget _videoPage() {
    final size = MediaQuery.sizeOf(context);
    final expanded = panel != null;
    // The player stays in the same widget-tree position while panels open.
    // In immersive mode, the video takes the full viewport, not a short card.
    final available = size.height - MediaQuery.paddingOf(context).top -
        MediaQuery.paddingOf(context).bottom;
    final playerHeight = expanded ? (available * .36).clamp(210.0, 350.0) : available;
    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: Stack(children: [
          Column(children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeInOut,
              height: playerHeight,
              width: double.infinity,
              child: _videoPlayer(),
            ),
            if (expanded) Expanded(child: _panelBody()),
          ]),
          if (!expanded) ...[
            // Overlaid UI like a social-video post, rather than a separate bar.
            Positioned(left: 0, right: 0, bottom: 0,
              child: IgnorePointer(child: Container(
                height: 240,
                decoration: const BoxDecoration(gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0xBB192039), Color(0xE6192039)],
                )),
              )),
            ),
            Positioned(left: 18, right: 18, bottom: 25,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(r.title, maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 19,
                    fontWeight: FontWeight.w800, height: 1.3)),
                const SizedBox(height: 5),
                Text(_publishedLabel, style: const TextStyle(color: Color(0xFFE5DCE6), fontSize: 11)),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: Text(description, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Color(0xFFF4EAF0), fontSize: 13))),
                  const SizedBox(width: 8),
                  GestureDetector(onTap: () => _openPanel('details'),
                    child: const Text('More', style: TextStyle(color: Color(0xFFFFB7DA),
                      fontWeight: FontWeight.w800, fontSize: 13))),
                ]),
                const SizedBox(height: 22),
                _actionBar(),
              ]),
            ),
          ],
          Positioned(left: 8, right: 8, top: 6,
            child: Row(children: [
              _topAction(Icons.chevron_left_rounded, () => Navigator.maybePop(context)),
              const Spacer(),
              if (expanded) const Text('Video', style: TextStyle(color: AppStyles.navy,
                fontWeight: FontWeight.w800, fontSize: 17)),
              const Spacer(),
              const SizedBox(width: 40),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _topAction(IconData icon, VoidCallback action) => Material(
    color: const Color(0xEFFFFAFD),
    borderRadius: BorderRadius.circular(24),
    child: InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: action,
      child: SizedBox(width: 40, height: 40,
        child: Icon(icon, size: 27, color: AppStyles.navy)),
    ),
  );

  Widget _actionBar() => Row(children: [
    InkWell(onTap: busy ? null : _toggleLike, child: Row(children: [
      Icon(liked ? Icons.favorite_rounded : Icons.favorite_border_rounded, size: 26,
        color: liked ? const Color(0xFFFFA5CC) : Colors.white),
      const SizedBox(width: 5),
      Text(likes > 0 ? '$likes' : 'Like', style: const TextStyle(color: Colors.white, fontSize: 13)),
    ])),
    const SizedBox(width: 22),
    InkWell(onTap: () => _openPanel('comments'), child: const Row(children: [
      Icon(Icons.mode_comment_outlined, color: Colors.white, size: 25),
      SizedBox(width: 6),
      Text('Comments', style: TextStyle(color: Colors.white, fontSize: 13)),
    ])),
    const SizedBox(width: 22),
    InkWell(onTap: busy ? null : _toggleSave, child: Icon(
      saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
      color: saved ? const Color(0xFFFFA5CC) : Colors.white, size: 26)),
    const Spacer(),
    InkWell(onTap: _share, child: const Icon(Icons.share_outlined, color: Colors.white, size: 26)),
  ]);

  Widget _panelBody() => GestureDetector(
    onVerticalDragEnd: (details) {
      if ((details.primaryVelocity ?? 0) > 450) _closePanel();
    },
    child: Container(
      decoration: const BoxDecoration(color: Color(0xFFFFFAFD),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      child: Column(children: [
        InkWell(onTap: _closePanel, child: Padding(padding: const EdgeInsets.fromLTRB(16, 10, 12, 12),
          child: Column(children: [
            Container(width: 38, height: 4, decoration: BoxDecoration(
              color: const Color(0xFFD7CCD5), borderRadius: BorderRadius.circular(5))),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: Text(panel == 'details' ? 'Post Details' : 'Comments',
                style: const TextStyle(color: AppStyles.navy, fontSize: 18, fontWeight: FontWeight.w800))),
              const Icon(Icons.keyboard_arrow_down_rounded, color: AppStyles.navy, size: 27),
            ]),
          ]))),
        const Divider(color: Color(0xFFF0E4EA), height: 1),
        Expanded(child: panel == 'details' ? _detailsBody(dark: false) : _commentsBody()),
        if (panel == 'comments') _commentComposer(),
      ]),
    ),
  );

  Widget _commentsBody() {
    if (loadingComments) return const Center(child: CircularProgressIndicator(color: pink));
    if (commentsFailed) {
      return Center(child: TextButton(onPressed: _loadComments,
      child: const Text('Unable to load comments · Retry', style: TextStyle(color: pink))));
    }
    if (comments.isEmpty) {
      return const Center(child: Text('Be the first to comment',
      style: TextStyle(color: Color(0xFF8C8194))));
    }
    return ListView.separated(padding: const EdgeInsets.all(16), itemCount: comments.length,
      separatorBuilder: (_, _) => const Divider(color: Color(0xFFF1E5EF)),
      itemBuilder: (context, index) {
        final c = comments[index];
        final avatar = Uri.tryParse(c.avatarUrl);
        final validAvatar = avatar != null &&
            (avatar.scheme == 'https' || avatar.scheme == 'http');
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: const Color(0xFFFFE5F1),
            child: ClipOval(
              child: validAvatar
                  ? Image.network(
                      c.avatarUrl,
                      width: 40,
                      height: 40,
                      fit: BoxFit.cover,
                      errorBuilder: (_, error, _) {
                        developer.log('Comment avatar image unavailable: ${error.runtimeType}',
                            name: 'MomEase.Learn.Comments');
                        return const Icon(Icons.person_outline, color: pink, size: 22);
                      },
                    )
                  : const Icon(Icons.person_outline, color: pink, size: 22),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(c.displayName, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppStyles.navy, fontSize: 13,
                fontWeight: FontWeight.w700)),
            const SizedBox(height: 5),
            Text(c.body, style: const TextStyle(color: AppStyles.navy,
              fontSize: 14, height: 1.5)),
            const SizedBox(height: 5),
            Text('${c.createdAt.toLocal().year}-${c.createdAt.toLocal().month.toString().padLeft(2,'0')}-${c.createdAt.toLocal().day.toString().padLeft(2,'0')}',
              style: const TextStyle(color: Color(0xFF9A8F9C), fontSize: 11)),
          ])),
        ]);
      });
  }

  Widget _commentComposer() => SafeArea(top: false, child: Padding(
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
    child: Row(children: [
      Expanded(child: TextField(controller: commentInput, maxLength: 1000, minLines: 1, maxLines: 3,
        style: const TextStyle(color: AppStyles.navy),
        decoration: InputDecoration(counterText: '', hintText: 'Share your thoughts...',
          hintStyle: const TextStyle(color: Color(0xFF968C99)), filled: true,
          fillColor: const Color(0xFFF7EDF4), isDense: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(28), borderSide: BorderSide.none)))),
      IconButton(onPressed: sending ? null : _sendComment,
        icon: Icon(Icons.send_rounded, color: sending ? Colors.grey : pink)),
    ]),
  ));

  // Avoid displaying raw source URLs in the reading body.
  List<Widget> _sections({required bool dark}) {
    final result = <Widget>[];
    final chunks = r.content.trim().split(RegExp(r'\n\s*\n'));
    final textColor = dark ? const Color(0xFFE7E5EA) : const Color(0xFF394058);
    final headingColor = dark ? Colors.white : AppStyles.navy;
    for (final chunk in chunks) {
      final value = chunk.trim();
      if (value.isEmpty) continue;
      final isSource = RegExp(r'^(SOURCE|REFERENCES):', caseSensitive: false).hasMatch(value);
      if (isSource) {
        // Source attribution is shown in a small, separate footer.
        result.add(Padding(padding: const EdgeInsets.only(top: 14, bottom: 10),
          child: Text(value.replaceAll(RegExp(r'https?://\S+'), '[source link]'),
            style: TextStyle(color: dark ? Colors.white54 : Colors.black45, fontSize: 11, height: 1.4))));
        continue;
      }
      final heading = value.length < 85 && !value.contains('\n') &&
          !value.endsWith('.') && (value == value.toUpperCase() || value.split(' ').length <= 7);
      result.add(Padding(padding: EdgeInsets.only(top: heading ? 20 : 0, bottom: heading ? 9 : 16),
        child: SelectableText(heading ? _heading(value) : value,
          style: TextStyle(color: heading ? headingColor : textColor,
            fontSize: heading ? 19 : 15.5, fontWeight: heading ? FontWeight.w800 : FontWeight.w400,
            height: heading ? 1.35 : 1.7))));
    }
    return result;
  }

  String _heading(String s) {
    if (s != s.toUpperCase()) return s;
    final lower = s.toLowerCase();
    return lower.isEmpty ? lower : lower[0].toUpperCase() + lower.substring(1);
  }

  // A video panel needs its own ListView. The Article page already has a
  // scrolling ListView, so render its details as a non-scrolling Column.
  Widget _detailsBody({required bool dark, bool scrollable = true}) {
    final children = <Widget>[
    Text(r.category.toUpperCase(), style: const TextStyle(color: pink, fontWeight: FontWeight.w800, fontSize: 11, letterSpacing: 1.2)),
    const SizedBox(height: 9),
    Text(r.title, style: TextStyle(fontSize: 24, height: 1.3, fontWeight: FontWeight.w900,
      color: dark ? Colors.white : AppStyles.navy)),
    const SizedBox(height: 7),
    Text('MomEase Health Education', style: TextStyle(color: dark ? Colors.white54 : Colors.black45, fontSize: 12)),
    const SizedBox(height: 4),
    Text(_publishedLabel, style: TextStyle(color: dark ? Colors.white54 : const Color(0xFF928A97), fontSize: 11)),
    const SizedBox(height: 16),
    ..._sections(dark: dark),
    Container(padding: const EdgeInsets.all(13), decoration: BoxDecoration(
      color: dark ? const Color(0xFF30303B) : const Color(0xFFFFEDF5),
      borderRadius: BorderRadius.circular(12)),
      child: Text('Educational content only. Please consult your maternity care professional for medical advice.',
        style: TextStyle(color: dark ? Colors.white70 : AppStyles.navy, fontSize: 12, height: 1.5))),
    ];
    if (scrollable) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
        children: children,
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: children,
      ),
    );
  }

  Widget _articlePage() => Scaffold(
    backgroundColor: const Color(0xFFFFFBFD),
    appBar: AppBar(centerTitle: true, backgroundColor: Colors.white, surfaceTintColor: Colors.white,
      leading: IconButton(onPressed: () => Navigator.maybePop(context),
        icon: const Icon(Icons.chevron_left_rounded, size: 30, color: AppStyles.navy)),
      title: const Text('Article', style: TextStyle(color: AppStyles.navy, fontWeight: FontWeight.w800)),
      actions: const [SizedBox(width: 48)]),
    body: ListView(children: [
      SizedBox(height: 250, child: r.coverUrl.trim().isEmpty
        ? const ColoredBox(color: Color(0xFFFFE9F3), child: Icon(Icons.auto_stories_rounded, size: 64, color: AppStyles.pink))
        : Image.network(r.coverUrl, fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const ColoredBox(color: Color(0xFFFFE9F3),
            child: Icon(Icons.auto_stories_rounded, color: AppStyles.pink, size: 64)))),
      _detailsBody(dark: false, scrollable: false),
    ]),
    bottomNavigationBar: SafeArea(top: false, child: Container(color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
        TextButton.icon(onPressed: busy ? null : _toggleLike,
          icon: Icon(liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            color: liked ? AppStyles.pink : AppStyles.navy),
          label: Text(likes > 0 ? '$likes' : 'Like', style: const TextStyle(color: AppStyles.navy))),
        IconButton(onPressed: _openArticleComments,
          tooltip: 'Comments',
          icon: const Icon(Icons.mode_comment_outlined, color: AppStyles.navy)),
        TextButton.icon(onPressed: busy ? null : _toggleSave,
          icon: Icon(saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
            color: saved ? AppStyles.pink : AppStyles.navy),
          label: Text(saved ? 'Saved' : 'Save', style: const TextStyle(color: AppStyles.navy))),
        IconButton(onPressed: _share, icon: const Icon(Icons.share_outlined, color: AppStyles.navy)),
      ]))),
  );

  @override
  Widget build(BuildContext context) => isVideo ? _videoPage() : _articlePage();
}
