import 'booking_requests_screen.dart';
import 'confinement_ui.dart';
import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../controllers/pregnant_confinement_controller.dart';
import '../../models/confinement_models.dart';
import '../../widgets/confirmation_dialog.dart';
import '../../widgets/error_dialog.dart';
import '../../widgets/snackbar.dart';

const _navy = Color(0xFF17214A);
const _pink = Color(0xFFD91C78);
const _muted = Color(0xFF77758B);
const _lavender = Color(0xFFE9DFF7);
const _blush = Color(0xFFFFF7FB);
typedef _Row = Map<String, dynamic>;
String _value(_Row row, String key, [String fallback = '']) => (row[key] ?? fallback).toString();
String _money(num value) { final parts=value.toStringAsFixed(2).split('.'); return 'RM ${parts[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'),(m)=>',')}.${parts[1]}'; }
String _date(DateTime d) => PregnantConfinementController.date(d);
DateTime _today() { final d = DateTime.now().toUtc().add(const Duration(hours: 8)); return DateTime(d.year,d.month,d.day); }
List<ConfinementPackage> _packages(_Row c) => ((c['packages'] as List?) ?? []).map((p)=>ConfinementPackage.fromJson(Map<String,dynamic>.from(p as Map))).toList();
String _label(String s) => s.split('_').map((w)=>w.isEmpty?w:'${w[0].toUpperCase()}${w.substring(1)}').join(' ');
AppBar _header(String title, {List<Widget>? actions}) => AppBar(backgroundColor:Colors.white, surfaceTintColor:Colors.transparent, elevation:0, centerTitle:true, leading:Builder(builder:(context)=>IconButton(icon:const Icon(Icons.arrow_back_ios_new_rounded,size:22,color:_navy),onPressed:()=>Navigator.maybePop(context))), title:Text(title,style:const TextStyle(color:_navy,fontSize:18,fontWeight:FontWeight.w800)),actions:actions);
Widget _section(String text) => Padding(padding:const EdgeInsets.only(top:16,bottom:8),child:Text(text,style:const TextStyle(color:_navy,fontSize:16,fontWeight:FontWeight.w800)));
Widget _card(Widget child) => Container(padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:_blush,borderRadius:BorderRadius.circular(14),border:Border.all(color:const Color(0xFFF1E4ED))),child:child);
Widget _photo(_Row c,{double height=180}) { final url=Uri.tryParse(_value(c,'cover_url')); Widget placeholder=Container(color:const Color(0xFFF2EAF6),alignment:Alignment.center,child:const Column(mainAxisAlignment:MainAxisAlignment.center,children:[Icon(Icons.bed_outlined,size:40,color:Color(0xFF9272B9)),SizedBox(height:6),Text('Photo not available',style:TextStyle(color:_muted,fontSize:12))]));return ClipRRect(borderRadius:BorderRadius.circular(14),child:SizedBox(width:double.infinity,height:height,child:url!=null&&url.scheme=='https'&&url.host.isNotEmpty?Image.network(url.toString(),fit:BoxFit.cover,errorBuilder:(_,_,_)=>placeholder):placeholder)); }
Widget _gallery(_Row row) => _PhotoGallery(row:row);
class _PhotoGallery extends StatefulWidget {
  const _PhotoGallery({required this.row});
  final _Row row;
  @override State<_PhotoGallery> createState()=>_PhotoGalleryState();
}
class _PhotoGalleryState extends State<_PhotoGallery> {
  int _index=0;
  @override Widget build(BuildContext context) {
    final urls=<String>{_value(widget.row,'cover_url'),...((widget.row['gallery_urls'] as List?)??[]).whereType<String>()}.where((v)=>v.startsWith('https://')).toList();
    if(urls.length<=1) return _photo(urls.isEmpty?widget.row:{'cover_url':urls.first},height:220);
    return SizedBox(height:220,child:Stack(children:[
      PageView(onPageChanged:(i)=>setState(()=>_index=i),children:[for(final url in urls) _photo({'cover_url':url},height:220)]),
      Positioned(bottom:10,left:0,right:0,child:Row(mainAxisAlignment:MainAxisAlignment.center,children:[for(var i=0;i<urls.length;i++) Container(width:7,height:7,margin:const EdgeInsets.symmetric(horizontal:3),decoration:BoxDecoration(shape:BoxShape.circle,color:i==_index?Colors.white:Colors.white54))]))
    ]));
  }
}
Widget _about(String value) => Container(width:double.infinity,padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:const Color(0xFFF9F6E9),borderRadius:BorderRadius.circular(12)),child:Text(value.trim().isEmpty?'Information not provided.':value,style:const TextStyle(color:_navy,height:1.5,fontSize:13)));
String _displayName(String name) => name.replaceAll(RegExp(r'\s*\(d[e]mo\)\s*',caseSensitive:false),' ').trim();
List<String> _tags(_Row c,List<ConfinementPackage> p) { final tags=((c['premium_services'] as List?)??[]).whereType<String>().where((x)=>x.trim().isNotEmpty).toList(); return tags.isNotEmpty?tags.take(2).toList():_services(p).take(2).toList(); }
Widget _button(String title,VoidCallback? action) => FilledButton(style:FilledButton.styleFrom(backgroundColor:_pink,foregroundColor:Colors.white,minimumSize:const Size(double.infinity,48),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(13))),onPressed:action,child:Text(title));
Widget _error(VoidCallback retry) => Center(child:Column(mainAxisSize:MainAxisSize.min,children:[const Text('Unable to load information.',style:TextStyle(color:_muted)),TextButton(onPressed:retry,child:const Text('Try again'))]));
Future<void> _report(BuildContext c,String message) => MomEaseErrorDialog.show(c,message:message);
String _reservationError(Object e) {
  if(e is PostgrestException) {
    if(e.message=='You already have an active confinement booking')return 'You already have an active confinement booking. Manage your existing booking first.';
    const messages={'Fully booked for selected dates','Package unavailable','Selected dates unavailable','Active pregnancy profile and start date required','You already have a reservation for these dates','Package price must have at most two decimal places'};
    if(messages.contains(e.message)) return '${e.message}. Please check your booking or choose another date.';
  }
  return 'Unable to reserve these dates. Check availability and try again.';
}
String _paymentError(Object e) {
  if(e is FunctionException && e.details is Map) {
    final value=(e.details as Map)['error']?.toString();
    const allowed={
      'Approve payment in PayPal, then verify again.',
      'Open PayPal checkout first',
      'Reservation expired.',
      'Payment verification pending. Contact support. Do not pay again.',
      'Reservation expired or payment is being verified',
      'Use Verify Payment for this order.',
      'PayPal Sandbox is not configured.',
      'Payment verification pending. Do not pay again.',
    };
    if(value!=null&&allowed.contains(value))return value;
  }
  return 'Unable to complete this request. Verify the same booking after approving PayPal. Do not pay again if payment is processing.';
}
String _holdLabel(_Row row) {
  final date=DateTime.tryParse(_value(row,'hold_expires_at'))?.toUtc().add(const Duration(hours:8));
  if(date==null)return 'Payment reservation expires after 15 minutes.';
  return 'Pay before ${_date(date)} ${date.hour.toString().padLeft(2,'0')}:${date.minute.toString().padLeft(2,'0')} MYT';
}
List<String> _services(List<ConfinementPackage> packages) => packages.expand((p)=>p.services.split(RegExp(r'[,;\n]'))).map((x)=>x.trim()).where((x)=>x.isNotEmpty).toSet().toList();
IconData _serviceIcon(String service) {
  final t=service.toLowerCase();
  bool has(List<String> words)=>words.any((word)=>t.contains(word));
  if(has(['laundry','washing'])) return Icons.local_laundry_service_outlined;
  if(has(['housekeeping','cleaning','hygiene'])) return Icons.cleaning_services_outlined;
  if(has(['lactation','breastfeeding','feeding guidance'])) return Icons.favorite_border;
  if(has(['meal','nutrition','food','diet','chef'])) return Icons.restaurant;
  if(has(['nursery','newborn','baby','infant'])) return Icons.child_care;
  if(has(['doctor','medical','nurse','check-up','monitoring'])) return Icons.medical_services_outlined;
  if(has(['yoga','exercise','fitness'])) return Icons.self_improvement;
  if(has(['herbal','bath','massage','relaxation','wellness'])) return Icons.spa_outlined;
  if(has(['suite','room','accommodation','stay'])) return Icons.bed_outlined;
  if(has(['recovery','maternal','postnatal','mother'])) return Icons.health_and_safety_outlined;
  if(has(['education','class','workshop'])) return Icons.school_outlined;
  return Icons.volunteer_activism_outlined;
}
String _serviceLabel(String value) { final t=value.trim(); return t.isEmpty?t:'${t[0].toUpperCase()}${t.substring(1)}'; }
Widget _servicesGrid(List<String> services) => LayoutBuilder(builder:(context,box)=>Wrap(spacing:8,runSpacing:8,children:[for(final service in services) SizedBox(width:(box.maxWidth-8)/2,child:Container(constraints:const BoxConstraints(minHeight:86),padding:const EdgeInsets.symmetric(horizontal:8,vertical:10),decoration:BoxDecoration(color:const Color(0xFFF3ECF6),borderRadius:BorderRadius.circular(13)),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[Container(width:36,height:36,decoration:const BoxDecoration(color:_lavender,shape:BoxShape.circle),child:Icon(_serviceIcon(service),color:const Color(0xFF8065A7),size:20)),const SizedBox(height:6),Text(_serviceLabel(service),textAlign:TextAlign.center,style:const TextStyle(color:_navy,fontSize:12,fontWeight:FontWeight.w500))])))]));
Future<void> _openLocation(BuildContext context,String address) async {
  final uri=Uri.https('www.google.com','/maps/search/',{'api':'1','query':address});
  try { if(!await launchUrl(uri,mode:LaunchMode.externalApplication)&&context.mounted) await _report(context,'Unable to open map.'); }
  catch (_) { if(context.mounted) await _report(context,'Unable to open map.'); }
}
Widget _locationCard(BuildContext context,String address) {
  final valid=address.trim().isNotEmpty&&address!='Address unavailable';
  return _card(Row(children:[const Icon(Icons.location_on_outlined,color:_pink,size:25),const SizedBox(width:8),Expanded(child:Text(valid?address:'Address unavailable',style:const TextStyle(color:_navy,fontSize:12,height:1.45))),const SizedBox(width:8),OutlinedButton(style:OutlinedButton.styleFrom(foregroundColor:_pink,side:const BorderSide(color:Color(0xFFF1C7DE)),padding:const EdgeInsets.symmetric(horizontal:12,vertical:8),shape:const StadiumBorder()),onPressed:valid?()=>_openLocation(context,address):null,child:const Text('View Map',style:TextStyle(fontSize:11)))]));
}


class PregnantConfinementScreen extends StatefulWidget {
 const PregnantConfinementScreen({super.key,this.initialCentreId});
 final int? initialCentreId;
 @override State<PregnantConfinementScreen> createState()=>_BrowseState();
}
class _BrowseState extends State<PregnantConfinementScreen> {
 final _ctrl=PregnantConfinementController(); late Future<List<_Row>> _future;
 String _search=''; String _sort='All'; bool _opened=false;
 @override void initState(){super.initState();_future=_ctrl.centres();WidgetsBinding.instance.addPostFrameCallback((_) {if(mounted)_openInitial();});}
 Future<void> _openInitial() async {if(widget.initialCentreId==null||_opened)return;try{final rows=await _future;if(!mounted)return;final matches=rows.where((c)=>_value(c,'centre_id')==widget.initialCentreId.toString());if(matches.isNotEmpty){_opened=true;await _open(matches.first);}else{_opened=true;await _report(context,'This centre is currently unavailable.');}}catch(_){}}
 Future<void> _open(_Row c) async {await Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>_CentreDetails(centre:c)));if(mounted)setState((){_future=_ctrl.centres();});}
 Future<void> _history() async {await Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>const PregnantConfinementBookingsScreen()));if(mounted)setState((){_future=_ctrl.centres();});}
 @override Widget build(BuildContext context)=>Scaffold(backgroundColor:Colors.white,appBar:_header('Confinement Centres'),body:Column(children:[Padding(padding:const EdgeInsets.fromLTRB(16,4,16,4),child:OutlinedButton.icon(onPressed:_history,icon:const Icon(Icons.receipt_long_outlined,color:_pink),label:const Text('My Bookings',style:TextStyle(color:_pink,fontWeight:FontWeight.w700)),style:OutlinedButton.styleFrom(minimumSize:const Size(double.infinity,44),side:const BorderSide(color:Color(0xFFE7B8D1)),shape:const StadiumBorder()))),Padding(padding:const EdgeInsets.fromLTRB(16,8,16,8),child:TextField(onChanged:(v)=>setState(()=>_search=v.trim().toLowerCase()),decoration:InputDecoration(hintText:'Search confinement centres',prefixIcon:const Icon(Icons.search,color:_muted),filled:true,fillColor:const Color(0xFFF5F0F6),border:OutlineInputBorder(borderRadius:BorderRadius.circular(22),borderSide:BorderSide.none)))),SingleChildScrollView(scrollDirection:Axis.horizontal,padding:const EdgeInsets.symmetric(horizontal:16),child:Row(children:['All','Lowest price','Highest price'].map((s)=>Padding(padding:const EdgeInsets.only(right:8),child:ChoiceChip(label:Text(s),selected:_sort==s,selectedColor:_lavender,onSelected:(_)=>setState(()=>_sort=s)))).toList())),Expanded(child:FutureBuilder<List<_Row>>(future:_future,builder:(context,s){if(s.connectionState!=ConnectionState.done&&!s.hasData)return const Center(child:CircularProgressIndicator(color:_pink));if(s.hasError)return _error(()=>setState((){_future=_ctrl.centres();}));final rows=s.data!.where((c)=>'${_value(c,'centre_name')} ${_value(c,'address')}'.toLowerCase().contains(_search)).toList();double minPrice(_Row c){final p=_packages(c);return p.isEmpty?double.infinity:p.first.price;}if(_sort!='All')rows.sort((a,b){final aa=minPrice(a),bb=minPrice(b);if(aa.isInfinite)return bb.isInfinite?0:1;if(bb.isInfinite)return -1;return _sort=='Lowest price'?aa.compareTo(bb):bb.compareTo(aa);});if(rows.isEmpty)return const Center(child:Text('No confinement centres found.',style:TextStyle(color:_muted)));return ListView.separated(padding:const EdgeInsets.all(16),itemCount:rows.length,separatorBuilder:(_,_)=>const SizedBox(height:14),itemBuilder:(context,i){final c=rows[i],p=_packages(c);return Material(color:_blush,borderRadius:BorderRadius.circular(15),child:InkWell(borderRadius:BorderRadius.circular(15),onTap:()=>_open(c),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[_photo(c),Padding(padding:const EdgeInsets.all(13),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(_value(c,'centre_name'),style:const TextStyle(color:_navy,fontWeight:FontWeight.w800,fontSize:17)),const SizedBox(height:5),Row(crossAxisAlignment:CrossAxisAlignment.start,children:[const Icon(Icons.location_on_outlined,color:_pink,size:16),const SizedBox(width:4),Expanded(child:Text(_value(c,'location_label').isEmpty?_value(c,'address'):_value(c,'location_label'),style:const TextStyle(color:_muted,fontSize:12)))]),const SizedBox(height:9),Wrap(spacing:6,runSpacing:5,children:_tags(c,p).map((v)=>Container(padding:const EdgeInsets.symmetric(horizontal:10,vertical:5),decoration:BoxDecoration(color:_lavender,borderRadius:BorderRadius.circular(20)),child:Text(v,style:const TextStyle(fontSize:11,color:_navy)))).toList()),Row(children:[Expanded(child:Text(p.isEmpty?'No available packages':'From ${_money(p.first.price)}',style:const TextStyle(color:_pink,fontWeight:FontWeight.w700))),FilledButton(style:FilledButton.styleFrom(backgroundColor:const Color(0xFF72536F)),onPressed:()=>_open(c),child:const Text('Details'))])]))])));});}))]));
}

class _CentreDetails extends StatelessWidget {
 const _CentreDetails({required this.centre}); final _Row centre;

 Future<void> _contact(BuildContext context) async {
   final number=_value(centre,'phone_number').replaceAll(RegExp(r'[^0-9+]'),'');
   if(!RegExp(r'^\+?\d{7,15}$').hasMatch(number)){await _report(context,'Centre phone number is unavailable.');return;}
   try{if(!await launchUrl(Uri(scheme:'tel',path:number),mode:LaunchMode.externalApplication)&&context.mounted)await _report(context,'Unable to open the phone app.');}catch(_){if(context.mounted)await _report(context,'Unable to open the phone app.');}
 }
 @override Widget build(BuildContext context){final packages=_packages(centre);final supplied=((centre['premium_services'] as List?)??[]).whereType<String>().toList();final services=supplied.isEmpty?_services(packages):supplied;return Scaffold(backgroundColor:Colors.white,appBar:_header('Centre Details'),body:ListView(padding:const EdgeInsets.all(16),children:[_gallery(centre),const SizedBox(height:12),Text(_value(centre,'centre_name'),style:const TextStyle(color:_navy,fontSize:22,fontWeight:FontWeight.w800)),const SizedBox(height:6),Row(children:[const Icon(Icons.location_on_outlined,color:_pink,size:17),const SizedBox(width:4),Expanded(child:Text(_value(centre,'address'),style:const TextStyle(color:_muted,fontSize:13)))]),_section('About Us'),Container(padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:const Color(0xFFF9F6E9),borderRadius:BorderRadius.circular(12)),child:Text(_value(centre,'description','Centre description not provided.').trim().isEmpty?'Centre description not provided.':_value(centre,'description'),style:const TextStyle(color:_navy,height:1.5))),if(services.isNotEmpty)...[_section('Premium Services'),_servicesGrid(services)],_section('Available Packages'),if(packages.isEmpty)_card(const Text('No available packages.')) else for(final p in packages)Padding(padding:const EdgeInsets.only(bottom:8),child:_card(ListTile(contentPadding:EdgeInsets.zero,leading:SizedBox(width:76,child:_photo({'cover_url':p.coverUrl},height:58)),title:Text(_displayName(p.name),style:const TextStyle(color:_navy,fontWeight:FontWeight.w700)),subtitle:Text('${p.shortDescription.isEmpty?'': '${p.shortDescription}\n'}${p.duration} days · ${_money(p.price)}'),trailing:const Icon(Icons.chevron_right,color:_pink),onTap:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>_PackageDetails(package:p,centre:centre)))))),_section('Location'),_locationCard(context,_value(centre,'address'))]),bottomNavigationBar:SafeArea(minimum:const EdgeInsets.fromLTRB(16,8,16,12),child:Row(children:[Expanded(child:OutlinedButton.icon(style:OutlinedButton.styleFrom(minimumSize:const Size(0,48),foregroundColor:const Color(0xFF8065A7)),onPressed:()=>_contact(context),icon:const Icon(Icons.phone_outlined,size:17),label:const Text('Contact'))),const SizedBox(width:10),Expanded(child:_button('Book Now',packages.isEmpty?null:()async{final p=await showModalBottomSheet<ConfinementPackage>(context:context,builder:(c)=>SafeArea(child:ListView(shrinkWrap:true,children:[const Padding(padding:EdgeInsets.all(16),child:Text('Choose a package',style:TextStyle(fontWeight:FontWeight.w800,fontSize:18))),for(final item in packages)ListTile(title:Text(item.name),subtitle:Text('${item.duration} days · ${_money(item.price)}'),onTap:()=>Navigator.pop(c,item))])));if(p!=null&&context.mounted)await Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>_PackageDetails(package:p,centre:centre)));}))])));}
}
class _PackageDetails extends StatefulWidget {
 const _PackageDetails({required this.package,required this.centre});final ConfinementPackage package;final _Row centre;
 @override State<_PackageDetails> createState()=>_PackageState();
}
class _PackageState extends State<_PackageDetails>{
 final _ctrl=PregnantConfinementController(); DateTime? _start;bool _busy=false;
 DateTime get _first=>widget.package.from.isAfter(_today())?widget.package.from:_today();
 DateTime get _last=>DateTime(widget.package.until.year,widget.package.until.month,widget.package.until.day-widget.package.duration+1);
 DateTime? get _end=>_start==null?null:DateTime(_start!.year,_start!.month,_start!.day+widget.package.duration-1);
 String _pretty(DateTime d) {
   const months=['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
   return '${d.day} ${months[d.month-1]} ${d.year}';
 }
 bool _hasActiveBooking(List<_Row> rows) => rows.any((r){
   final status=_value(r,'booking_status');
   if(['confirmed','checked_in','processing_payment'].contains(status))return true;
   final expiry=DateTime.tryParse(_value(r,'hold_expires_at'));
   return status=='pending_payment'&&expiry!=null&&expiry.isAfter(DateTime.now());
 });
 Future<void> _pick() async {
   if(_busy||_last.isBefore(_first))return;
   setState(()=>_busy=true);
   List<_Row> rows;
   try { rows=await _ctrl.bookings(); }
   catch (_) { if(mounted)await _report(context,'Unable to check your existing bookings. Please try again.'); return; }
   finally {if(mounted)setState(()=>_busy=false);}
   if(!mounted)return;
   final first=_first,last=_last;
   if(_hasActiveBooking(rows)){setState(()=>_start=null);await _report(context,'You already have an active confinement booking. Manage your existing booking first.');return;}
   bool allowed(DateTime d)=>true;
   DateTime initial=first;
   final previous=_start;
   if(previous!=null&&!previous.isBefore(first)&&!previous.isAfter(last)&&allowed(previous))initial=previous;
   final d=await showDatePicker(context:context,initialDate:initial,firstDate:first,lastDate:last,selectableDayPredicate:allowed,helpText:'SELECT CHECK-IN DATE');
   if(d!=null&&mounted)setState(()=>_start=d);
 }
 Widget _datePanel() {
   final valid=!_last.isBefore(_first);
   return _card(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     Row(children:[const Icon(Icons.calendar_month_outlined,color:_pink,size:19),const SizedBox(width:8),const Expanded(child:Text('Your stay',style:TextStyle(color:_navy,fontWeight:FontWeight.w800,fontSize:15))),Container(padding:const EdgeInsets.symmetric(horizontal:10,vertical:5),decoration:BoxDecoration(color:_lavender,borderRadius:BorderRadius.circular(20)),child:Text('${widget.package.duration} days',style:const TextStyle(color:Color(0xFF8065A7),fontWeight:FontWeight.w700)))]),
     const SizedBox(height:14),
     Material(color:Colors.white,borderRadius:BorderRadius.circular(12),child:InkWell(borderRadius:BorderRadius.circular(12),onTap:_busy||!valid?null:_pick,child:Padding(padding:const EdgeInsets.all(12),child:Row(children:[const Icon(Icons.event_available_outlined,color:_pink),const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('CHECK-IN',style:TextStyle(color:_muted,fontSize:10,fontWeight:FontWeight.w700)),const SizedBox(height:4),Text(_start==null?'Choose date':_pretty(_start!),style:const TextStyle(color:_pink,fontSize:19,fontWeight:FontWeight.w800))])),const Icon(Icons.chevron_right_rounded,color:_pink)])))),
     const SizedBox(height:10),
     Container(width:double.infinity,padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:_lavender,borderRadius:BorderRadius.circular(12)),child:Row(children:[const Icon(Icons.event_outlined,color:Color(0xFF8065A7)),const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('LAST DAY OF STAY',style:TextStyle(color:_muted,fontSize:10,fontWeight:FontWeight.w700)),const SizedBox(height:4),Text(_end==null?'Calculated automatically':_pretty(_end!),style:const TextStyle(color:_navy,fontSize:17,fontWeight:FontWeight.w800))]))])),
     const SizedBox(height:12),
     Text(valid?'Check-in window: ${_pretty(_first)} – ${_pretty(_last)}':'No valid check-in dates remaining.',style:const TextStyle(color:_muted,fontSize:12)),
     const SizedBox(height:5),const Text('Only one active confinement booking is allowed. Room availability is confirmed when you book.',style:TextStyle(color:_muted,fontSize:12)),
   ]));
 }
 Future<bool> _preview(DateTime start, DateTime end) async {
   final p=widget.package;
   return await showModalBottomSheet<bool>(
     context:context, isScrollControlled:true, backgroundColor:Colors.white,
     shape:const RoundedRectangleBorder(borderRadius:BorderRadius.vertical(top:Radius.circular(24))),
     builder:(sheet)=>SafeArea(child:SingleChildScrollView(padding:const EdgeInsets.all(20),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,mainAxisSize:MainAxisSize.min,children:[
       const Text('Booking Preview',textAlign:TextAlign.center,style:TextStyle(color:_navy,fontSize:20,fontWeight:FontWeight.w800)),
       const SizedBox(height:16),_photo({'cover_url':p.coverUrl},height:132),const SizedBox(height:12),
       Text(_displayName(p.name),style:const TextStyle(color:_navy,fontSize:18,fontWeight:FontWeight.w800)),
       Text(_value(widget.centre,'centre_name'),style:const TextStyle(color:_muted)),const SizedBox(height:12),
       _card(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
         const Text('CHECK-IN',style:TextStyle(color:_muted,fontSize:11,fontWeight:FontWeight.w700)),
         Text(_pretty(start),style:const TextStyle(color:_pink,fontSize:19,fontWeight:FontWeight.w800)),
         const SizedBox(height:12),const Text('LAST DAY OF STAY',style:TextStyle(color:_muted,fontSize:11,fontWeight:FontWeight.w700)),
         Text(_pretty(end),style:const TextStyle(color:_navy,fontSize:19,fontWeight:FontWeight.w800)),
         const SizedBox(height:6),Text('${p.duration} days',style:const TextStyle(color:_muted)),const Divider(),
         Row(children:[const Expanded(child:Text('Total amount',style:TextStyle(color:_navy,fontWeight:FontWeight.w700))),Text(_money(p.price),style:const TextStyle(color:_pink,fontSize:20,fontWeight:FontWeight.w800))]),
       ])),const SizedBox(height:12),
       const Text('You will be redirected to PayPal Sandbox. Your reservation is held for 15 minutes after confirmation.',style:TextStyle(color:_muted,fontSize:12)),
       const SizedBox(height:14),_button('Book Now',()=>Navigator.pop(sheet,true)),
       TextButton(onPressed:()=>Navigator.pop(sheet,false),child:const Text('Cancel')),
     ]))),
   )??false;
 }
 Future<void> _book() async {
   if(_busy||_start==null)return;
   final start=_start!, end=_end!;
   setState(()=>_busy=true);
   String? bookingId;
   try {
     if(!await _preview(start,end)||!mounted)return;
     bookingId=await _ctrl.create(widget.package.id,start);
     if(!mounted)return;
     try {
       final result=await _ctrl.paypal(bookingId,'create');
       if(!mounted)return;
       if(result['status']=='confirmed') {
         MomEaseSnackBar.showSuccess(context,message:'Payment verified. Booking confirmed.');
       } else {
         final link=Uri.tryParse(_value(result,'approve_url'));
         if(link==null||link.scheme!='https'||link.host!='www.sandbox.paypal.com'||link.userInfo.isNotEmpty)throw StateError('Invalid checkout link');
         if(!await launchUrl(link,mode:LaunchMode.externalApplication))throw StateError('Unable to open checkout');
       }
     } catch(e) {
       if(mounted)await _report(context,_paymentError(e));
     }
     if(!mounted)return;
     final id=bookingId;
     Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder:(_)=>PregnantConfinementBookingsScreen(initialBookingId:id)));
   } catch(e) {
     if(mounted){
       if(e is PostgrestException&&['You already have a reservation for these dates','You already have an active confinement booking'].contains(e.message))setState(()=>_start=null);
       await _report(context,_reservationError(e));
     }
   } finally {if(mounted)setState(()=>_busy=false);}
 }
 @override Widget build(BuildContext context){final p=widget.package;return Scaffold(backgroundColor:Colors.white,appBar:_header('Package Details'),body:ListView(padding:const EdgeInsets.all(16),children:[_gallery({'cover_url':p.coverUrl}),_section(_displayName(p.name)),Text(_value(widget.centre,'centre_name'),style:const TextStyle(color:_muted)),Text(_money(p.price),style:const TextStyle(color:_pink,fontSize:24,fontWeight:FontWeight.w800)),Text('${p.duration} days',style:const TextStyle(color:_muted)),_section('About this package'),_about(p.description),if(p.highlights.isNotEmpty)...[_section('Package Highlights'),_servicesGrid(p.highlights)],_section('Included Services'),if(_services([p]).isNotEmpty)_servicesGrid(_services([p])) else _card(const Text('Included services not specified.')),_section('Location'),_locationCard(context,_value(widget.centre,'address')),_section('Select check-in date'),_datePanel()]),bottomNavigationBar:SafeArea(minimum:const EdgeInsets.all(16),child:_button(_busy?'Reserving...':'Book Now',_busy||_start==null?null:_book)));}
}

class _BookingPackageDetails extends StatelessWidget {
  const _BookingPackageDetails({required this.booking});
  final _Row booking;
  @override Widget build(BuildContext context) {
    final raw=booking['package_details'];
    final p=raw is Map?Map<String,dynamic>.from(raw):<String,dynamic>{};
    final highlights=((p['highlights'] as List?)??[]).whereType<String>().toList();
    final services=_value(p,'included_services').split(RegExp(r'[,;\n]')).map((v)=>v.trim()).where((v)=>v.isNotEmpty).toList();
    return Scaffold(backgroundColor:Colors.white,appBar:_header('Package Details'),body:ListView(padding:const EdgeInsets.all(16),children:[
      _gallery(p),_section(_displayName(_value(booking,'package_name'))),Text(_value(booking,'centre_name'),style:const TextStyle(color:_muted)),
      const SizedBox(height:8),ConfUI.paymentSummary(_money((booking['price'] as num?)??0),booking['payment_status'],bookingStatus:booking['booking_status']),
      _section('Your Booking'),_card(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(_label(_value(booking,'booking_status')),style:const TextStyle(fontWeight:FontWeight.w700,color:_navy)),ConfUI.stayDuration(booking['start_date'],booking['end_date']),Text('${_value(booking,'start_date')} – ${_value(booking,'end_date')}'),if(_value(booking,'cancelled_reason').isNotEmpty)Text(_value(booking,'cancelled_reason'))])),
      _section('About This Package'),_about(_value(p,'description')),const SizedBox(height:5),const Text('Package information reflects the current listing. Your booked price and dates are retained above.',style:TextStyle(color:_muted,fontSize:11)),
      if(highlights.isNotEmpty)...[_section('Package Highlights'),_servicesGrid(highlights)],if(services.isNotEmpty)...[_section('Included Services'),_servicesGrid(services)],_section('Location'),_locationCard(context,_value(booking,'centre_address','Address unavailable')),
    ]));
  }
}

class PregnantConfinementBookingsScreen extends StatefulWidget{
 const PregnantConfinementBookingsScreen({super.key,this.initialBookingId});
 final String? initialBookingId;
 @override State<PregnantConfinementBookingsScreen> createState()=>_BookingsState();
}
class _BookingsState extends State<PregnantConfinementBookingsScreen> with WidgetsBindingObserver {
 final _ctrl=PregnantConfinementController();late Future<List<_Row>> _future;bool _busy=false;String _filter='Upcoming';Timer? _timer;
 Map<String,String> _requestStatus={};
 Set<String> _hasRequests={};
 Future<List<_Row>> _loadBookings() async {final bookings=await _ctrl.bookings();try{final raw=await Supabase.instance.client.from('confinement_booking_requests').select('booking_id,request_type,status');_hasRequests={for(final r in raw)if(r['status']!='draft')r['booking_id'].toString()};_requestStatus={for(final r in raw)if(['pending','refund_processing','refund_failed'].contains(r['status']))r['booking_id'].toString(): '${r['request_type']=='early'?'Early Check-in':r['request_type']=='late'?'Late Check-in':'Cancellation & Refund'} · ${r['status']=='pending'?'Pending Review':_label(r['status'].toString())}'};}catch(_){_requestStatus={};_hasRequests={};}return bookings;}

 @override void initState(){super.initState();WidgetsBinding.instance.addObserver(this);_future=_loadBookings();_timer=Timer.periodic(const Duration(seconds:30),(_){if(mounted&&!_busy&&ModalRoute.of(context)?.isCurrent==true&&WidgetsBinding.instance.lifecycleState==AppLifecycleState.resumed)_reload();});}
 @override void dispose(){_timer?.cancel();WidgetsBinding.instance.removeObserver(this);super.dispose();}
 @override void didChangeAppLifecycleState(AppLifecycleState state){if(state==AppLifecycleState.resumed&&mounted&&!_busy)_reload();}
 void _reload(){if(mounted)setState((){_future=_loadBookings();});}
 Future<void> _pay(_Row b,String action)async{if(_busy)return;setState(()=>_busy=true);try{final result=await _ctrl.paypal(_value(b,'booking_id'),action);if(!mounted)return;if(result['status']=='confirmed'){MomEaseSnackBar.showSuccess(context,message:'Payment verified. Booking confirmed.');}else if(action=='create'){final link=Uri.tryParse(_value(result,'approve_url'));if(link==null||link.scheme!='https'||link.host!='www.sandbox.paypal.com')throw StateError('Invalid checkout link');if(!await launchUrl(link,mode:LaunchMode.externalApplication))throw StateError('Unable to open checkout');if(mounted)MomEaseSnackBar.showInfo(context,message:'Approve payment in PayPal, return here, then tap Verify Payment.');}}catch(e){if(mounted)await _report(context,_paymentError(e));}finally{if(mounted){setState(()=>_busy=false);_reload();}}}
 Future<void> _cancel(_Row b)async{if(_busy)return;setState(()=>_busy=true);try{final ok=await MomEaseConfirmationDialog.show(context,title:'Cancel reservation?',message:'Your unpaid reservation will be released.',confirmText:'Cancel reservation',isDestructive:true);if(!ok||!mounted)return;await _ctrl.cancel(_value(b,'booking_id'));if(mounted)MomEaseSnackBar.showSuccess(context,message:'Reservation cancelled.');}catch(_){if(mounted)await _report(context,'Unable to cancel. If payment is processing, verify the booking instead.');}finally{if(mounted){setState(()=>_busy=false);_reload();}}}
 @override Widget build(BuildContext context)=>Scaffold(backgroundColor:Colors.white,appBar:_header('Confinement Bookings'),body:Column(children:[SingleChildScrollView(scrollDirection:Axis.horizontal,padding:const EdgeInsets.symmetric(horizontal:16),child:Row(children:['Upcoming','History','All'].map((s)=>Padding(padding:const EdgeInsets.only(right:8),child:ChoiceChip(showCheckmark:false,shape:const StadiumBorder(),label:Text(s),selected:_filter==s,selectedColor:const Color(0xFFF5D5E8),labelStyle:TextStyle(color:_filter==s?_pink:_muted,fontWeight:_filter==s?FontWeight.w700:FontWeight.w500),onSelected:(_)=>setState(()=>_filter=s)))).toList())),if(_busy)const LinearProgressIndicator(color:_pink),Expanded(child:FutureBuilder<List<_Row>>(future:_future,builder:(context,s){if(s.connectionState!=ConnectionState.done&&!s.hasData)return const Center(child:CircularProgressIndicator(color:_pink));if(s.hasError)return _error(_reload);final rows=s.data!.where((b){final upcoming=['pending_payment','processing_payment','confirmed','checked_in'].contains(b['booking_status']);return _filter=='All'||(_filter=='Upcoming'?upcoming:!upcoming);}).toList();if(widget.initialBookingId!=null){final index=rows.indexWhere((b)=>b['booking_id']==widget.initialBookingId);if(index>0)rows.insert(0,rows.removeAt(index));}if(rows.isEmpty)return const Center(child:Text('No booking records.',style:TextStyle(color:_muted)));return ListView.separated(padding:const EdgeInsets.all(16),itemCount:rows.length,separatorBuilder:(_,_)=>const SizedBox(height:12),itemBuilder:(context,i){final b=rows[i],status=_value(b,'booking_status');final pending=status=='pending_payment',processing=status=='processing_payment';return InkWell(borderRadius:BorderRadius.circular(14),onTap:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>_BookingPackageDetails(booking:b))),child:_card(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(children:[const Icon(Icons.calendar_month_outlined,color:_pink),const SizedBox(width:8),Expanded(child:Text(_value(b,'centre_name'),style:const TextStyle(color:_navy,fontSize:15,fontWeight:FontWeight.w800))),Flexible(child:Container(padding:const EdgeInsets.symmetric(horizontal:8,vertical:5),decoration:BoxDecoration(color:status=='confirmed'?const Color(0xFFD8F5F0):['payment_failed','cancelled'].contains(status)?const Color(0xFFFCE0E7):_lavender,borderRadius:BorderRadius.circular(14)),child:Text(_label(status),style:TextStyle(color:status=='confirmed'?const Color(0xFF117A72):['payment_failed','cancelled'].contains(status)?const Color(0xFFB53950):_navy,fontSize:11))))]),const SizedBox(height:10),InkWell(onTap:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>_BookingPackageDetails(booking:b))),borderRadius:BorderRadius.circular(10),child:Row(children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(_displayName(_value(b,'package_name')),style:const TextStyle(fontWeight:FontWeight.w700,color:_navy)),ConfUI.stayDuration(b['start_date'],b['end_date']),Text('${_value(b,'start_date')} – ${_value(b,'end_date')}',style:const TextStyle(color:_muted))])),const Icon(Icons.chevron_right_rounded,color:_navy)])),const SizedBox(height:10),ConfUI.paymentSummary(_money(b['price'] as num),b['payment_status'],bookingStatus:status),if(_value(b,'cancelled_reason').isNotEmpty)Text('Cancellation: ${_value(b,'cancelled_reason')}'),if(_requestStatus.containsKey(_value(b,'booking_id'))) ...[const SizedBox(height:10),Text(_requestStatus[_value(b,'booking_id')]!,style:const TextStyle(color:_pink,fontWeight:FontWeight.w700))],if(status=='confirmed'||(status=='cancelled'&&_hasRequests.contains(_value(b,'booking_id'))))... [const SizedBox(height:8),_button(_requestStatus.containsKey(_value(b,'booking_id'))?'View / Manage Request':'Manage Booking',_busy?null:() async {await Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>BookingRequestsScreen(bookingId:_value(b,'booking_id'))));if(mounted)_reload();})],if(pending||processing)...[const Divider(),if(pending)...[Text(_holdLabel(b),style:const TextStyle(color:_muted,fontSize:12)),const Text('PayPal Sandbox · Test payment only',style:TextStyle(color:_muted,fontSize:12)),const SizedBox(height:6),_button('Pay with PayPal',_busy?null:()=>_pay(b,'create'))],OutlinedButton(onPressed:_busy?null:()=>_pay(b,'capture'),child:const Text('Verify Payment')),if(pending)TextButton(onPressed:_busy?null:()=>_cancel(b),child:const Text('Cancel unpaid reservation')),if(processing)const Text('Payment verification pending. Do not pay again.',style:TextStyle(color:_muted,fontSize:12))]])));});}))]));
}
