import 'dart:developer' as developer;

import 'package:material_ui/material_ui.dart';

import '../../models/community_model.dart';
import '../../services/community_service.dart';
import '../../utils/app_styles.dart';
import 'community_post_detail_screen.dart';

/// Current user's liked Community posts (independent from Learn Hub saves).
class CommunityLikedPostsScreen extends StatefulWidget {
  final void Function(int centreId, String centreName)? onOpenCentre;

  const CommunityLikedPostsScreen({super.key, this.onOpenCentre});

  @override
  State<CommunityLikedPostsScreen> createState() =>
      _CommunityLikedPostsScreenState();
}

class _CommunityLikedPostsScreenState extends State<CommunityLikedPostsScreen> {
  final CommunityService service = CommunityService();
  List<CommunityPost> likedPosts = [];
  bool loading = true;
  String? errorMessage;
  final Set<String> updating = <String>{};

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    if (mounted) setState(() { loading = true; errorMessage = null; });
    try {
      // The existing service marks each post.liked for the authenticated user.
      final all = await service.posts();
      if (mounted) {
        setState(() {
          likedPosts = all.where((post) => post.liked).toList();
        });
      }
    } catch (error, stackTrace) {
      developer.log('Liked community posts loading failed',
          name: 'MomEase.Community', error: error, stackTrace: stackTrace);
      if (mounted) setState(() => errorMessage = 'Unable to load liked posts.');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _open(CommunityPost post) async {
    await Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (_) => CommunityPostDetailScreen(
        post: post,
        onOpenCentre: widget.onOpenCentre,
      ),
    ));
    if (mounted) await _refresh();
  }

  Future<void> _unlike(CommunityPost post) async {
    if (updating.contains(post.id)) return;
    setState(() => updating.add(post.id));
    try {
      await service.like(post);
      if (mounted) await _refresh();
    } catch (error, stackTrace) {
      developer.log('Unlike community post failed', name: 'MomEase.Community',
          error: error, stackTrace: stackTrace);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to update like. Please retry.')),
        );
      }
    } finally {
      if (mounted) setState(() => updating.remove(post.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFFAFD),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.chevron_left, size: 30, color: AppStyles.navy),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text('Liked Posts', style: AppStyles.pageTitleNavy),
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : errorMessage != null
              ? Center(child: TextButton(
                  onPressed: _refresh, child: Text('$errorMessage Tap to retry'),
                ))
              : RefreshIndicator(
                  onRefresh: _refresh,
                  child: likedPosts.isEmpty
                      ? ListView(children: const [
                          SizedBox(height: 140),
                          Icon(Icons.favorite_border, size: 56, color: Colors.grey),
                          SizedBox(height: 16),
                          Center(child: Text('No liked Community posts yet')),
                        ])
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                          itemCount: likedPosts.length,
                          itemBuilder: (context, index) {
                            final post = likedPosts[index];
                            return Card(
                              color: Colors.white,
                              margin: const EdgeInsets.only(bottom: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () => _open(post),
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(children: [
                                        const CircleAvatar(
                                          radius: 17,
                                          backgroundColor: Color(0xFFFFE7F0),
                                          child: Icon(Icons.person_outline,
                                              size: 19, color: AppStyles.pink),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(child: Text(post.authorName,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              color: AppStyles.navy,
                                            ))),
                                      ]),
                                      const SizedBox(height: 12),
                                      if (post.title.trim().isNotEmpty) ...[
                                        Text(post.title, style: const TextStyle(
                                          fontSize: 16, fontWeight: FontWeight.w700,
                                          color: AppStyles.navy,
                                        )),
                                        const SizedBox(height: 6),
                                      ],
                                      Text(post.content, maxLines: 4,
                                          overflow: TextOverflow.ellipsis),
                                      const SizedBox(height: 10),
                                      Row(children: [
                                        IconButton(
                                          tooltip: 'Unlike',
                                          onPressed: updating.contains(post.id)
                                              ? null : () => _unlike(post),
                                          icon: const Icon(Icons.favorite,
                                              color: AppStyles.pink),
                                        ),
                                        Text('${post.likes}'),
                                        const SizedBox(width: 18),
                                        const Icon(Icons.mode_comment_outlined,
                                            size: 19, color: AppStyles.navy),
                                        const SizedBox(width: 6),
                                        Text('${post.comments}'),
                                      ]),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
    );
  }
}
