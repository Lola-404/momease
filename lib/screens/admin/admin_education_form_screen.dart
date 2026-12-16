import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../../controllers/admin_education_controller.dart';
import '../../models/education_model.dart';
import '../../widgets/confirmation_dialog.dart';
import '../../widgets/snackbar.dart';
import '../../utils/app_styles.dart';

class AdminEducationFormScreen extends StatefulWidget {
  const AdminEducationFormScreen({super.key,required this.controller,this.resource});
  final AdminEducationController controller;
  final EducationResource? resource;
  @override
  State<AdminEducationFormScreen> createState()=>_AdminEducationFormScreenState();
}
class _AdminEducationFormScreenState extends State<AdminEducationFormScreen>{
  static const navy=Color(0xFF17214A),pink=Color(0xFFD91C78);
  final _key=GlobalKey<FormState>();
  late final TextEditingController _title,_content,_video,_duration;
  late String _type,_category,_cover;
  Uint8List? _bytes;
  String? _extension;
  bool _busy=false;
  bool get _archived=>widget.resource?.status=='archived';
  @override
  void initState(){super.initState();final r=widget.resource;_title=TextEditingController(text:r?.title??'');_content=TextEditingController(text:r?.content??'');_video=TextEditingController(text:r?.videoUrl??'');_duration=TextEditingController(text:r?.duration?.toString()??'');_type=r?.type??'article';_category=r?.category??'Nutrition';_cover=r?.coverUrl??'';}
  @override
  void dispose(){_title.dispose();_content.dispose();_video.dispose();_duration.dispose();super.dispose();}
  Future<void> _pick() async {
    if(_busy||_archived)return;
    setState(()=>_busy=true);
    try{
      final file=await ImagePicker().pickImage(source:ImageSource.gallery);
      if(file==null||!mounted)return;
      if(await file.length()>5242880)throw ArgumentError('Cover too large');
      final ext=file.name.split('.').last.toLowerCase();final bytes=await file.readAsBytes();
      if(!AdminEducationController.validCover(bytes,ext))throw ArgumentError('Invalid image');
      if(mounted)setState((){_bytes=bytes;_extension=ext;});
    }catch(e){debugPrint('[AdminEducation] Cover selection failed: ${e.runtimeType}');if(mounted)MomEaseSnackBar.showError(context,message:'Choose a JPG, PNG or WEBP image up to 5 MB.');}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  Future<void> _save(String status) async {
    if(_busy||_archived||!(_key.currentState?.validate()??false))return;
    if(_bytes==null&&_cover.isEmpty){MomEaseSnackBar.showError(context,message:'Please select a cover image.');return;}
    setState(()=>_busy=true);
    try{
      final ok=await MomEaseConfirmationDialog.show(context,title:status=='published'?'Publish resource?':'Save as draft?',message:status=='published'?'This resource will be visible in Learn Hub.':'This resource will be hidden from Learn Hub until published.',confirmText:status=='published'?'Publish':'Save');
      if(!ok||!mounted)return;
      await widget.controller.save(id:widget.resource?.id,title:_title.text,category:_category,type:_type,content:_content.text,video:_video.text,cover:_cover,duration:_duration.text,status:status,bytes:_bytes,extension:_extension);
      if(!mounted)return;
      MomEaseSnackBar.showSuccess(context,message:status=='published'?'Resource published.':'Draft saved.');
      setState(()=>_busy=false);
      Navigator.pop(context,true);
    }catch(e){debugPrint('[AdminEducation] Save failed: ${e.runtimeType}');if(mounted)MomEaseSnackBar.showError(context,message:'Unable to save resource. Check your connection and try again.');}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  void _preview(){
    final url=_type=='video'?AdminEducationController.normalizeVimeo(_video.text):null;
    if(_type=='video'&&url==null){MomEaseSnackBar.showError(context,message:'Enter a valid HTTPS Vimeo link.');return;}
    Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>_EducationPreview(title:_title.text.trim(),content:_content.text,cover:_cover,bytes:_bytes,video:url)));
  }
  InputDecoration _dec(String hint, IconData icon) {
    OutlineInputBorder border(Color color, [double width=1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: color,width:width));
    return InputDecoration(hintText:hint, hintStyle:const TextStyle(color:Color(0xFFAAA3AA),fontSize:13),
      prefixIcon:Icon(icon,color:const Color(0xFF8B8793),size:20), filled:true,fillColor:Colors.white,
      contentPadding:const EdgeInsets.symmetric(horizontal:16,vertical:17),
      border:border(const Color(0xFFE9E2E7)), enabledBorder:border(const Color(0xFFE9E2E7)),
      disabledBorder:border(const Color(0xFFE9E2E7)),focusedBorder:border(pink,1.5),
      errorBorder:border(Colors.redAccent),focusedErrorBorder:border(Colors.redAccent,1.5));
  }
  Widget _label(String text)=>Padding(padding:const EdgeInsets.only(bottom:9),child:Text(text,
    style:const TextStyle(color:navy,fontSize:14,fontWeight:FontWeight.w700)));
  Widget _gap()=>const SizedBox(height:18);
  Widget _typeCard(String type,bool disabled){
    final selected=_type==type;
    final color=selected?pink:const Color(0xFF77717E);
    return Expanded(child:Semantics(selected:selected,button:true,child:Material(
      color:selected?const Color(0xFFFCE8F2):Colors.white,
      shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(14),side:BorderSide(color:selected?pink:const Color(0xFFE9E2E7))),
      child:InkWell(borderRadius:BorderRadius.circular(14),onTap:disabled?null:()=>setState(()=>_type=type),
        child:Padding(padding:const EdgeInsets.symmetric(horizontal:8,vertical:15),child:Column(children:[
          Icon(type=='article'?Icons.article_outlined:Icons.videocam_outlined,color:color,size:25),
          const SizedBox(height:7),Text(type=='article'?'Article':'Video',textAlign:TextAlign.center,
            style:TextStyle(color:color,fontWeight:FontWeight.w700)),
          if(selected)const Padding(padding:EdgeInsets.only(top:4),child:Icon(Icons.check_circle_outline,color:pink,size:16))
          else const SizedBox(height:20),
        ]))))));
  }
  @override
  Widget build(BuildContext context){
    final disabled=_busy||_archived;
    final categories={...AdminEducationController.categories,_category}.toList();
    return PopScope(canPop:!_busy,child:Scaffold(backgroundColor:Colors.white,
      appBar:_resourceAppBar(context,_archived?'Archived Resource':widget.resource==null?'Add Resource':'Edit Resource',busy:_busy),
      body:SafeArea(child:Align(alignment:Alignment.topCenter,child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:520),
        child:Form(key:_key,child:ListView(keyboardDismissBehavior:ScrollViewKeyboardDismissBehavior.onDrag,
          padding:const EdgeInsets.fromLTRB(20,12,20,28),children:[
          Center(child:Column(children:[
            Container(width:70,height:70,decoration:const BoxDecoration(color:Color(0xFFFCE4F0),shape:BoxShape.circle),
              child:const Icon(Icons.menu_book_outlined,size:34,color:pink)),
            const SizedBox(height:14),Text('Resource Information',style:AppStyles.pageTitleNavy,textAlign:TextAlign.center),
            const SizedBox(height:8),Text(widget.resource==null?'Create educational content for MomEase mothers.':'View or update educational content.',style:AppStyles.helperText,textAlign:TextAlign.center),
          ])),const SizedBox(height:24),
          if(_archived)const Padding(padding:EdgeInsets.only(bottom:12),child:Text('Restore this resource from the list before editing.')),
          _label('Resource Type'),Row(crossAxisAlignment:CrossAxisAlignment.start,children:[_typeCard('article',disabled),const SizedBox(width:10),_typeCard('video',disabled)]),_gap(),
          Container(padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:const Color(0xFFFFFCFD),borderRadius:BorderRadius.circular(24),border:Border.all(color:const Color(0xFFF0E7EC))),
          child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
            _label('Cover Image *'),
            InkWell(onTap:disabled?null:_pick,borderRadius:BorderRadius.circular(16),child:Container(height:140,clipBehavior:Clip.antiAlias,
              decoration:BoxDecoration(color:const Color(0xFFFCF0F7),borderRadius:BorderRadius.circular(16),border:Border.all(color:const Color(0xFFEBD3E1))),
              child:_bytes!=null?Image.memory(_bytes!,fit:BoxFit.cover):_cover.isNotEmpty?Image.network(_cover,fit:BoxFit.cover,errorBuilder:(_,_,_)=>const Center(child:Icon(Icons.broken_image_outlined))):const Column(mainAxisAlignment:MainAxisAlignment.center,children:[
                Icon(Icons.add_photo_alternate_outlined,color:pink,size:32),SizedBox(height:8),Text('Upload Cover Image',style:TextStyle(color:pink,fontWeight:FontWeight.w600)),SizedBox(height:4),Text('JPG, PNG, WEBP · Max 5 MB',style:TextStyle(fontSize:11,color:Color(0xFF77717E)))]))),
            if(!disabled)TextButton(onPressed:_pick,child:const Text('Choose / Change Cover',style:TextStyle(color:pink))),_gap(),
            _label('Resource Title *'),TextFormField(controller:_title,enabled:!disabled,maxLength:180,style:AppStyles.inputText,
              decoration:_dec('Enter resource title',Icons.title_rounded),validator:(v){final n=(v??'').trim().length;return n<3||n>180?'Enter 3–180 characters.':null;}),_gap(),
            _label('Category *'),DropdownButtonFormField<String>(initialValue:_category,isExpanded:true,style:AppStyles.inputText,decoration:_dec('Select category',Icons.category_outlined),items:categories.map((c)=>DropdownMenuItem(value:c,child:Text(c,overflow:TextOverflow.ellipsis))).toList(),onChanged:disabled?null:(v){if(v!=null)setState(()=>_category=v);},validator:(v)=>AdminEducationController.categories.contains(v)?null:'Select a supported category.'),_gap(),
            if(_type=='video')...[ _label('Vimeo Video URL *'),TextFormField(controller:_video,enabled:!disabled,keyboardType:TextInputType.url,style:AppStyles.inputText,decoration:_dec('https://vimeo.com/...',Icons.link_rounded),validator:(v)=>AdminEducationController.normalizeVimeo(v??'')==null?'Enter a valid HTTPS Vimeo video link.':null),const SizedBox(height:6),const Text('Video must allow embedded playback.',style:TextStyle(fontSize:12)),_gap()],
            _label(_type=='article'?'Article Content *':'Video Description'),TextFormField(controller:_content,enabled:!disabled,minLines:5,maxLines:12,style:AppStyles.inputText,decoration:_dec(_type=='article'?'Enter article content...':'Enter video description...',Icons.notes_rounded).copyWith(prefixIcon:const SizedBox.shrink(),prefixIconConstraints:const BoxConstraints()),validator:(v)=>_type=='article'&&(v??'').trim().isEmpty?'Article content is required.':null),_gap(),
            _label('Duration (minutes)'),TextFormField(controller:_duration,enabled:!disabled,keyboardType:TextInputType.number,style:AppStyles.inputText,decoration:_dec('Optional',Icons.schedule_outlined),validator:(v){if((v??'').trim().isEmpty)return null;final n=int.tryParse(v!.trim());return n==null||n<0||n>600?'Enter a whole number from 0 to 600.':null;}),
          ])),_gap(),
          OutlinedButton.icon(onPressed:_busy?null:_preview,style:OutlinedButton.styleFrom(foregroundColor:navy,minimumSize:const Size.fromHeight(48),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(24)),side:const BorderSide(color:Color(0xFFE0DDEA))),icon:const Icon(Icons.visibility_outlined),label:const Text('Preview Resource')),_gap(),
          if(!_archived)...[
            AppStyles.primaryActionButton(label:'Publish Resource',onPressed:disabled?null:()=>_save('published'),isLoading:_busy),
            const SizedBox(height:10),OutlinedButton(onPressed:disabled?null:()=>_save('draft'),style:OutlinedButton.styleFrom(foregroundColor:pink,minimumSize:const Size.fromHeight(48),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(24)),side:const BorderSide(color:Color(0xFFE9B6D1))),child:const Text('Save as Draft')),
          ],if(_busy)const Center(child:Padding(padding:EdgeInsets.all(12),child:CircularProgressIndicator(color:pink))),
        ])))))));
  }
}
AppBar _resourceAppBar(BuildContext context,String title,{bool busy=false})=>AppBar(
  backgroundColor:Colors.white,foregroundColor:const Color(0xFF17214A),surfaceTintColor:Colors.transparent,elevation:0,centerTitle:true,
  leading:IconButton(tooltip:'Back',onPressed:busy?null:()=>Navigator.pop(context),icon:const Icon(Icons.arrow_back_ios_new_rounded,size:22)),
  title:Text(title,style:const TextStyle(fontSize:18,fontWeight:FontWeight.w800)));

class _EducationPreview extends StatefulWidget{
  const _EducationPreview({required this.title,required this.content,required this.cover,this.bytes,this.video});
  final String title,content,cover;final Uint8List? bytes;final String? video;
  @override State<_EducationPreview> createState()=>_EducationPreviewState();
}
class _EducationPreviewState extends State<_EducationPreview>{
  WebViewController? _player;bool _failed=false;
  @override void initState(){super.initState();final video=widget.video;if(video!=null){_player=WebViewController()..setJavaScriptMode(JavaScriptMode.unrestricted)..setNavigationDelegate(NavigationDelegate(onNavigationRequest:(r){final u=Uri.tryParse(r.url);return u!=null&&u.scheme=='https'&&(u.host=='vimeo.com'||u.host.endsWith('.vimeo.com'))?NavigationDecision.navigate:NavigationDecision.prevent;},onWebResourceError:(e){if(e.isForMainFrame==true&&mounted)setState(()=>_failed=true);}))..loadRequest(Uri.parse(video));}}
  @override Widget build(BuildContext context)=>Scaffold(backgroundColor:Colors.white,appBar:_resourceAppBar(context,'Resource Preview'),body:SafeArea(child:ListView(padding:const EdgeInsets.all(16),children:[if(_player!=null)SizedBox(height:220,child:_failed?const Center(child:Text('Video unavailable. Check Vimeo embedding settings.')):WebViewWidget(controller:_player!))else if(widget.bytes!=null)Image.memory(widget.bytes!,height:200,fit:BoxFit.cover)else if(widget.cover.isNotEmpty)Image.network(widget.cover,height:200,fit:BoxFit.cover,errorBuilder:(_,_,_)=>const Icon(Icons.broken_image_outlined)),const SizedBox(height:16),Text(widget.title,style:const TextStyle(color:Color(0xFF17214A),fontSize:22,fontWeight:FontWeight.w800)),const SizedBox(height:12),Text(widget.content,style:const TextStyle(fontSize:15,height:1.5))])));
}
