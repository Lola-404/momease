import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../controllers/confinement_controller.dart';
import '../../controllers/confinement_logger.dart';
import '../../models/confinement_models.dart';
import '../../widgets/confirmation_dialog.dart';
import '../../widgets/error_dialog.dart';
import '../../widgets/success_dialog.dart';
import 'booking_requests_screen.dart';
import 'confinement_ui.dart';

class ConfinementBookingsScreen extends StatefulWidget {
  const ConfinementBookingsScreen({super.key,this.openRequests=false,this.requestId});
  final bool openRequests;
  final String? requestId;
  @override State<ConfinementBookingsScreen> createState()=>_ConfinementBookingsScreenState();
}
class _ConfinementBookingsScreenState extends State<ConfinementBookingsScreen>{
  final ctrl=ConfinementController();
  final db=Supabase.instance.client;
  final search=TextEditingController();
  late Future<List<ConfinementBooking>> future;
  final activeRequests=<String,Map<String,dynamic>>{};
  String filter='all',sort='latest',query='';
  bool requests=false,busy=false,requestBusy=false;
  String? requestId;
  int revision=0;
  @override void initState(){super.initState();requests=widget.openRequests;requestId=widget.requestId;future=requests?Future.value(<ConfinementBooking>[]):_load();}
  @override void dispose(){search.dispose();super.dispose();}
  Future<List<ConfinementBooking>> _load()async{
    ConfinementLogger.info('BOOKING.SCREEN','Loading bookings and open requests');
    try{final bookings=await ctrl.bookings();
    final raw=await db.from('confinement_booking_requests').select('request_id,booking_id,request_type,status').inFilter('status',['pending','refund_processing','refund_failed']);
    activeRequests.clear();for(final r in raw){activeRequests[r['booking_id'].toString()]=Map<String,dynamic>.from(r);}
    return bookings;}catch(e,st){ConfinementLogger.error('BOOKING.SCREEN',e,st);rethrow;}
  }
  void _reload(){if(mounted)setState(()=>future=_load());}
  void _switch(bool value,{String? id}){if(busy||requestBusy)return;setState((){requests=value;requestId=id;revision++;if(!value)future=_load();});}
  DateTime get _today{final t=DateTime.now().toUtc().add(const Duration(hours:8));return DateTime(t.year,t.month,t.day);}
  bool _canCheckIn(ConfinementBooking b)=>b.status=='confirmed'&&['paid','simulated_paid'].contains(b.paymentStatus)&&!_today.isBefore(b.start)&&!_today.isAfter(b.end)&&!activeRequests.containsKey(b.id);
  bool _canComplete(ConfinementBooking b)=>b.status=='checked_in'&&!_today.isBefore(b.end)&&!activeRequests.containsKey(b.id);
  Future<void> _change(ConfinementBooking b,String status)async{
    if(busy||!(status=='checked_in'?_canCheckIn(b):_canComplete(b)))return;
    setState(()=>busy=true);
    try{
      final ok=await MomEaseConfirmationDialog.show(context,title:status=='checked_in'?'Confirm check-in?':'Complete stay?',message:status=='checked_in'?'Confirm the customer has arrived.':'Confirm the customer has completed their stay.',confirmText:'Confirm');
      if(!ok||!mounted)return;
      ConfinementLogger.info('BOOKING.SCREEN','Updating booking status');
      await ctrl.updateBooking(b.id,status);
      if(!mounted)return;
      ConfinementLogger.success('BOOKING.SCREEN','Booking status updated');
      await MomEaseSuccessDialog.show(context,message:'Booking updated.');_reload();
    }catch(e,st){ConfinementLogger.error('BOOKING.SCREEN',e,st);if(mounted)await MomEaseErrorDialog.show(context,message:'Unable to update booking. Refresh and check the stay dates and pending requests.');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  String _date(DateTime d){const m=['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];return '${d.day} ${m[d.month-1]} ${d.year}';}
  String _price(double n){final p=n.toStringAsFixed(2).split('.');return 'RM ${p[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'),(m)=>',')}.${p[1]}';}
  String _title(String s)=>s.split('_').map((w)=>w.isEmpty?w:'${w[0].toUpperCase()}${w.substring(1)}').join(' ');
  Widget _tabs()=>Padding(padding:const EdgeInsets.fromLTRB(16,10,16,4),child:Row(children:[for(final t in [false,true])Expanded(child:Padding(padding:const EdgeInsets.symmetric(horizontal:3),child:InkWell(borderRadius:BorderRadius.circular(28),onTap:busy||requestBusy?null:()=>_switch(t),child:Container(padding:const EdgeInsets.symmetric(vertical:12),decoration:BoxDecoration(color:requests==t?const Color(0xFFF5D5E8):const Color(0xFFF8F6F8),borderRadius:BorderRadius.circular(28)),child:Text(t?'Requests':'Bookings',textAlign:TextAlign.center,style:TextStyle(color:requests==t?ConfUI.pink:ConfUI.muted,fontWeight:FontWeight.w700))))))]));
  bool _matchesFilter(String status){switch(filter){case 'all':return true;case 'upcoming':return status=='confirmed';case 'in_progress':return status=='checked_in';case 'payment_issues':return ['pending_payment','processing_payment','payment_failed'].contains(status);default:return status==filter;}}
  Widget _filters()=>Padding(padding:const EdgeInsets.fromLTRB(16,12,16,8),child:Column(children:[
    TextField(controller:search,decoration:ConfUI.field('',hint:'Search customer or package').copyWith(labelText:null,hintText:'Search customer or package',hintStyle:const TextStyle(color:ConfUI.muted,fontSize:13),prefixIcon:const Icon(Icons.search)),onChanged:(v)=>setState(()=>query=v.trim().toLowerCase())),const SizedBox(height:10),
    Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(child:confinementFilterField(context,label:'Filter status',value:filter,options:const {'all':'All statuses','upcoming':'Upcoming','in_progress':'In progress','completed':'Completed','cancelled':'Cancelled','payment_issues':'Payment issues'},enabled:!busy,onChanged:(v)=>setState(()=>filter=v))),const SizedBox(width:8),Expanded(child:confinementFilterField(context,label:'Sort by date',value:sort,options:confinementSortOptions,enabled:!busy,onChanged:(v)=>setState(()=>sort=v)))]),
  ]));
  Widget _card(ConfinementBooking b){final req=activeRequests[b.id];return ConfUI.card(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(child:Text(b.customerName,style:const TextStyle(color:ConfUI.navy,fontSize:17,fontWeight:FontWeight.w800))),const SizedBox(width:6),Flexible(child:Align(alignment:Alignment.topRight,child:ConfUI.pill(_title(b.status),color:_statusColor(b.status))))]),const SizedBox(height:8),
    Text(_cleanText(b.packageName),style:const TextStyle(color:ConfUI.navy,fontSize:16,fontWeight:FontWeight.w700)),ConfUI.stayDuration(b.start,b.end),const SizedBox(height:6),
    Container(padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:const Color(0xFFFCEEF6),borderRadius:BorderRadius.circular(12)),child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Check-in',style:TextStyle(color:ConfUI.muted,fontSize:12)),Text(_date(b.start),style:const TextStyle(color:ConfUI.navy,fontWeight:FontWeight.w700))])),const Padding(padding:EdgeInsets.symmetric(horizontal:6),child:Icon(Icons.arrow_forward_rounded,color:ConfUI.pink,size:18)),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.end,children:[const Text('Check-out',style:TextStyle(color:ConfUI.muted,fontSize:12)),Text(_date(b.end),textAlign:TextAlign.end,style:const TextStyle(color:ConfUI.navy,fontWeight:FontWeight.w700))]))])),const SizedBox(height:12),
    ConfUI.paymentSummary(_price(b.price),b.paymentStatus,bookingStatus:b.status),const SizedBox(height:8),Text('Booked on: ${_date(b.created.toUtc().add(const Duration(hours:8)))}',style:const TextStyle(color:ConfUI.muted,fontSize:11)),Text('Booking #${b.id.substring(0,8)}',style:const TextStyle(color:ConfUI.muted,fontSize:11)),
    if(b.cancelledReason!=null&&b.cancelledReason!.trim().isNotEmpty)Text('Cancellation: ${_cleanText(b.cancelledReason!)}',style:const TextStyle(color:ConfUI.muted,fontSize:12)),
    if(req!=null)...[const Divider(),Text('${req['request_type']=='early'?'Early Check-in':req['request_type']=='late'?'Late Check-in':'Cancellation & Refund'} · ${_title(req['status'].toString())}',style:const TextStyle(color:ConfUI.pink,fontWeight:FontWeight.w700)),OutlinedButton.icon(onPressed:busy?null:()=>_switch(true,id:req['request_id'].toString()),icon:const Icon(Icons.visibility_outlined),label:const Text('View Request'))]
    else if(_canCheckIn(b)||_canComplete(b))...[const Divider(),OutlinedButton.icon(onPressed:busy?null:()=>_change(b,_canCheckIn(b)?'checked_in':'completed'),icon:Icon(_canCheckIn(b)?Icons.login:Icons.check_circle_outline),label:Text(_canCheckIn(b)?'Check In':'Complete Stay'))]
    else if(b.status=='confirmed'&&_today.isBefore(b.start))... [const SizedBox(height:8),const Text('Check-in opens on the scheduled date.',style:TextStyle(color:ConfUI.muted,fontSize:12))],
  ]));}
  Widget _bookings()=>FutureBuilder<List<ConfinementBooking>>(future:future,builder:(context,s){
    if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator(color:ConfUI.pink));
    if(s.hasError)return Center(child:TextButton(onPressed:_reload,child:const Text('Unable to load. Retry')));
    final rows=(s.data??<ConfinementBooking>[]).where((b)=>_matchesFilter(b.status)&&('${b.customerName} ${b.packageName} ${b.id}').toLowerCase().contains(query)).toList();
    rows.sort((a,b){final compare=sort.startsWith('check')?a.start.compareTo(b.start):a.created.compareTo(b.created);return sort=='oldest'||sort=='check_asc'?compare:-compare;});
    return RefreshIndicator(onRefresh:()async{_reload();try{await future;}catch(e,st){ConfinementLogger.error('BOOKING.SCREEN',e,st);}},child:ListView.builder(physics:const AlwaysScrollableScrollPhysics(),padding:const EdgeInsets.only(bottom:24),itemCount:rows.length+3,itemBuilder:(context,i){
      if(i==0)return _filters();
      if(i==1)return Padding(padding:const EdgeInsets.symmetric(horizontal:16),child:Row(children:[Expanded(child:Text('${rows.length} bookings found',style:const TextStyle(color:ConfUI.muted,fontSize:12))),TextButton(onPressed:()=>setState((){filter='all';sort='latest';query='';search.clear();}),child:const Text('Reset'))]));
      if(i==2)return busy?const LinearProgressIndicator(color:ConfUI.pink):rows.isEmpty?const Padding(padding:EdgeInsets.all(30),child:Center(child:Text('No bookings found'))):const SizedBox.shrink();
      return Padding(padding:const EdgeInsets.fromLTRB(16,0,16,12),child:_card(rows[i-3]));
    }));
  });
  @override Widget build(BuildContext context)=>PopScope(canPop:!busy&&!requestBusy,child:ConfUI.page(title:'Customer Bookings',child:Column(children:[_tabs(),Expanded(child:requests?BookingRequestsScreen(key:ValueKey(revision),provider:true,embedded:true,requestId:requestId,onBusyChanged:(v){if(mounted)setState(()=>requestBusy=v);}):_bookings())])));
}
String _cleanText(String value) {
  return value
      .replaceAll(RegExp(r'\s*\(demo\)\s*', caseSensitive: false), ' ')
      .replaceAll(RegExp(r'\bfyp demo\b', caseSensitive: false), '')
      .replaceAll(RegExp(r'\bdemo\b', caseSensitive: false), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

String _labelForStatus(String status) {
  switch (status) {
    case 'pending_payment':
      return 'Pending payment';
    case 'processing_payment':
      return 'Processing payment';
    case 'payment_failed':
      return 'Payment failed';
    case 'checked_in':
      return 'Checked in';
    default:
      return status.replaceAll('_', ' ');
  }
}

Color _statusColor(String status) {
  switch (status) {
    case 'confirmed':
    case 'checked_in':
    case 'completed':
      return Colors.green;
    case 'cancelled':
    case 'payment_failed':
      return Colors.red;
    case 'pending_payment':
    case 'processing_payment':
      return ConfUI.purple;
    default:
      return ConfUI.purple;
  }
}
