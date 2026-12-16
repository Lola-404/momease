import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:file_picker/file_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../controllers/confinement_logger.dart';
import '../../utils/app_styles.dart';
import '../../widgets/confirmation_dialog.dart';
import '../../widgets/error_dialog.dart';
import '../../widgets/success_dialog.dart';
import '../../services/care_notification_service.dart';
import 'confinement_ui.dart';

typedef RequestRow = Map<String,dynamic>;
String _s(RequestRow r,String k)=>r[k]?.toString()??'';
String _label(String s)=>s.split('_').map((w)=>w.isEmpty?w:'${w[0].toUpperCase()}${w.substring(1)}').join(' ');
String _pretty(Object? value){final d=DateTime.tryParse(value?.toString()??'');if(d==null)return 'Not recorded';const months=['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];return '${d.day} ${months[d.month-1]} ${d.year}';}
String _prettyCreated(Object? value){final d=DateTime.tryParse(value?.toString()??'');return d==null?'Not recorded':_pretty(d.toUtc().add(const Duration(hours:8)).toIso8601String());}
String _money(Object? value){final n=double.tryParse(value?.toString()??'');if(n==null)return '—';final parts=n.toStringAsFixed(2).split('.');final whole=parts[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'),(m)=>',');return 'RM $whole.${parts[1]}';}
String _date(DateTime d)=>'${d.year.toString().padLeft(4,'0')}-${d.month.toString().padLeft(2,'0')}-${d.day.toString().padLeft(2,'0')}';
DateTime _today(){final t=DateTime.now().toUtc().add(const Duration(hours:8));return DateTime(t.year,t.month,t.day);}
const _bucket='confinement-request-documents';
const _types={'early':'Early Check-in','late':'Late Check-in','refund':'Cancellation & Refund'};
const _reasons={'early_delivery':'Early delivery','delayed_delivery':'Delayed delivery','hospitalisation':'Hospitalisation','medical':'Medical reasons','loss':'Pregnancy or infant loss','other':'Other'};
const _errors={'Booking unavailable','Booking is not eligible','Invalid request details','Invalid requested date','An open request already exists','Booking changed','Valid supporting document required','Request unavailable','Request no longer available','Review reason required','Invalid refund amount or reason','Payment unavailable','Requested dates unavailable','Customer has overlapping booking','Requested dates fully booked','Invalid delivery date'};
String _error(Object e)=>e is PostgrestException&&_errors.contains(e.message)?e.message:'Unable to complete this action. Please refresh and try again.';
// Anchored menu shared by provider filters, sorting and request reasons.
// Flutter positions the menu below its trigger when space permits and
// keeps it within the safe viewport on smaller screens.
Widget _confinementDropdown({required String placeholder, required String? value, required Map<String,String> options, required ValueChanged<String> onChanged, bool enabled=true}) {
 return LayoutBuilder(builder:(context,constraints){
  final width=constraints.maxWidth;
  final maxHeight=MediaQuery.of(context).size.height*.48;
  return PopupMenuButton<String>(
   enabled:enabled,
   tooltip:placeholder,
   position:PopupMenuPosition.under,
   offset:const Offset(0,4),
   constraints:BoxConstraints(minWidth:width,maxWidth:width,maxHeight:maxHeight),
   color:Colors.white,
   elevation:4,
   shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(13),side:const BorderSide(color:Color(0xFFE7B8D1))),
   onSelected:(v){if(context.mounted&&enabled&&options.containsKey(v))onChanged(v);},
   itemBuilder:(ctx)=>[
    for(final e in options.entries) PopupMenuItem<String>(
     value:e.key,
     height:48,
     padding:const EdgeInsets.symmetric(horizontal:8,vertical:3),
     child:Container(
      padding:const EdgeInsets.symmetric(horizontal:8,vertical:10),
      decoration:BoxDecoration(color:value==e.key?const Color(0xFFFCEEF6):Colors.transparent,borderRadius:BorderRadius.circular(8)),
      child:Row(children:[
       Expanded(child:Text(e.value,style:TextStyle(color:value==e.key?ConfUI.pink:ConfUI.navy,fontSize:13,fontWeight:value==e.key?FontWeight.w600:FontWeight.w400))),
      ]),
     ),
    ),
   ],
   child:Container(
    constraints:const BoxConstraints(minHeight:48),
    padding:const EdgeInsets.symmetric(horizontal:12,vertical:13),
    decoration:BoxDecoration(color:Colors.white,border:Border.all(color:enabled?const Color(0xFFE7B8D1):const Color(0xFFE4E0E5)),borderRadius:BorderRadius.circular(13)),
    child:Row(children:[Expanded(child:Text(options[value]??placeholder,maxLines:2,overflow:TextOverflow.ellipsis,style:TextStyle(color:enabled?ConfUI.navy:ConfUI.muted,fontSize:13,fontWeight:FontWeight.w500))),const SizedBox(width:4),Icon(Icons.expand_more_rounded,color:enabled?ConfUI.pink:ConfUI.muted,size:19)]),
   ),
  );
 });
}
Widget confinementFilterField(BuildContext context, {required String label, required String value, required Map<String,String> options, required ValueChanged<String> onChanged, bool enabled=true}) {
 return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
  Text(label,style:AppStyles.inputLabel),const SizedBox(height:6),
  _confinementDropdown(placeholder:label,value:value,options:options,onChanged:onChanged,enabled:enabled),
 ]);
}
const confinementSortOptions={'latest':'Latest first','oldest':'Oldest first','check_asc':'Check-in earliest','check_desc':'Check-in latest'};

class BookingRequestsScreen extends StatefulWidget {
 const BookingRequestsScreen({super.key,this.bookingId,this.requestId,this.initialType,this.provider=false,this.embedded=false,this.onBusyChanged});
 final String? bookingId,requestId,initialType; final bool provider,embedded; final ValueChanged<bool>? onBusyChanged;
 @override State<BookingRequestsScreen> createState()=>_BookingRequestsState();
}
class _BookingRequestsState extends State<BookingRequestsScreen>{
 final db=Supabase.instance.client;
 late Future<List<RequestRow>> future;
 final details=TextEditingController(), notes=TextEditingController(), amount=TextEditingController();
 final form=GlobalKey<FormState>();
 RequestRow? booking,selected;
 String? type,reason,fileName,extension; Uint8List? bytes; DateTime? date,reportedDelivery;
 bool busy=false,initialized=false;
 String filter="All",sort="latest",query="";
 final search=TextEditingController();
 @override void initState(){super.initState();future=_load();}
 @override void dispose(){details.dispose();notes.dispose();amount.dispose();search.dispose();super.dispose();}
 Future<List<RequestRow>> _load()async{
  try{ConfinementLogger.info('REQUEST','Loading request data');var q=db.from('confinement_booking_requests').select();
  final raw=await (widget.bookingId==null?q:q.eq('booking_id',widget.bookingId!)).order('created_at',ascending:false);
  final rows=raw.map((r)=>Map<String,dynamic>.from(r)).where((r)=>r['status']!='draft').toList();
  if(widget.provider){final items=await db.rpc('conf_provider_bookings') as List;for(final r in rows){for(final b in items){if(b['booking_id']==r['booking_id']){r['customer_name']=b['customer_name'];r['package_name']=b['package_name'];r['paid_price']=b['price'];r['booking_payment_status']=b['payment_status'];r['booking_status']=b['booking_status'];break;}}}}
  if(widget.bookingId!=null&&!widget.provider){final b=await db.from('confinement_bookings').select().eq('confinement_booking_id',widget.bookingId!).maybeSingle();booking=b;if(b!=null){final edd=await db.rpc('conf_booking_edd',params:{'p_booking':widget.bookingId});if(edd is Map){booking={...b,'edd':edd['edd'],'edd_confirmed':edd['confirmed']};}}}
  if(!initialized){initialized=true; final matches=rows.where((r)=>(widget.requestId!=null&&r['request_id']==widget.requestId)||(!widget.provider&&widget.initialType!=null&&['pending','refund_processing','refund_failed'].contains(r['status']))).toList();if(matches.isNotEmpty){selected=matches.first;_prepareReview(selected!);}else if(!widget.provider&&booking?['status']=='confirmed'&&_types.containsKey(widget.initialType)){final t=widget.initialType!;if(_allowed(t)){type=t;reportedDelivery=DateTime.tryParse(_s(booking!,'actual_delivery_date'));}}}
  return rows;}catch(e,st){ConfinementLogger.error('REQUEST',e,st);rethrow;}
 }
 void _prepareReview(RequestRow r){notes.clear();amount.clear();}
 void _reload(){if(!mounted)return;setState(()=>future=_load());try{CareNotificationService.refresh();}catch(e,st){ConfinementLogger.error('REQUEST.NOTIFICATION_REFRESH',e,st);}}
 // A committed operation must not be reported as failed because feedback or refresh failed.
 Future<void> _afterSaved(String title,String message)async{
  if(!mounted)return;
  try{_reload();}catch(e,st){ConfinementLogger.error('REQUEST.REFRESH',e,st);}
  if(!mounted)return;
  try{await MomEaseSuccessDialog.show(context,title:title,message:message);}catch(e,st){ConfinementLogger.error('REQUEST.FEEDBACK',e,st);}
 }
 Future<void> _commitRequest(String id,String rpc,Map<String,dynamic> params,Set<String> accepted)async{
  try{await db.rpc(rpc,params:params);}catch(e,st){
   // A response can fail after the server committed. Read the authoritative state before reporting failure.
   try{final row=await db.from('confinement_booking_requests').select('status').eq('request_id',id).maybeSingle();if(row!=null&&accepted.contains(row['status'])){ConfinementLogger.info('REQUEST','Saved state verified after response error');return;}}catch(checkError,checkTrace){ConfinementLogger.error('REQUEST.VERIFY',checkError,checkTrace);}
   ConfinementLogger.error('REQUEST.COMMIT',e,st);rethrow;
  }
 }
 bool _matchesFilter(RequestRow r){final status=_s(r,'status');switch(filter){case 'All':return true;case 'closed':return ['rejected','withdrawn'].contains(status);case 'refunds':return ['refund_processing','refund_completed','refund_failed'].contains(status);default:return status==filter;}}

 Future<void> _run(Future<void> Function() action)async{if(busy)return;setState(()=>busy=true);widget.onBusyChanged?.call(true);try{ConfinementLogger.info('REQUEST','Action started');await action();ConfinementLogger.success('REQUEST','Action completed');}catch(e,st){ConfinementLogger.error('REQUEST',e,st);if(mounted)await MomEaseErrorDialog.show(context,message:_error(e));}finally{if(mounted){setState(()=>busy=false);widget.onBusyChanged?.call(false);}}}
 Future<bool> _confirm(String title,String message,{String confirm='Confirm'})=>MomEaseConfirmationDialog.show(context,title:title,message:message,confirmText:confirm);
 Future<void> _pick()async=>_run(()async{final f=await FilePicker.pickFile(type:FileType.custom,allowedExtensions:['pdf','jpg','jpeg','png']);if(f==null)return;final size=await f.length();final ext=f.name.split('.').last.toLowerCase();if(size==null||size<1||size>10485760||!['pdf','jpg','jpeg','png'].contains(ext)||f.name.length>255){if(mounted)await MomEaseErrorDialog.show(context,message:'Choose a PDF, JPG or PNG file up to 10 MB.');return;}final data=await f.readAsBytes();final valid=ext=='pdf'?data.length>=5&&String.fromCharCodes(data.take(5))=='%PDF-':ext=='png'?data.length>=8&&data[0]==137&&data[1]==80&&data[2]==78&&data[3]==71:data.length>=3&&data[0]==255&&data[1]==216&&data[2]==255;if(!valid||data.length>10485760){if(mounted)await MomEaseErrorDialog.show(context,message:'File content does not match the selected format.');return;}if(mounted)setState((){fileName=f.name;extension=ext;bytes=data;});});
 Future<void> _chooseDate({bool delivery=false})async{
  final today=_today();final original=DateTime.parse(_s(booking!,'booking_start_date'));
  final first=delivery?today.subtract(const Duration(days:280)):type=='early'?today:(original.isBefore(today)?today:original.add(const Duration(days:1)));
  final last=delivery?today:type=='early'?original.subtract(const Duration(days:1)):today.add(const Duration(days:365));
  if(last.isBefore(first)){await MomEaseErrorDialog.show(context,message:'No eligible dates are available.');return;}
  final old=delivery?reportedDelivery:date;
  final d=await showDatePicker(context:context,initialDate:old!=null&&!old.isBefore(first)&&!old.isAfter(last)?old:first,firstDate:first,lastDate:last);
  if(d==null||!mounted)return;setState((){if(delivery){reportedDelivery=d;}else{date=d;}});
 }
 bool _allowed(String t){final original=DateTime.tryParse(_s(booking??{},'booking_start_date'));return booking?['status']=='confirmed'&&['paid','simulated_paid'].contains(booking?['payment_status'])&&original!=null&&(t!='early'||original.isAfter(_today()));}
 String? get _recommended{if(booking==null||!_allowed('late'))return null;final original=DateTime.parse(_s(booking!,'booking_start_date'));final delivered=DateTime.tryParse(_s(booking!,'actual_delivery_date'));final edd=DateTime.tryParse(_s(booking!,'edd'));if(!original.isAfter(_today()))return 'late';if(delivered!=null&&delivered.isBefore(original)&&!delivered.isAfter(_today()))return 'early';if(delivered==null&&edd!=null&&edd.isAfter(original))return 'late';return null;}
 Future<void> _submit()async{if(busy||!_ready)return;if(!(form.currentState?.validate()??false))return;if(reason==null||bytes==null||(type!='refund'&&date==null)){await MomEaseErrorDialog.show(context,message:'Choose a reason, requested date (if applicable) and supporting document.');return;}await _run(()async{if(!await _confirm('Submit request?','Send your request and document to the centre?',confirm:'Submit'))return;final id=await db.rpc('conf_request_begin',params:{'p_booking':widget.bookingId,'p_type':type,'p_reason':reason,'p_details':details.text.trim(),'p_date':type=='refund'?null:_date(date!),'p_delivery':type=='early'&&reportedDelivery!=null?_date(reportedDelivery!):null});final path='$id/proof.$extension';await db.storage.from(_bucket).uploadBinary(path,bytes!,fileOptions:FileOptions(contentType:extension=='pdf'?'application/pdf':extension=='png'?'image/png':'image/jpeg',upsert:false));await _commitRequest(id.toString(),'conf_request_submit',{'p_request':id,'p_path':path,'p_name':fileName},{'pending','approved','rejected','refund_processing','refund_completed','refund_failed'});if(!mounted)return;setState((){type=null;reason=null;date=null;reportedDelivery=null;bytes=null;fileName=null;details.clear();});await _afterSaved('Request submitted','Sent to the centre for review.');});}
 Future<void> _review(bool approve)async{final r=selected!;final refund=r['request_type']=='refund';final value=double.tryParse(amount.text.trim());if(notes.text.trim().length>500||(!approve&&notes.text.trim().length<3)||(approve&&refund&&(value==null||!value.isFinite||value<=0||value>(double.tryParse(_s(r,'paid_price'))??0)||!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(amount.text.trim())))){await MomEaseErrorDialog.show(context,message:'Enter valid review notes and, for approval, a valid refund amount.');return;}await _run(()async{if(!await _confirm(approve?'Approve request?':'Reject request?',approve?'The server will validate the booking and requested changes.':'The original booking will remain unchanged.'))return;final result=await db.rpc('conf_request_review',params:{'p_request':r['request_id'],'p_approve':approve,'p_notes':notes.text.trim(),'p_refund':approve&&refund?value:null});if(result=='refund_processing'){try{await db.functions.invoke('confinement-refund',body:{'request_id':r['request_id']});}finally{if(mounted)setState(()=>selected=null);_reload();}}if(!mounted)return;await MomEaseSuccessDialog.show(context,message:'Review saved.\nCheck the request status for the final result.');setState(()=>selected=null);_reload();});}
 Future<void> _view(RequestRow r)async=>_run(()async{final path=_s(r,'document_path');if(path.isEmpty)throw StateError('missing document');final url=await db.storage.from(_bucket).createSignedUrl(path,60);if(!await launchUrl(Uri.parse(url),mode:LaunchMode.externalApplication))throw StateError('preview unavailable');});
 Widget _card(List<Widget> children)=>ConfUI.card(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:children));
 static const _pink=Color(0xFFD91C78),_navy=Color(0xFF17214A),_muted=Color(0xFF77758B),_blush=Color(0xFFFCEEF6);
 bool get _ready {
  final t=type;
  if(busy||t==null||!_allowed(t)||reason==null||!_choices.any((e)=>e.key==reason)||bytes==null||bytes!.isEmpty||bytes!.length>10485760||details.text.length>500)return false;
  if(reason=='other'&&details.text.trim().length<3)return false;
  if(t!='refund'&&!_validDate)return false;
  if(t=='early'){
   final d=reportedDelivery;
   if(reason=='early_delivery'&&d==null)return false;
   if(d!=null&&(d.isAfter(_today())||d.isBefore(_today().subtract(const Duration(days:280)))||date==null||d.isAfter(date!)))return false;
  }
  return true;
 }
 bool get _validDate{final original=DateTime.tryParse(_s(booking??{},'booking_start_date'));final d=date;if(original==null||d==null||d.isBefore(_today()))return false;return type=='early'?d.isBefore(original):type=='late'&&d.isAfter(original);}
 Widget _button(String text,VoidCallback f,{bool enabled=true})=>AppStyles.primaryActionButton(label:text,onPressed:busy||!enabled?null:f,isLoading:false);
 Widget _gap([double h=12])=>SizedBox(height:h);
 Widget _heading(String text)=>Text(text,style:AppStyles.sectionTitle);
 Widget _mutedText(String text)=>Text(text,style:const TextStyle(color:_muted,fontSize:13,height:1.4));
 Widget _line(String label,String value)=>Padding(padding:const EdgeInsets.symmetric(vertical:5),child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(child:_mutedText(label)),const SizedBox(width:12),Expanded(child:Text(value,textAlign:TextAlign.end,style:const TextStyle(color:_navy,fontWeight:FontWeight.w600,fontSize:13)))]));
 Widget _status(String value)=>ConfUI.pill(value=='pending'?'Pending Review':_label(value),color:['approved','confirmed','refund_completed'].contains(value)?const Color(0xFF087D74):value=='pending'||value=='refund_processing'?const Color(0xFF9B650F):['rejected','refund_failed','cancelled'].contains(value)?const Color(0xFFB53950):_muted);
 Widget _outline(String text,IconData icon,VoidCallback f,{bool danger=false})=>OutlinedButton.icon(style:OutlinedButton.styleFrom(foregroundColor:danger?const Color(0xFFB53950):_pink,side:BorderSide(color:danger?const Color(0xFFE8B6C2):const Color(0xFFE7B8D1)),padding:const EdgeInsets.symmetric(horizontal:12,vertical:13),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(13))),onPressed:busy?null:f,icon:Icon(icon,size:19),label:Text(text,textAlign:TextAlign.center));
 Widget _summary()=>_card([Row(crossAxisAlignment:CrossAxisAlignment.start,children:[const Icon(Icons.calendar_month_outlined,color:_pink),const SizedBox(width:10),Expanded(child:Text(_s(booking!,'booked_package_name'),style:AppStyles.sectionTitle)),const SizedBox(width:6),Flexible(child:Align(alignment:Alignment.topRight,child:_status(_s(booking!,'status'))))]),_gap(),_stay('Current stay',booking!['booking_start_date'],booking!['booking_end_date']),_gap(),ConfUI.paymentSummary(_money(booking!['booked_price']),booking!['payment_status'],bookingStatus:booking!['status']),const Divider(),_line('Expected delivery date',_pretty(booking!['edd'])),_mutedText(booking!['edd_confirmed']==true?'Doctor-confirmed · My Pink Book':booking!['edd']!=null?'Estimated · Pregnancy profile':'Not yet recorded'),if(booking!['actual_delivery_date']!=null)_line(booking!['actual_delivery_verified_at']!=null?'Delivery date (centre reviewed)':'Reported delivery date',_pretty(booking!['actual_delivery_date']))]);
 Widget _stay(String label,Object? start,Object? end)=>Container(padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:_blush,borderRadius:BorderRadius.circular(12)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[_mutedText(label),ConfUI.stayDuration(start,end),_gap(5),Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[_mutedText('Check-in'),Text(_pretty(start),style:const TextStyle(color:_navy,fontWeight:FontWeight.w700))])),const SizedBox(width:8),const Icon(Icons.arrow_forward_rounded,color:_pink,size:18),const SizedBox(width:8),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.end,children:[_mutedText('Check-out'),Text(_pretty(end),textAlign:TextAlign.end,style:const TextStyle(color:_navy,fontWeight:FontWeight.w700))]))]) ]));
 IconData _typeIcon(String t)=>t=='early'?Icons.event_available_outlined:t=='late'?Icons.update:Icons.account_balance_wallet_outlined;
 String _typeHint(String t)=>t=='early'?'Move your stay to an earlier date.':t=='late'?'Move your stay to a later date.':'Request cancellation and refund review.';
 void _start(String t){setState((){type=t;reason=null;date=null;reportedDelivery=t=='early'?DateTime.tryParse(_s(booking!,'actual_delivery_date')):null;details.clear();bytes=null;fileName=null;extension=null;});}
 Widget _action(String t)=>Padding(padding:const EdgeInsets.only(bottom:10),child:InkWell(borderRadius:BorderRadius.circular(15),onTap:busy?null:()=>_start(t),child:ConfUI.card(padding:const EdgeInsets.all(14),child:Row(children:[Container(padding:const EdgeInsets.all(11),decoration:BoxDecoration(color:_blush,borderRadius:BorderRadius.circular(12)),child:Icon(_typeIcon(t),color:_pink)),const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[if(_recommended==t)const Text('Recommended',style:TextStyle(color:_pink,fontSize:11,fontWeight:FontWeight.w700)),Text(_types[t]!,style:const TextStyle(color:_navy,fontWeight:FontWeight.w700)),_gap(4),_mutedText(_typeHint(t))])),const Icon(Icons.chevron_right_rounded,color:_pink)]))));
 Iterable<MapEntry<String,String>> get _choices=>_reasons.entries.where((e)=>type=='early'?['early_delivery','medical','other'].contains(e.key):type=='late'?['delayed_delivery','hospitalisation','medical','other'].contains(e.key):['loss','medical','hospitalisation','other'].contains(e.key));

 Widget _form()=>Form(key:form,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
  _heading('Request details'),_gap(),_card([
  Text('Reason *',style:AppStyles.inputLabel),_gap(7),_confinementDropdown(placeholder:'Select reason',value:reason,options:Map<String,String>.fromEntries(_choices),enabled:!busy,onChanged:(v)=>setState(()=>reason=v)),_gap(),
  if(type=='early')...[Text('Actual delivery date${reason=='early_delivery'?' *':' (optional)'}',style:AppStyles.inputLabel),_gap(7),_outline(reportedDelivery==null?'Select delivery date':_pretty(_date(reportedDelivery!)),Icons.event_outlined,()=>_chooseDate(delivery:true)),_mutedText('Patient-reported. The centre will review your supporting document.'),if(reason!='early_delivery'&&reportedDelivery!=null)TextButton(onPressed:busy?null:()=>setState(()=>reportedDelivery=null),child:const Text('Clear optional date')),_gap()],
  if(type!='refund')...[Text('Requested check-in date *',style:AppStyles.inputLabel),_gap(7),_outline(date==null?'Select date':_pretty(_date(date!)),Icons.calendar_month_outlined,()=>_chooseDate()),if(date!=null)...[_gap(8),_stay('Requested stay',_date(date!),_date(date!.add(Duration(days:DateTime.parse(_s(booking!,'booking_end_date')).difference(DateTime.parse(_s(booking!,'booking_start_date'))).inDays))))],_gap()],
  Text('Additional details${reason=='other'?' *':' (optional)'}',style:AppStyles.inputLabel),_gap(7),TextFormField(controller:details,enabled:!busy,maxLength:500,maxLines:3,onChanged:(_)=>setState((){}),decoration:ConfUI.field('',hint:'Add extra details for the centre...').copyWith(labelText:null,fillColor:const Color(0xFFF5F4F7)),validator:(v)=>reason=='other'&&(v??'').trim().length<3?'Enter a short explanation':null),
  const Divider(),Text('Supporting document *',style:AppStyles.inputLabel),_gap(8),if(fileName==null)_outline('Upload supporting document',Icons.upload_file,_pick)else Row(children:[const Icon(Icons.insert_drive_file_outlined,color:_pink),const SizedBox(width:8),Expanded(child:Text(fileName!,style:const TextStyle(color:_navy),maxLines:2,overflow:TextOverflow.ellipsis)),IconButton(tooltip:'Remove document',onPressed:busy?null:()=>setState((){fileName=null;bytes=null;extension=null;}),icon:const Icon(Icons.close_rounded,color:_muted))]),_gap(5),_mutedText('PDF, JPG, PNG · Maximum 10 MB'),if(fileName!=null)_mutedText('Document selected. The centre can view it after submission.')]),_gap(),if(!_ready&&!busy)_mutedText(reason=='early_delivery'&&reportedDelivery==null?'Select the actual delivery date to continue.':type=='early'&&reportedDelivery!=null&&date!=null&&reportedDelivery!.isAfter(date!)?'Check-in must be on or after delivery.':'Complete all required fields to submit.'),_gap(8),_button('Submit',_submit,enabled:_ready),TextButton(onPressed:busy?null:()=>setState(()=>type=null),child:const Text('Back to booking',style:TextStyle(color:_pink))) ]));
 Widget _recommendation()=>Container(padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:_blush,borderRadius:BorderRadius.circular(12)),child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[const Icon(Icons.info_outline,color:_pink),const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(_recommended=='early'?'Earlier check-in available to request':!DateTime.parse(_s(booking!,'booking_start_date')).isAfter(_today())?'Check-in date reached':'Review your scheduled stay',style:const TextStyle(color:_navy,fontWeight:FontWeight.w700)),_gap(5),_mutedText(_recommended=='early'?'Your reported delivery date is before your scheduled stay.':!DateTime.parse(_s(booking!,'booking_start_date')).isAfter(_today())?'You may request a later date if you have not checked in.':'Your expected delivery date is after your scheduled check-in.')]))]));
 Widget _banner(String t)=>Container(padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:_blush,borderRadius:BorderRadius.circular(16)),child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Icon(_typeIcon(t),size:30,color:_pink),const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('${_types[t]} Request',style:const TextStyle(color:_navy,fontSize:20,fontWeight:FontWeight.w800)),_gap(6),_mutedText(_typeHint(t))]))]));
 Future<void> _withdraw(RequestRow r)async=>_run(()async{if(!await _confirm('Withdraw request?','Your booking will remain unchanged.',confirm:'Withdraw'))return;await _commitRequest(_s(r,'request_id'),'conf_request_withdraw',{'p_request':r['request_id']},{'withdrawn'});if(!mounted)return;setState((){selected=null;type=null;});await _afterSaved('Request withdrawn','Your booking is unchanged.');});
 Widget _requestCard(RequestRow r,{bool current=false})=>_card([Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Icon(_typeIcon(_s(r,'request_type')),color:_pink),const SizedBox(width:8),Expanded(child:Text(_types[r['request_type']]??'Booking Request',style:AppStyles.sectionTitle)),const SizedBox(width:6),Flexible(child:Align(alignment:Alignment.topRight,child:_status(_s(r,'status'))))]),_gap(8),if(widget.provider)...[Text('${_s(r,'customer_name')} · ${_s(r,'package_name')}',style:const TextStyle(color:_navy,fontWeight:FontWeight.w600)),_gap(8)],_stay('Original stay',r['original_start'],r['original_end']),if(r['requested_start']!=null)...[_gap(8),_stay('Requested stay',r['requested_start'],r['requested_end'])],if(widget.provider&&r['paid_price']!=null)...[_gap(8),ConfUI.paymentSummary(_money(r['paid_price']),r['booking_payment_status'],bookingStatus:r['booking_status'])],if(widget.provider)...[_gap(8),_mutedText('Submitted: ${_prettyCreated(r['created_at'])}')],if(current)...[_gap(8),_mutedText('Your booking remains unchanged until approval.')],_gap(12),_outline('View Request',Icons.visibility_outlined,()=>setState((){selected=r;_prepareReview(r);})),if(!widget.provider&&r['status']=='pending')...[_gap(7),_outline('Withdraw Request',Icons.close_rounded,()=>_withdraw(r),danger:true)]]);
 Widget _detail(RequestRow r)=>_card([Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(child:_heading(_types[r['request_type']]??'Booking Request')),Flexible(child:Align(alignment:Alignment.topRight,child:_status(_s(r,'status'))))]),if(widget.provider)...[_gap(6),Text('${_s(r,'customer_name')} · ${_s(r,'package_name')}')],_gap(),_stay('Original stay',r['original_start'],r['original_end']),if(r['requested_start']!=null)...[_gap(8),_stay('Requested stay',r['requested_start'],r['requested_end'])],if(widget.provider&&r['paid_price']!=null)...[_gap(),ConfUI.paymentSummary(_money(r['paid_price']),r['booking_payment_status'],bookingStatus:r['booking_status'])],_gap(),_line('Reason',_reasons[r['reason']]??'Not recorded'),if(r['reported_delivery_date']!=null)_line('Reported delivery date',_pretty(r['reported_delivery_date'])),if(_s(r,'details').isNotEmpty)...[_gap(6),_heading('Additional details'),_mutedText(_s(r,'details'))],const Divider(),if(r['document_path']!=null)...[_heading('Supporting document'),_gap(8),Row(children:[const Icon(Icons.description_outlined,color:_pink),const SizedBox(width:8),Expanded(child:Text(_s(r,'document_name'),style:const TextStyle(color:_navy),maxLines:3,overflow:TextOverflow.ellipsis))]),_gap(8),_outline('View Document',Icons.visibility_outlined,()=>_view(r))],if(r['review_notes']!=null)...[_gap(),_heading('Review notes'),_mutedText(_s(r,'review_notes'))],if(r['refund_amount']!=null)_line('Approved refund',_money(r['refund_amount'])),
if(widget.provider&&r['status']=='pending')...[if(r['request_type']=='refund')_line('Original payment',_money(r['paid_price'])),if(r['request_type']=='refund')TextField(controller:amount,enabled:!busy,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:ConfUI.field('Refund amount (RM)')),TextField(controller:notes,enabled:!busy,maxLength:500,maxLines:3,decoration:ConfUI.field('Review notes')), _button('Approve',()=>_review(true)),_outline('Reject',Icons.close_rounded,()=>_review(false),danger:true)],if(widget.provider&&r['status']=='refund_processing')_button('Verify / retry refund',()=>_run(()async{await db.functions.invoke('confinement-refund',body:{'request_id':r['request_id']});if(mounted)setState(()=>selected=null);_reload();})),if(!widget.provider&&r['status']=='pending')...[_gap(),_outline('Withdraw Request',Icons.close_rounded,()=>_withdraw(r),danger:true)],_gap(8),TextButton(onPressed:busy?null:()=>setState((){selected=null;type=null;}),child:Text(widget.provider?'Back to requests':'Back to booking',style:const TextStyle(color:_pink)))]);
 @override Widget build(BuildContext context)=>PopScope(canPop:!busy,child:Scaffold(backgroundColor:Colors.white,appBar:widget.embedded?null:AppBar(centerTitle:true,leading:IconButton(icon:const Icon(Icons.arrow_back_ios_new_rounded,size:22),onPressed:busy?null:(){if(selected!=null||type!=null){setState((){selected=null;type=null;});}else{Navigator.maybePop(context);}}),title:Text(widget.provider?(selected==null?'Booking Requests':'Request Details'):selected!=null?'Request Details':type!=null?'${_types[type]} Request':'Manage Booking',style:AppStyles.sectionTitle.copyWith(fontSize:18),maxLines:1,overflow:TextOverflow.ellipsis),foregroundColor:_navy,backgroundColor:Colors.white,surfaceTintColor:Colors.transparent,elevation:0),body:SafeArea(child:FutureBuilder<List<RequestRow>>(future:future,builder:(context,s){if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator(color:_pink));if(s.hasError)return Center(child:TextButton(onPressed:_reload,child:const Text('Unable to load. Retry')));final rows=s.data!;final activeRows=rows.where((r)=>['pending','refund_processing','refund_failed'].contains(r['status'])).toList();final active=activeRows.isNotEmpty;final history=rows.where((r)=>widget.provider||!activeRows.contains(r)).where((r)=>_matchesFilter(r)&&(!widget.provider||('${_s(r,'customer_name')} ${_s(r,'package_name')}').toLowerCase().contains(query))).toList();if(widget.provider){final key=sort.startsWith('check')?'original_start':'created_at';history.sort((a,b)=>(sort=='oldest'||sort=='check_asc'?1:-1)*_s(a,key).compareTo(_s(b,key)));}return Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:720),child:ListView(padding:const EdgeInsets.all(16),children:[if(busy)const LinearProgressIndicator(color:_pink),if(type!=null&&!active&&selected==null&&!widget.provider)...[_banner(type!),_gap()],if(booking!=null)...[_summary(),_gap(18)],if(selected!=null)_detail(selected!)else if(type!=null&&!active&&_allowed(type!))_form()else ...[if(!widget.provider&&active)...[_heading('Current Request'),_gap(10),for(final r in activeRows)...[_requestCard(r,current:true),_gap(12)]],if(!widget.provider&&_allowed('late')&&!active)...[_heading('Manage your stay'),_gap(10),if(_recommended!=null)...[_recommendation(),_gap()],for(final e in _types.entries)if(_allowed(e.key))_action(e.key)],_gap(),_heading(widget.provider?'Booking Requests':'Request History'),_gap(10),if(widget.provider)...[TextField(controller:search,decoration:ConfUI.field('',hint:'Search customer or package').copyWith(labelText:null,hintText:'Search customer or package',hintStyle:const TextStyle(color:_muted,fontSize:13),prefixIcon:const Icon(Icons.search)),onChanged:(v)=>setState(()=>query=v.trim().toLowerCase())),_gap(8),Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(child:confinementFilterField(context,label:'Filter status',value:filter,options:const {'All':'All statuses','pending':'Pending','approved':'Approved','closed':'Closed','refunds':'Refunds'},enabled:!busy,onChanged:(v)=>setState(()=>filter=v))),const SizedBox(width:8),Expanded(child:confinementFilterField(context,label:'Sort by date',value:sort,options:confinementSortOptions,enabled:!busy,onChanged:(v)=>setState(()=>sort=v)))]),Row(children:[Expanded(child:_mutedText('${history.length} requests found')),TextButton(onPressed:busy?null:()=>setState((){filter='All';sort='latest';query='';search.clear();}),child:const Text('Reset'))]),_gap()],if(history.isEmpty)_mutedText('No requests to display.'),for(final r in history)...[_requestCard(r),_gap(10)]]])));}))));
}
