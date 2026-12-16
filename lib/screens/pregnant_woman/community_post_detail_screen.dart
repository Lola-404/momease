import '../confinement/pregnant_confinement_screen.dart';
import 'dart:developer' as developer;

import 'package:material_ui/material_ui.dart';

import '../../models/community_model.dart';
import '../../services/community_service.dart';
import '../../utils/app_styles.dart';
import '../../widgets/snackbar.dart';
import '../../widgets/success_dialog.dart';
import 'package:video_player/video_player.dart';
import '../../widgets/confirmation_dialog.dart';
import 'community_edit_post_screen.dart';

class CommunityPostDetailScreen extends StatefulWidget {
  final CommunityPost post;
  final void Function(int centreId, String centreName)? onOpenCentre;

  const CommunityPostDetailScreen({
    super.key,
    required this.post,
    this.onOpenCentre,
  });

  @override
  State<CommunityPostDetailScreen> createState() =>
      _CommunityPostDetailScreenState();
}

class _CommunityPostDetailScreenState extends State<CommunityPostDetailScreen> {
  final CommunityService service = CommunityService();
  final TextEditingController input = TextEditingController();

  List<CommunityComment> comments = [];
  List<CentreMention> centres = [];

  bool busy = false;
  int? ownViewCount;
  Future<String>? _videoUrl;
  bool liking = false;

  @override
  void initState() {
    super.initState();

    developer.log(
      'Opening community post: ${widget.post.id}',
      name: 'MomEase.Community',
    );

    _load();
    _recordUniqueView();
    if (widget.post.authorId == service.uid) _refreshOwnViews();
    if(widget.post.videoPath!=null){_videoUrl=service.signedVideo(widget.post.videoPath!);}
  }

  Future<void> _recordUniqueView() async {
    // The database RPC excludes the author and deduplicates viewers.
    try {
      await service.recordView(widget.post.id);
    } catch (error, stackTrace) {
      developer.log('Unique view recording failed', name: 'MomEase.Community',
          error: error, stackTrace: stackTrace);
    }
  }

  Future<void> _refreshOwnViews() async {
    try {
      final count = await service.ownViews(widget.post.id);
      if (mounted) setState(() => ownViewCount = count);
    } catch (error, stackTrace) {
      developer.log('Unique view count loading failed', name: 'MomEase.Community',
          error: error, stackTrace: stackTrace);
    }
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  void _msg(String message) {
    if (!mounted) return;

    MomEaseSnackBar.showInfo(context,message:message);
  }

  // ============================================================
  // LOAD COMMENTS AND CONFINEMENT CENTRES
  // ============================================================

  Future<void> _load() async {
    developer.log('Loading comments and centres', name: 'MomEase.Community');

    try {
      final loadedComments = await service.getComments(widget.post.id);

      final loadedCentres = await service.centres();

      if (!mounted) return;

      setState(() {
        comments = loadedComments;
        centres = loadedCentres;
      });

      developer.log(
        'Loaded ${loadedComments.length} comments and '
        '${loadedCentres.length} centres',
        name: 'MomEase.Community',
      );
    } catch (error, stackTrace) {
      developer.log(
        'Failed to load post details',
        name: 'MomEase.Community',
        error: error,
        stackTrace: stackTrace,
      );

      _msg('Unable to load comments');
    }
  }

  // ============================================================
  // CREATE COMMENT
  // ============================================================

  Future<void> _comment() async {
    final text = input.text.trim();

    if (text.isEmpty || busy) return;

    setState(() {
      busy = true;
    });

    developer.log(
      'Submitting comment for post ${widget.post.id}',
      name: 'MomEase.Community',
    );

    try {
      await service.comment(widget.post.id, text);

      if (!mounted) return;

      input.clear();

      await _load();

      developer.log(
        'Comment submitted successfully',
        name: 'MomEase.Community',
      );

      _msg('Comment posted successfully');
    } catch (error, stackTrace) {
      developer.log(
        'Comment submission failed',
        name: 'MomEase.Community',
        error: error,
        stackTrace: stackTrace,
      );

      _msg('Unable to post comment');
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
        });
      }
    }
  }

  Future<void> _toggleLike() async {
    if (liking) return;
    setState(() => liking = true);
    try {
      await service.like(widget.post);
      if (!mounted) return;
      setState(() {
        widget.post.liked = !widget.post.liked;
        widget.post.likes += widget.post.liked ? 1 : -1;
      });
    } catch (error, stackTrace) {
      developer.log('Like update failed', name: 'MomEase.Community', error: error, stackTrace: stackTrace);
      _msg('Unable to update like');
    } finally {
      if (mounted) setState(() => liking = false);
    }
  }

  // ============================================================
  // REPORT POST
  // ============================================================

  Future<void> _report() async {
    if(widget.post.authorId==service.uid){_msg('You cannot report your own post');return;}
    developer.log(
      'Opening report dialog for post ${widget.post.id}',
      name: 'MomEase.Community',
    );

    String reason = 'inappropriate';
    String reportDetails = '';

    final shouldSubmit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setLocalState) {
            return AlertDialog(
              title: const Text('Report Post'),

              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Why are you reporting this post?'),

                    const SizedBox(height: 12),

                    DropdownButtonFormField<String>(
                      initialValue: reason,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Reason',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'inappropriate',
                          child: Text('Inappropriate'),
                        ),
                        DropdownMenuItem(
                          value: 'harassment',
                          child: Text('Harassment'),
                        ),
                        DropdownMenuItem(value: 'spam', child: Text('Spam')),
                        DropdownMenuItem(
                          value: 'misleading_health_info',
                          child: Text('Misleading health information'),
                        ),
                        DropdownMenuItem(value: 'other', child: Text('Other')),
                      ],
                      onChanged: (value) {
                        if (value == null) return;

                        setLocalState(() {
                          reason = value;
                        });
                      },
                    ),

                    const SizedBox(height: 16),

                    TextFormField(
                      maxLines: 3,
                      maxLength: 1000,
                      decoration: const InputDecoration(
                        labelText: 'Details (optional)',
                        hintText: 'Tell us more...',
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (value) {
                        reportDetails = value;
                      },
                    ),
                  ],
                ),
              ),

              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.of(dialogContext).pop(false);
                  },
                  child: const Text('Cancel'),
                ),

                FilledButton(
                  onPressed: () {
                    Navigator.of(dialogContext).pop(true);
                  },
                  child: const Text('Submit'),
                ),
              ],
            );
          },
        );
      },
    );

    if (shouldSubmit != true || !mounted) {
      developer.log('Report cancelled', name: 'MomEase.Community');
      return;
    }

    try {
      developer.log('Submitting report: $reason', name: 'MomEase.Community');

      await service.report(widget.post.id, reason, reportDetails);

      developer.log('Report submitted successfully', name: 'MomEase.Community');

      if (!mounted) return;

      await MomEaseSuccessDialog.show(context,title:'Report Submitted',message:'Thank you. Your report will be reviewed.');
    } catch (error, stackTrace) {
      developer.log(
        'Report submission failed',
        name: 'MomEase.Community',
        error: error,
        stackTrace: stackTrace,
      );

      _msg(
        'Could not submit report. '
        'You may have already reported this post.',
      );
    }
  }

  // ============================================================
  // CONFINEMENT CENTRE SMART LINKING
  // ============================================================

  List<InlineSpan> _mentions(String text) {
    final List<InlineSpan> spans = [];

    final candidates = [...centres]
      ..sort((a, b) => b.name.length.compareTo(a.name.length));

    final wordCharacter = RegExp(r'[\p{L}\p{N}]', unicode: true);

    int index = 0;
    final plainText = StringBuffer();

    void flushPlainText() {
      if (plainText.isEmpty) return;

      spans.add(TextSpan(text: plainText.toString()));

      plainText.clear();
    }

    while (index < text.length) {
      CentreMention? match;

      for (final centre in candidates) {
        final name = centre.name;

        if (name.length < 3) continue;

        if (index + name.length > text.length) {
          continue;
        }

        final substring = text.substring(index, index + name.length);

        if (substring.toLowerCase() != name.toLowerCase()) {
          continue;
        }

        final beforeIsBoundary =
            index == 0 || !wordCharacter.hasMatch(text[index - 1]);

        final end = index + name.length;

        final afterIsBoundary =
            end == text.length || !wordCharacter.hasMatch(text[end]);

        if (beforeIsBoundary && afterIsBoundary) {
          match = centre;
          break;
        }
      }

      if (match != null) {
        flushPlainText();

        final centre = match;

        final matchedText = text.substring(index, index + centre.name.length);

        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: InkWell(
              borderRadius: BorderRadius.circular(4),
              onTap: () {
                developer.log(
                  'Centre mention tapped: '
                  '${centre.id} - ${centre.name}',
                  name: 'MomEase.Community',
                );

                if (widget.onOpenCentre != null) {
                  widget.onOpenCentre!(centre.id, centre.name);
                } else {
                  Navigator.of(context).push(MaterialPageRoute<void>
                  (builder: (_) => PregnantConfinementScreen(initialCentreId: centre.id)));
                }
              },
              child: Text(
                '$matchedText ⌕',
                style: const TextStyle(
                  color: AppStyles.pink,
                  decoration: TextDecoration.underline,
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
              ),
            ),
          ),
        );

        index += centre.name.length;
      } else {
        plainText.write(text[index]);
        index++;
      }
    }

    flushPlainText();

    return spans;
  }

  // ============================================================
  // POST IMAGE
  // ============================================================

  Widget _buildPostImage(String path) {
    return FutureBuilder<String>(
      future: service.signedImage(path),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SizedBox(
            height: 100,
            child: Center(
              child: CircularProgressIndicator(color: AppStyles.pink),
            ),
          );
        }

        if (snapshot.hasError || !snapshot.hasData || snapshot.data!.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Center(child: Text('Unable to load image')),
          );
        }

        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              snapshot.data!,
              height: 220,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) {
                return const SizedBox(
                  height: 100,
                  child: Center(child: Text('Image unavailable')),
                );
              },
            ),
          ),
        );
      },
    );
  }

  // ============================================================
  // COMMENT CARD
  // ============================================================

  Widget _buildComment(CommunityComment comment) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const CircleAvatar(
            radius: 18,
            backgroundColor: Color(0xFFFFE7F0),
            child: Icon(
              Icons.person_outline_rounded,
              color: AppStyles.pink,
              size: 20,
            ),
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  comment.authorName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppStyles.navy,
                    fontSize: 13,
                  ),
                ),

                const SizedBox(height: 4),

                Text(
                  comment.text,
                  style: const TextStyle(fontSize: 13, height: 1.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _editOwnPost() async {
    if (widget.post.authorId != service.uid) return;
    final changed = await Navigator.push<bool>(context, MaterialPageRoute(
      builder: (_) => CommunityEditPostScreen(post: widget.post),
    ));
    if (changed == true && mounted) Navigator.pop(context, true);
  }

  Future<void> _deleteOwnPost() async {
    if (widget.post.authorId != service.uid) return;
    final confirmed = await MomEaseConfirmationDialog.show(context,
      title: 'Delete Post?', message: 'This post will be permanently deleted.',
      confirmText: 'Delete', isDestructive: true);
    if (!confirmed || !mounted) return;
    try {
      await service.deleteOwnPost(widget.post.id);
      developer.log('Community post deleted', name: 'MomEase.Community');
      if (mounted) Navigator.pop(context, true);
    } catch (error, stackTrace) {
      developer.log('Community post deletion failed', name: 'MomEase.Community', error: error, stackTrace: stackTrace);
      if (mounted) MomEaseSnackBar.showError(context, message: 'Unable to delete post. Please try again.');
    }
  }

  String _dateLabel() {
    final edited = widget.post.updatedAt != null &&
        widget.post.updatedAt!.isAfter(widget.post.createdAt.add(const Duration(seconds: 2)));
    final date = (edited ? widget.post.updatedAt! : widget.post.createdAt).toLocal();
    final h = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final suffix = date.hour < 12 ? 'AM' : 'PM';
    const months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
    return '${edited ? 'Edited on' : 'Published on'} ${date.day} ${months[date.month - 1]} ${date.year}, $h:$minute $suffix';
  }

  // ============================================================
  // MAIN UI
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,

      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const SizedBox.shrink(),
        centerTitle: true,
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.chevron_left, color: AppStyles.navy, size: 30),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          if (widget.post.authorId == service.uid)
            PopupMenuButton<String>(
              tooltip: 'Post options',
              icon: const Icon(Icons.more_vert, color: AppStyles.navy),
              onSelected: (value) {
                if (value == 'edit') _editOwnPost();
                if (value == 'delete') _deleteOwnPost();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit', child: Text('Edit Post')),
                PopupMenuItem(value: 'delete', child: Text('Delete Post')),
              ],
            ),
          if(widget.post.authorId!=service.uid) IconButton(
            tooltip: 'Report Post',
            onPressed: _report,
            icon: const Icon(Icons.flag_outlined, color: AppStyles.navy),
          ),
        ],
      ),

      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                // Author
                Row(
                  children: [
                    const CircleAvatar(
                      radius: 20,
                      backgroundColor: Color(0xFFFFE7F0),
                      child: Icon(
                        Icons.person_outline_rounded,
                        color: AppStyles.pink,
                      ),
                    ),

                    const SizedBox(width: 10),

                    Expanded(
                      child: Text(
                        widget.post.authorName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: AppStyles.navy,
                        ),
                      ),
                    ),
                  ],
                ),

                if(widget.post.authorId==service.uid && ownViewCount!=null) Padding(padding:const EdgeInsets.only(top:8),child:Text('$ownViewCount unique views',style:const TextStyle(color:Colors.grey,fontSize:12))),
                const SizedBox(height: 8),
                Text(_dateLabel(), style: const TextStyle(color: Colors.grey, fontSize: 12)),
                const SizedBox(height: 16),

                if (widget.post.title.trim().isNotEmpty) ...[
                  Text(widget.post.title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: AppStyles.navy)),
                  const SizedBox(height: 10),
                ],
                // Post content
                Text.rich(
                  TextSpan(
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.55,
                      color: AppStyles.navy,
                    ),
                    children: _mentions(widget.post.content),
                  ),
                ),

                // Post images
                if (widget.post.images.isNotEmpty) ...[
                  const SizedBox(height: 16),

                  ...widget.post.images.map((path) => _buildPostImage(path)),
                ],

                if(_videoUrl!=null) FutureBuilder<String>(future:_videoUrl,builder:(context,snapshot){
                  if(!snapshot.hasData)return const Padding(padding:EdgeInsets.all(16),child:Center(child:CircularProgressIndicator()));
                  return _CommunityVideoPlayer(url:snapshot.data!);
                }),
                const SizedBox(height: 20),

                const Divider(),
                Row(children: [
                  IconButton(
                    tooltip: widget.post.liked ? 'Unlike' : 'Like',
                    onPressed: liking ? null : _toggleLike,
                    icon: Icon(widget.post.liked ? Icons.favorite : Icons.favorite_border, color: AppStyles.pink),
                  ),
                  Text('${widget.post.likes} Likes'),
                  const SizedBox(width: 20),
                  const Icon(Icons.mode_comment_outlined, color: AppStyles.navy, size: 20),
                  const SizedBox(width: 6),
                  Text('${comments.length} Comments'),
                ]),
                const SizedBox(height: 12),

                Text(
                  'Comments (${comments.length})',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppStyles.navy,
                  ),
                ),

                const SizedBox(height: 12),

                if (comments.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: Text(
                        'No comments yet. Be the first to comment!',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey),
                      ),
                    ),
                  ),

                ...comments.map((comment) => _buildComment(comment)),
              ],
            ),
          ),

          // Comment input
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Color(0xFFF2E9F0))),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: input,
                      maxLength: 1000,
                      maxLines: 1,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) {
                        if (!busy) {
                          _comment();
                        }
                      },
                      decoration: InputDecoration(
                        counterText: '',
                        hintText: 'Write a comment...',
                        filled: true,
                        fillColor: const Color(0xFFFFFAFD),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: Color(0xFFF2E9F0),
                          ),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(width: 8),

                  IconButton(
                    tooltip: 'Send Comment',
                    onPressed: busy ? null : _comment,
                    icon: busy
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppStyles.pink,
                            ),
                          )
                        : const Icon(Icons.send_rounded, color: AppStyles.pink),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CommunityVideoPlayer extends StatefulWidget {
  const _CommunityVideoPlayer({required this.url});
  final String url;
  @override State<_CommunityVideoPlayer> createState()=>_CommunityVideoPlayerState();
}
class _CommunityVideoPlayerState extends State<_CommunityVideoPlayer>{
  late final VideoPlayerController player;
  bool ready=false;
  @override void initState(){super.initState();player=VideoPlayerController.networkUrl(Uri.parse(widget.url));player.initialize().then((_){if(mounted)setState(()=>ready=true);}).catchError((Object e){});}
  @override void dispose(){player.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.symmetric(vertical:12),child:ClipRRect(borderRadius:BorderRadius.circular(14),child:AspectRatio(aspectRatio:ready && player.value.aspectRatio>0?player.value.aspectRatio:16/9,child:Stack(alignment:Alignment.center,children:[if(ready)VideoPlayer(player) else const Center(child:CircularProgressIndicator()),if(ready)IconButton(onPressed:(){setState((){player.value.isPlaying?player.pause():player.play();});},icon:Icon(player.value.isPlaying?Icons.pause_circle:Icons.play_circle,color:Colors.white,size:54))]))));
}
