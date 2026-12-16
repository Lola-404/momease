import 'dart:developer' as developer;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../controllers/education_controller.dart';
import '../../controllers/community_controller.dart';
import '../../models/education_model.dart';
import '../../models/community_model.dart';
import '../../utils/app_styles.dart';
import '../../services/education_interaction_service.dart';
import 'education_collection_screen.dart';
import 'education_detail_screen.dart';
import 'community_post_detail_screen.dart';
import 'community_create_post_screen.dart';
import 'community_liked_posts_screen.dart';
import '../../widgets/snackbar.dart';

class ExploreScreen extends StatefulWidget {
  final void Function(int centreId, String centreName)? onOpenCentre;
  final bool learnOnly;
  const ExploreScreen({super.key, this.onOpenCentre, this.learnOnly = false});
  @override
  State<ExploreScreen> createState() => _ExploreState();
}

class _ExploreState extends State<ExploreScreen> {
  final edu = EducationController(),
      community = CommunityController(),
      search = TextEditingController();
  final EducationInteractionService interactions = EducationInteractionService();
  final FocusNode _searchFocus = FocusNode();
  List<String> _searchHistory = <String>[];
  bool _showSuggestions = false;
  String get _historyKey =>
      'momease_explore_search_${tab}_${Supabase.instance.client.auth.currentUser?.id ?? 'guest'}';

  Future<void> _loadSearchHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final values = prefs.getStringList(_historyKey) ?? <String>[];
      if (mounted) setState(() => _searchHistory = values.take(3).toList());
    } catch (error) {
      developer.log('Search history load failed', name: 'MomEase.Explore', error: error.runtimeType);
    }
  }

  Future<void> _saveSearchHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_historyKey, _searchHistory);
    } catch (error) {
      developer.log('Search history save failed', name: 'MomEase.Explore', error: error.runtimeType);
    }
  }

  Future<void> _commitSearch(String raw) async {
    final value = raw.trim();
    if (value.isEmpty) return;
    setState(() {
      _searchHistory.removeWhere((term) => term.toLowerCase() == value.toLowerCase());
      _searchHistory.insert(0, value);
      if (_searchHistory.length > 3) _searchHistory = _searchHistory.take(3).toList();
      search.value = TextEditingValue(text: value,
          selection: TextSelection.collapsed(offset: value.length));
      _showSuggestions = false;
    });
    _searchFocus.unfocus();
    await _saveSearchHistory();
  }

  Future<void> _removeSearchHistory(String value) async {
    setState(() => _searchHistory.remove(value));
    await _saveSearchHistory();
  }

  Future<void> _clearSearchHistory() async {
    setState(() => _searchHistory.clear());
    await _saveSearchHistory();
  }

  Widget _searchSuggestions() {
    final history = _searchHistory.take(3).toList();
    final slots = 3 - history.length;
    final recommendations = <String>[];
    if (tab == 0) {
      final latest = resources.where((r) => r.status == 'published').toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      for (final resource in latest) {
        final title = resource.title.trim();
        if (title.isNotEmpty && !history.contains(title) && !recommendations.contains(title)) {
          recommendations.add(title);
          if (recommendations.length >= slots) break;
        }
      }
    } else {
      final latest = [...posts]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      for (final post in latest) {
        final title = post.title.trim();
        if (title.isNotEmpty && !history.contains(title) && !recommendations.contains(title)) {
          recommendations.add(title);
          if (recommendations.length >= slots) break;
        }
      }
    }
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
      decoration: BoxDecoration(color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFF2E5ED))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (history.isNotEmpty) ...[
          Row(children: [
            const Expanded(child: Text('Recent Searches', style: TextStyle(
              color: AppStyles.navy, fontWeight: FontWeight.w800, fontSize: 13))),
            TextButton(onPressed: _clearSearchHistory,
              child: const Text('Clear all', style: TextStyle(color: AppStyles.pink, fontSize: 12))),
          ]),
          for (final term in history)
            ListTile(dense: true, contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.history_rounded, color: AppStyles.pink, size: 19),
              title: Text(term, maxLines: 2, overflow: TextOverflow.ellipsis),
              trailing: IconButton(tooltip: 'Remove search',
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: () => _removeSearchHistory(term)),
              onTap: () => _commitSearch(term)),
        ],
        if (recommendations.isNotEmpty) ...[
          if (history.isNotEmpty) const Divider(height: 18),
          Text(history.isEmpty ? 'Recommended Searches' : 'Recommended Searches',
            style: const TextStyle(color: AppStyles.navy, fontWeight: FontWeight.w800, fontSize: 13)),
          for (final term in recommendations)
            ListTile(dense: true, contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.search_rounded, color: AppStyles.pink, size: 19),
              title: Text(term, maxLines: 2, overflow: TextOverflow.ellipsis),
              onTap: () => _commitSearch(term)),
        ],
        if (history.isEmpty && recommendations.isEmpty)
          const Padding(padding: EdgeInsets.all(12), child: Text('No suggestions available yet')),
      ]),
    );
  }

  Set<String> likedIds = <String>{};
  Set<String> savedIds = <String>{};
  bool updatingLike = false;
  List<EducationResource> resources = [];
  List<CommunityPost> posts = [];
  bool loading = true, allowed = false;
  int tab = 0;
  String category = 'For You', sort = 'Latest', error = '';
  static const learnTabs = ['For You', 'Nutrition', 'Baby Growth', 'Wellness', 'Symptoms', 'Mental Health'];
  @override
  void initState() {
    super.initState();
    _load();
    _loadSearchHistory();
    _searchFocus.addListener(() {
      if (mounted) setState(() => _showSuggestions = _searchFocus.hasFocus);
    });
  }

  @override
  void dispose() {
    _searchFocus.dispose();
    search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = '';
    });
    try {
      final e = await edu.load();
      await _refreshInteractions();
      final can = widget.learnOnly ? false : await community.service.allowed();
      final p = can ? await community.load() : <CommunityPost>[];
      if (mounted) {
        setState(() {
          resources = e;
          allowed = can;
          posts = p;
        });
      }
      developer.log(
        'Explore loaded: resources=${e.length}, posts=${p.length}',
        name: 'MomEase.Explore',
      );
    } catch (ex, st) {
      developer.log(
        'Explore load failed',
        name: 'MomEase.Explore',
        error: ex,
        stackTrace: st,
      );
      if (mounted) {
        setState(() => error = 'Unable to load content. Please retry.');
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _refreshInteractions() async {
    try {
      final likes = await interactions.likedIds();
      final saves = await interactions.savedIds();
      if (mounted) setState(() { likedIds = likes; savedIds = saves; });
    } catch (error) {
      developer.log('Unable to refresh learning interactions: $error', name: 'MomEase.Explore');
    }
  }

  Future<void> _openEducation(EducationResource r) async {
    await Navigator.push<void>(context,
      MaterialPageRoute(builder: (_) => EducationDetailScreen(resource: r)));
    if (mounted) await _refreshInteractions();
  }

  Future<void> _toggleEducationLike(EducationResource r) async {
    if (updatingLike) return;
    setState(() => updatingLike = true);
    try {
      await interactions.setLiked(r.id, !likedIds.contains(r.id));
      await _refreshInteractions();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to update like. Please sign in and try again.')));
      }
    } finally {
      if (mounted) setState(() => updatingLike = false);
    }
  }

  Future<void> _openCollection() async {
    await Navigator.push<void>(context, MaterialPageRoute(
      builder: (_) => EducationCollectionScreen(resources: resources)));
    if (mounted) await _refreshInteractions();
  }

  Future<void> _openLikedCommunity() async {
    await Navigator.push<void>(context, MaterialPageRoute(
      builder: (_) => CommunityLikedPostsScreen(onOpenCentre: widget.onOpenCentre),
    ));
    if (mounted) await _load();
  }

  Future<void> _openCreate() async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const CommunityCreatePostScreen()),
    );
    if (result == true) _load();
  }

  Future<void> _openPost(CommunityPost post) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CommunityPostDetailScreen(
          post: post,
          onOpenCentre: widget.onOpenCentre,
        ),
      ),
    );
    if (mounted) _load();
  }

  Future<void> _toggleLike(CommunityPost p) async {
    try {
      await community.service.like(p);
      developer.log('Like toggled', name: 'MomEase.Community');
      await _load();
    } catch (e) {
      if (mounted) {
        MomEaseSnackBar.showError(context, message:'Unable to update like');
      }
    }
  }

  Widget _educationCard(EducationResource r) => InkWell(
    borderRadius: BorderRadius.circular(18),
    onTap: () => _openEducation(r),
    child: Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFF2E9F0)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .035), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Stack(children: [
          AspectRatio(
            aspectRatio: r.type == 'video' ? 1.12 : .82,
            child: r.coverUrl.trim().isNotEmpty
              ? Image.network(r.coverUrl, fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => _coverFallback(r))
              : _coverFallback(r),
          ),
          if (r.type == 'video') Positioned(
            left: 10, top: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              decoration: BoxDecoration(color: Colors.black.withValues(alpha: .67), borderRadius: BorderRadius.circular(20)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 16),
                Text(' VIDEO${r.duration == null ? '' : ' · ${r.duration} min'}', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(11, 12, 11, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(r.title, maxLines: 3, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, height: 1.35, color: AppStyles.navy)),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: Text(r.category, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, color: Color(0xFF8C8491)))),
              InkWell(
                onTap: () => _toggleEducationLike(r),
                child: Padding(padding: const EdgeInsets.all(4), child: Icon(
                  likedIds.contains(r.id) ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                  size: 20, color: AppStyles.pink)),
              ),
            ]),
          ]),
        ),
      ]),
    ),
  );

  Widget _coverFallback(EducationResource r) {
    final IconData icon;
    final List<Color> palette;
    switch (r.category) {
      case 'Nutrition':
        icon = Icons.restaurant_rounded;
        palette = const [Color(0xFFFFE3CC), Color(0xFFFFBFA9)];
        break;
      case 'Baby Growth':
        icon = Icons.child_care_rounded;
        palette = const [Color(0xFFE4DAFF), Color(0xFFB6B6F3)];
        break;
      case 'Wellness':
        icon = Icons.spa_rounded;
        palette = const [Color(0xFFD7F4E7), Color(0xFF9DDBCB)];
        break;
      case 'Symptoms':
        icon = Icons.health_and_safety_rounded;
        palette = const [Color(0xFFFFDFE5), Color(0xFFFFB5C9)];
        break;
      default:
        icon = Icons.favorite_rounded;
        palette = const [Color(0xFFFFE0EF), Color(0xFFE2C7ED)];
    }
    return Container(
      decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: palette)),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(icon, size: 56, color: AppStyles.navy.withValues(alpha: .55)),
        const SizedBox(height: 12),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text(r.category.toUpperCase(), textAlign: TextAlign.center,
            style: const TextStyle(color: AppStyles.navy, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.5))),
      ]),
    );
  }

  Widget _postCard(CommunityPost p) => Card(
    color: Colors.white,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    margin: const EdgeInsets.only(bottom: 12),
    child: InkWell(
      onTap: () => _openPost(p),
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 17,
                  backgroundColor: const Color(0xFFFFE7F0),
                  backgroundImage:
                      !p.anonymous && p.avatar != null && p.avatar!.isNotEmpty
                      ? NetworkImage(p.avatar!)
                      : null,
                  child: p.anonymous || p.avatar == null
                      ? const Icon(
                          Icons.person_outline,
                          color: AppStyles.pink,
                          size: 18,
                        )
                      : null,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    p.authorName,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppStyles.navy,
                    ),
                  ),
                ),
                Text(
                  '${p.createdAt.day}/${p.createdAt.month}/${p.createdAt.year}',
                  style: const TextStyle(color: Colors.grey, fontSize: 11),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (p.title.trim().isNotEmpty) ...[
              Text(p.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppStyles.navy)),
              const SizedBox(height: 6),
            ],
            Text(
              p.content,
              maxLines: 5,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14, height: 1.5),
            ),
            if(p.videoPath!=null) const Padding(padding:EdgeInsets.only(top:8),child:Row(children:[Icon(Icons.play_circle_outline,color:AppStyles.pink),SizedBox(width:6),Text('Video post')])),
            if (p.images.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: FutureBuilder<String>(
                  future: community.service.signedImage(p.images.first),
                  builder: (c, s) => s.hasData
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.network(
                            s.data!,
                            height: 170,
                            width: double.infinity,
                            fit: BoxFit.cover,
                          ),
                        )
                      : const SizedBox(
                          height: 60,
                          child: Center(child: CircularProgressIndicator()),
                        ),
                ),
              ),
            const SizedBox(height: 10),
            Row(
              children: [
                IconButton(
                  onPressed: () => _toggleLike(p),
                  icon: Icon(
                    p.liked ? Icons.favorite : Icons.favorite_border,
                    color: AppStyles.pink,
                    size: 20,
                  ),
                ),
                Text('${p.likes}'),
                const SizedBox(width: 14),
                const Icon(
                  Icons.mode_comment_outlined,
                  size: 19,
                  color: AppStyles.navy,
                ),
                const SizedBox(width: 6),
                Text('${p.comments}'),
                if (p.authorId == community.service.uid) ...[
                  const Spacer(),
                  const Icon(Icons.visibility_outlined, size:18,color:AppStyles.navy),
                  const SizedBox(width:4),
                  FutureBuilder<int>(future:community.service.ownViews(p.id),
                    builder:(context,snapshot)=>Text(snapshot.hasData ? '${snapshot.data}' : '—')),
                ],
              ],
            ),
          ],
        ),
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final visible = edu.filter(resources, search.text, category == 'For You' ? 'All' : category);
    final feed = community.filter(posts, search.text, sort);
    return Scaffold(
      backgroundColor: const Color(0xFFFFFAFD),
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: Text(widget.learnOnly ? 'Learn Hub' : 'Explore', style: AppStyles.pageTitleNavy),
        actions: [
          if (tab == 0) IconButton(
            tooltip: 'My collection',
            onPressed: _openCollection,
            icon: const Icon(Icons.bookmarks_outlined, color: AppStyles.navy),
          ),
          if (tab == 1 && allowed) IconButton(
            tooltip: 'My liked posts',
            onPressed: _openLikedCommunity,
            icon: const Icon(Icons.favorite_border_rounded, color: AppStyles.navy),
          ),
        ],
      ),
      floatingActionButton: tab == 1 && allowed
          ? FloatingActionButton.extended(
              backgroundColor: AppStyles.pink,
              foregroundColor: Colors.white,
              onPressed: _openCreate,
              icon: const Icon(Icons.edit),
              label: const Text('New Post'),
            )
          : null,
      body: Column(
        children: [
          if (!widget.learnOnly) Container(
            color: Colors.white,
            child: Row(
              children: [
                for (final (i, label) in ['Learn', 'Community'].indexed)
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        setState(() {
                          tab = i;
                          search.clear();
                          _showSuggestions = false;
                        });
                        _searchFocus.unfocus();
                        _loadSearchHistory();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              color: tab == i
                                  ? AppStyles.pink
                                  : Colors.transparent,
                              width: 3,
                            ),
                          ),
                        ),
                        child: Text(
                          label,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: tab == i ? AppStyles.pink : AppStyles.navy,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: TextField(
              controller: search,
              focusNode: _searchFocus,
              textInputAction: TextInputAction.search,
              onSubmitted: _commitSearch,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: tab == 0
                    ? 'Search articles and videos'
                    : 'Search community posts',
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          if (_showSuggestions && search.text.trim().isEmpty)
            Expanded(child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.only(bottom: 12),
              children: [_searchSuggestions()],
            )),
          if (!(_showSuggestions && search.text.trim().isEmpty)) ...[
          if (tab == 0)
            SizedBox(
              height: 52,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: learnTabs.length,
                itemBuilder: (context, i) {
                  final name = learnTabs[i];
                  final selected = category == name;

                  return Padding(
                    padding: const EdgeInsets.only(right: 24),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        developer.log(
                          'Learn category selected: $name',
                          name: 'MomEase.Explore',
                        );
                        setState(() => category = name);
                      },
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Text(
                            name,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: selected
                                  ? AppStyles.pink
                                  : const Color(0xFF44404A),
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              fontSize: 13,
                            ),
                          ),
                          if (selected)
                            Positioned(
                              bottom: 0,
                              child: Container(
                                width: 32,
                                height: 3,
                                decoration: BoxDecoration(
                                  color: AppStyles.pink,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
           if (tab == 1)
             SizedBox(
               height: 52,
               child: Row(children: [
                 for (final option in ['Latest', 'Most Liked', 'Most Discussed'])
                   Expanded(child: InkWell(
                     onTap: () {
                       developer.log('Community sort selected: $option', name: 'MomEase.Community');
                       setState(() => sort = option);
                     },
                     child: Container(
                       alignment: Alignment.center,
                       decoration: BoxDecoration(border: Border(bottom: BorderSide(
                         color: sort == option ? AppStyles.pink : Colors.transparent, width: 2.5,
                       ))),
                       child: Text(option, textAlign: TextAlign.center, style: TextStyle(
                         fontSize: 12, fontWeight: sort == option ? FontWeight.w700 : FontWeight.w500,
                         color: sort == option ? AppStyles.pink : AppStyles.navy,
                       )),
                     ),
                   )),
               ]),
             ),
           Padding(
             padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
             child: Row(children: [
               Expanded(child: Text(tab == 0 ? (category == 'For You' ? 'Discover for You' : category) : 'Mom Discussions',
                 style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppStyles.navy))),
               if (tab == 0) Text('${visible.length} resources', style: const TextStyle(color: Colors.grey, fontSize: 12)),

             ]),
           ),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : error.isNotEmpty
                ? Center(
                    child: TextButton(
                      onPressed: _load,
                      child: Text('$error Tap to retry'),
                    ),
                  )
                : tab == 1 && !allowed
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Community is available to active pregnant woman accounts only.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _load,
                    child: tab == 0
                        ? (visible.isEmpty
                              ? ListView(
                                  children: const [
                                    SizedBox(height: 100),
                                    Center(
                                      child: Text('No learning resources yet'),
                                    ),
                                  ],
                                )
                               : LayoutBuilder(
                                   builder: (c, constraints) {
                                     final cardWidth = (constraints.maxWidth - 42) / 2;
                                     final columns = <List<EducationResource>>[[], []];
                                     for (var i = 0; i < visible.length; i++) {
                                       columns[i % 2].add(visible[i]);
                                     }
                                     return ListView(
                                       padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
                                       children: [
                                         Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                           for (var i = 0; i < 2; i++) ...[
                                             if (i > 0) const SizedBox(width: 14),
                                             SizedBox(
                                               width: cardWidth,
                                               child: Column(children: [
                                                 for (final resource in columns[i]) ...[
                                                   _educationCard(resource),
                                                   const SizedBox(height: 14),
                                                 ],
                                               ]),
                                             ),
                                           ],
                                         ]),
                                       ],
                                     );
                                   },
                                 ))
                        : ListView(
                            padding: const EdgeInsets.fromLTRB(14, 8, 14, 100),
                            children: feed.isEmpty
                                ? [
                                    const SizedBox(height: 100),
                                    const Center(
                                      child: Text('No community posts yet'),
                                    ),
                                  ]
                                : feed.map(_postCard).toList(),
                          ),
                  ),
          ),
          ],
        ],
      ),
    );
  }
}
