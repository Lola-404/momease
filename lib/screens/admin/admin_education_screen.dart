import 'package:material_ui/material_ui.dart';
import '../../controllers/admin_education_controller.dart';
import '../../models/education_model.dart';
import '../../widgets/confirmation_dialog.dart';
import '../../widgets/snackbar.dart';
import '../../utils/app_styles.dart';
import 'admin_education_form_screen.dart';

class AdminEducationScreen extends StatefulWidget {
  const AdminEducationScreen({super.key});
  @override
  State<AdminEducationScreen> createState() => _AdminEducationScreenState();
}
class _AdminEducationScreenState extends State<AdminEducationScreen> {
  final _controller = AdminEducationController();
  final _search = TextEditingController();
  List<EducationResource> _rows = [];
  bool _loading = true, _failed = false, _busy = false;
  String _type = 'all', _status = 'all', _sort = 'newest';
  static const navy=Color(0xFF17214A), pink=Color(0xFFD91C78), lavender=Color(0xFFE9DFF7);
  @override
  void initState(){super.initState(); _load();}
  @override
  void dispose(){_search.dispose();super.dispose();}
  Future<void> _load() async {
    setState((){_loading=true;_failed=false;});
    try {
      final rows=await _controller.load();
      if(mounted) setState(()=>_rows=rows);
    } catch(e){debugPrint('[AdminEducation] Load failed: ${e.runtimeType}');if(mounted)setState(()=>_failed=true);}
    finally{if(mounted)setState(()=>_loading=false);}
  }
  Future<void> _edit([EducationResource? resource]) async {
    if(_busy || _loading || _failed)return;
    final changed=await Navigator.of(context).push<bool>(MaterialPageRoute(builder:(_)=>AdminEducationFormScreen(resource:resource,controller:_controller)));
    if(mounted && changed==true) await _load();
  }
  Future<void> _change(EducationResource r) async {
    if(_busy || _loading || _failed)return;
    setState(()=>_busy=true);
    final restoring=r.status=='archived';
    try {
      final ok=await MomEaseConfirmationDialog.show(context,title:restoring?'Restore resource?':'Remove resource?',message:restoring?'Restore this resource as a draft.':'Hide this resource from Learn Hub? Existing interactions will be retained.',confirmText:restoring?'Restore':'Remove',isDestructive:!restoring);
      if(!ok || !mounted)return;
      if(restoring){await _controller.restore(r);}else{await _controller.archive(r);}
      if(!mounted)return;
      MomEaseSnackBar.showSuccess(context,message:restoring?'Resource restored as draft.':'Resource archived.');
      await _load();
    }catch(e){debugPrint('[AdminEducation] Status change failed: ${e.runtimeType}');if(mounted)MomEaseSnackBar.showError(context,message:'Unable to update resource. Please try again.');}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  Widget _stat(String label,int count,Color color)=>Expanded(child:Container(padding:const EdgeInsets.all(10),decoration:BoxDecoration(color:color,borderRadius:BorderRadius.circular(14)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('$count',style:const TextStyle(color:navy,fontSize:23,fontWeight:FontWeight.w800)),Text(label,style:const TextStyle(color:navy,fontSize:11))])));
  Widget _card(EducationResource r){
    final archived=r.status=='archived';
    final published=r.status=='published';
    return Card(color:const Color(0xFFFFF7FB),elevation:0,margin:const EdgeInsets.only(bottom:10),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(16),side:const BorderSide(color:Color(0xFFF0E2EA))),child:Column(children:[InkWell(borderRadius:BorderRadius.circular(16),onTap:_busy?null:()=>_edit(r),child:Padding(padding:const EdgeInsets.all(12),child:Row(children:[ClipRRect(borderRadius:BorderRadius.circular(10),child:SizedBox(width:68,height:68,child:r.coverUrl.isEmpty?const Icon(Icons.image_outlined,color:pink):Image.network(r.coverUrl,fit:BoxFit.cover,errorBuilder:(_,_,_)=>const Icon(Icons.image_not_supported_outlined,color:pink)))),const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(r.title,style:const TextStyle(color:navy,fontSize:15,fontWeight:FontWeight.w700)),const SizedBox(height:4),Text('${r.category} · ${r.type=='video'?'Video':'Article'}',style:const TextStyle(color:Color(0xFF77759A),fontSize:12)),const SizedBox(height:5),Container(padding:const EdgeInsets.symmetric(horizontal:9,vertical:4),decoration:BoxDecoration(color:published?const Color(0xFFD8F5F0):archived?const Color(0xFFF0EDF0):lavender,borderRadius:BorderRadius.circular(20)),child:Text(published?'Published':archived?'Archived':'Draft',style:TextStyle(color:published?const Color(0xFF117A72):navy,fontSize:11,fontWeight:FontWeight.w600)))])),const Icon(Icons.chevron_right_rounded,color:navy)]))),const Divider(height:1,color:Color(0xFFF0E2EA)),Padding(padding:const EdgeInsets.symmetric(horizontal:8),child:Row(mainAxisAlignment:MainAxisAlignment.end,children:[TextButton.icon(onPressed:_busy?null:()=>_edit(r),icon:const Icon(Icons.edit_outlined,size:16),label:Text(archived?'View':'Edit')),TextButton.icon(onPressed:_busy?null:()=>_change(r),style:TextButton.styleFrom(foregroundColor:archived?navy:const Color(0xFFB53950)),icon:Icon(archived?Icons.unarchive_outlined:Icons.archive_outlined,size:16),label:Text(archived?'Restore':'Remove'))]))]));
  }
  InputDecoration _filterDecoration()=>InputDecoration(
    filled:true,fillColor:const Color(0xFFFCF9FB),isDense:true,
    contentPadding:const EdgeInsets.symmetric(horizontal:12,vertical:14),
    border:OutlineInputBorder(borderRadius:BorderRadius.circular(14),borderSide:const BorderSide(color:Color(0xFFE9E2E7))),
    enabledBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(14),borderSide:const BorderSide(color:Color(0xFFE9E2E7))),
    focusedBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(14),borderSide:const BorderSide(color:pink)));
  Widget _filter(String label,String value,Map<String,String> options,ValueChanged<String?> change)=>Column(
    crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(label,style:const TextStyle(color:Color(0xFF77717E),fontSize:12,fontWeight:FontWeight.w600)),
      const SizedBox(height:6),DropdownButtonFormField<String>(initialValue:value,isExpanded:true,
        style:const TextStyle(color:navy,fontSize:13,fontWeight:FontWeight.w600),
        icon:const Icon(Icons.keyboard_arrow_down_rounded,color:Color(0xFF7955A1)),decoration:_filterDecoration(),
        items:options.entries.map((e)=>DropdownMenuItem(value:e.key,child:Text(e.value,overflow:TextOverflow.ellipsis))).toList(),onChanged:change),
    ]);
  @override
  Widget build(BuildContext context){
    final q=_search.text.trim().toLowerCase();
    final shown=_rows.where((r)=>(_type=='all'||r.type==_type)&&(_status=='all'||r.status==_status)&&('${r.title} ${r.category}'.toLowerCase().contains(q))).toList();
    shown.sort((a,b){
      final name=a.title.toLowerCase().compareTo(b.title.toLowerCase());
      switch(_sort){
        case 'az':return name;
        case 'za':return -name;
        case 'oldest':return a.createdAt.compareTo(b.createdAt);
        default:return b.createdAt.compareTo(a.createdAt);
      }
    });
    return Scaffold(backgroundColor:Colors.white,
      appBar:AppBar(backgroundColor:Colors.white,foregroundColor:navy,surfaceTintColor:Colors.transparent,elevation:0,centerTitle:true,
        leading:IconButton(tooltip:'Back',icon:const Icon(Icons.arrow_back_ios_new_rounded,size:22),onPressed:()=>Navigator.pop(context)),
        title:const Text('Education Management',style:TextStyle(fontSize:18,fontWeight:FontWeight.w800))),
      body:SafeArea(child:_loading?const Center(child:CircularProgressIndicator(color:pink)):
        _failed?Center(child:Column(mainAxisSize:MainAxisSize.min,children:[const Text('Unable to load resources.'),TextButton(onPressed:_load,child:const Text('Try Again'))])):
        Align(alignment:Alignment.topCenter,child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:520),
          child:RefreshIndicator(color:pink,onRefresh:_load,child:ListView(physics:const AlwaysScrollableScrollPhysics(),padding:const EdgeInsets.all(16),children:[
          Row(children:[_stat('Total',_rows.length,const Color(0xFFFFE7F1)),const SizedBox(width:8),_stat('Articles',_rows.where((r)=>r.type=='article').length,lavender),const SizedBox(width:8),_stat('Videos',_rows.where((r)=>r.type=='video').length,const Color(0xFFD8F5F0))]),
          const SizedBox(height:16),AppStyles.primaryActionButton(label:'+ Add Educational Resource',onPressed:_busy?null:()=>_edit()),const SizedBox(height:16),
          Container(decoration:BoxDecoration(color:const Color(0xFFF7F6F9),borderRadius:BorderRadius.circular(30),border:Border.all(color:const Color(0xFFE9E5EB)),boxShadow:const [BoxShadow(color:Color(0x10000000),blurRadius:8,offset:Offset(0,3))]),
            child:TextField(controller:_search,onChanged:(_)=>setState((){}),decoration:InputDecoration(hintText:'Search resources...',hintStyle:const TextStyle(color:Color(0xFF8B8793),fontSize:14),
              suffixIcon:_search.text.isEmpty?const Icon(Icons.search_rounded,color:Color(0xFF8B8793)):IconButton(tooltip:'Clear search',icon:const Icon(Icons.close_rounded),onPressed:()=>setState(_search.clear)),
              border:InputBorder.none,enabledBorder:InputBorder.none,focusedBorder:InputBorder.none,filled:false,contentPadding:const EdgeInsets.symmetric(horizontal:20,vertical:15)))),
          const SizedBox(height:14),Wrap(spacing:8,runSpacing:8,children:['all','article','video'].map((t)=>ChoiceChip(
            label:Text(t=='all'?'All':t=='article'?'Articles':'Videos'),selected:_type==t,showCheckmark:false,
            selectedColor:const Color(0xFFFCE4F0),backgroundColor:const Color(0xFFFCF9FB),
            labelStyle:TextStyle(color:_type==t?pink:navy,fontWeight:FontWeight.w600),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(12)),
            side:BorderSide(color:_type==t?const Color(0xFFE9B6D1):const Color(0xFFE9E2E7)),onSelected:(_)=>setState(()=>_type=t))).toList()),
          const SizedBox(height:14),LayoutBuilder(builder:(context,constraints){
            final status=_filter('Status',_status,{'all':'All statuses','published':'Published','draft':'Draft','archived':'Archived'},(v){if(v!=null)setState(()=>_status=v);});
            final sort=_filter('Sort by',_sort,{'newest':'Newest first','oldest':'Oldest first','az':'Title A–Z','za':'Title Z–A'},(v){if(v!=null)setState(()=>_sort=v);});
            if(constraints.maxWidth<300||MediaQuery.textScalerOf(context).scale(14)>18)return Column(children:[status,const SizedBox(height:10),sort]);
            return Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(child:status),const SizedBox(width:10),Expanded(child:sort)]);
          }),
          const SizedBox(height:18),Text('Educational Resources (${shown.length})',style:const TextStyle(color:navy,fontSize:17,fontWeight:FontWeight.w800)),const SizedBox(height:10),
          if(shown.isEmpty)const Padding(padding:EdgeInsets.all(24),child:Center(child:Text('No resources found.'))),...shown.map(_card),
        ]))))));
  }
}
