import 'dart:developer' as developer;
import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import '../../services/community_service.dart';
import '../../utils/app_styles.dart';
import '../../widgets/snackbar.dart';
import '../../widgets/success_dialog.dart';
import 'package:video_player/video_player.dart';

class CommunityCreatePostScreen extends StatefulWidget {
  const CommunityCreatePostScreen({super.key});
  @override
  State<CommunityCreatePostScreen> createState() => _CommunityCreatePostState();
}

class _CommunityCreatePostState extends State<CommunityCreatePostScreen> {
  final _title = TextEditingController();
  final _text = TextEditingController();
  final _service = CommunityService();
  final List<XFile> _photos = [];
  bool _anonymous = false, _busy = false;
  XFile? _video;
  String _name='MomEase Mama';
  String? _avatar;
  @override
  void initState(){super.initState();_loadProfile();}
  Future<void> _loadProfile() async {
    try { final u=await _service.currentAuthor(); if(mounted)setState((){_name=(u['full_name'] as String?)?.trim().isNotEmpty==true?u['full_name']:'MomEase Mama';_avatar=u['avatar_url'] as String?;}); } catch(e){developer.log('Unable to load author card',name:'MomEase.CreatePost');}
  }
  Future<void> _pickVideo() async {
    try {
      final file=await ImagePicker().pickVideo(source:ImageSource.gallery,maxDuration:const Duration(seconds:60));
      if(file==null)return;
      if(!file.name.toLowerCase().endsWith('.mp4')){_message('Please select an MP4 video');return;}
      final controller=VideoPlayerController.file(File(file.path));
      try {await controller.initialize(); if(controller.value.duration>const Duration(seconds:60)){_message('Video must be 60 seconds or shorter');return;}}finally{await controller.dispose();}
      final bytes=await file.readAsBytes();
      if(bytes.length>30*1024*1024){_message('Video must be under 30 MB. Please choose a smaller video.');return;}
      if(mounted)setState((){_video=file;_photos.clear();});
    }catch(e,st){developer.log('Video selection failed',name:'MomEase.CreatePost',error:e,stackTrace:st);_message('Unable to select video');}
  }
  static const _rose = Color(0xFFD91C78);
  static const _plum = Color(0xFF351438);

  @override
  void dispose() { _title.dispose(); _text.dispose(); super.dispose(); }

  void _message(String text) {
    if (mounted) MomEaseSnackBar.showError(context, message:text);
  }

  Future<void> _pickPhotos() async {
    if(_video!=null)setState(()=>_video=null);
    try {
      final files = await ImagePicker().pickMultiImage(imageQuality: 75, maxWidth: 1400);
      if (!mounted) return;
      setState(() {
        for (final file in files) {
          if (_photos.length < 6 && !_photos.any((p) => p.path == file.path)) _photos.add(file);
        }
      });
      developer.log('Photos selected: ${_photos.length}', name: 'MomEase.CreatePost');
    } catch (e, st) {
      developer.log('Photo picker failed', name: 'MomEase.CreatePost', error: e, stackTrace: st);
      _message('Unable to select photos');
    }
  }

  Future<void> _publish() async {
    if (_title.text.trim().isEmpty || _text.text.trim().isEmpty) {
      _message('Please enter a title and description.'); return;
    }
    if (_title.text.trim().length > 120 || _text.text.trim().length > 500) {
      _message('Title or description is too long.'); return;
    }
    setState(() => _busy = true);
    final uploaded = <String>[];
    String? uploadedVideo;
    try {
      for (final photo in _photos) {
        final bytes = await photo.readAsBytes();
        if (bytes.length > 5 * 1024 * 1024) throw StateError('Photo exceeds 5 MB');
        uploaded.add(await _service.upload(bytes, photo.name.split('.').last));
      }
      if(_video!=null) uploadedVideo=await _service.uploadVideo(await _video!.readAsBytes());
      await _service.create(_text.text, uploaded, _anonymous, title: _title.text, videoPath:uploadedVideo);
      developer.log('Post published', name: 'MomEase.CreatePost');
      if(mounted){await MomEaseSuccessDialog.show(context,title:'Post Published!',
      message:'Your post is now available in the community.'); if(mounted)Navigator.pop(context,true);}
    } catch (e, st) {
      developer.log('Publish failed', name: 'MomEase.CreatePost', error: e, stackTrace: st);
      if(uploadedVideo!=null){try{await _service.removeVideo(uploadedVideo);}catch(_){}}
      for (final path in uploaded) { try { await _service.removeImage(path); } catch (_) {} }
      _message('Unable to publish. Please try again.');
    } finally { if (mounted) setState(() => _busy = false); }
  }

  Widget _action(IconData icon, String label, VoidCallback? onTap) => Expanded(
    child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(color: const Color(0xFFFFF0F7), borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFF8DCE9))),
        child: Column(children: [Icon(icon, color: _plum, size: 25), const SizedBox(height: 8),
          Text(label, style: const TextStyle(color: _plum, fontSize: 12))]),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFFFFBFE),
    appBar: AppBar(
      backgroundColor: const Color(0xFFFFFBFE),
      leading: IconButton(icon: const Icon(Icons.chevron_left, color: AppStyles.navy), onPressed: () => Navigator.pop(context)),
      centerTitle: true,
      title: const Text('Create Post', style: TextStyle(color: _plum, fontSize: 23, fontWeight: FontWeight.w800)),
      actions: [Padding(padding: const EdgeInsets.only(right: 12), child: TextButton(
        onPressed: _busy ? null : _publish,
        style: TextButton.styleFrom(backgroundColor: _rose, foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
        child: Text(_busy ? 'Posting...' : 'Post'),
      ))],
    ),
    body: ListView(padding: const EdgeInsets.fromLTRB(18, 18, 18, 30), children: [
      Row(children: [
        CircleAvatar(radius:27,backgroundColor:const Color(0xFFFFE2EF),
          backgroundImage:!_anonymous && _avatar!=null && _avatar!.isNotEmpty?NetworkImage(_avatar!):null,
          child:_anonymous || _avatar==null || _avatar!.isEmpty?const Icon(Icons.person_rounded,color:_rose,size:28):null),
        const SizedBox(width: 12),
        Expanded(child:Text(_anonymous?'MomEase Mama':_name,style:const TextStyle(color:_plum,fontSize:17,fontWeight:FontWeight.w800))),
        const Icon(Icons.info_outline, color: _plum),
      ]),
      const SizedBox(height: 22),
      TextField(controller: _title, maxLength: 120,
        decoration: InputDecoration(hintText: 'Give your post a title...',
          filled: true, fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: const BorderSide(color: Color(0xFFF2C8DC))),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: const BorderSide(color: Color(0xFFF2C8DC))))),
      const SizedBox(height: 12),
      Container(
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFF1C4DA))),
        child: Stack(children: [
          TextField(controller: _text, maxLength: 500, maxLines: 10, minLines: 10,
            decoration: const InputDecoration(hintText: 'Share your journey, ask a question, or celebrate a milestone...',
              contentPadding: EdgeInsets.fromLTRB(18, 20, 18, 35), border: InputBorder.none)),
          const Positioned(right: 20, bottom: 35, child: Icon(Icons.favorite_rounded, size: 42, color: Color(0xFFFFB5D3))),
        ]),
      ),
      const SizedBox(height: 20),
      Row(children: [
        _action(Icons.image_outlined, 'Photo', _busy ? null : _pickPhotos),
        const SizedBox(width: 7),
        _action(Icons.play_circle_outline, 'Video', _busy ? null : _pickVideo),

      ]),
      if (_video!=null) Padding(padding:const EdgeInsets.only(top:10),child:Chip(label:Text(_video!.name),onDeleted:_busy?null:()=>setState(()=>_video=null))),
      if (_photos.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Wrap(spacing: 8, children: [
        for (final photo in _photos) Chip(label: Text(photo.name, overflow: TextOverflow.ellipsis),
          onDeleted: _busy ? null : () => setState(() => _photos.remove(photo))),
      ])),
      const SizedBox(height: 24),
      Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: Colors.white,
        borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFF1DFE9))),
        child: Row(children: [
          const Icon(Icons.privacy_tip_outlined, color: _plum, size: 28), const SizedBox(width: 12),
          const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Post Anonymously', style: TextStyle(fontWeight: FontWeight.w800, color: _plum)),
            Text('Your name and profile will be hidden.', style: TextStyle(color: Colors.black54, fontSize: 12)),
          ])),
          Switch(value: _anonymous, activeThumbColor: _rose, onChanged: _busy ? null : (v) => setState(() => _anonymous = v)),
        ])),
      const SizedBox(height: 22),
      Container(padding: const EdgeInsets.all(18), decoration: BoxDecoration(
        color: const Color(0xFFFFEFF7), borderRadius: BorderRadius.circular(18)),
        child: const Row(children: [
          Icon(Icons.verified_user_outlined, color: _rose, size: 35), SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Be Kind and Supportive', style: TextStyle(color: _rose, fontWeight: FontWeight.w800, fontSize: 16)),
            SizedBox(height: 5), Text('Let’s keep this a safe and positive space for every mom in our community.',
              style: TextStyle(color: _plum, fontSize: 13)),
          ])),
        ])),
      const SizedBox(height: 22),
      SizedBox(height: 50, child: ElevatedButton(onPressed: _busy ? null : _publish,
        style: ElevatedButton.styleFrom(backgroundColor: AppStyles.pink, foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
        child: Text(_busy ? 'Publishing...' : 'Publish Post'))),
    ]),
  );
}
