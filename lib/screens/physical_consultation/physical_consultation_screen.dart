import '../pink_book/pink_book_screen.dart';
import '../../widgets/premium_gate.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import '../../controllers/physical_consultation_controller.dart';
import '../../utils/app_styles.dart';
import '../../widgets/snackbar.dart';
import '../../widgets/appointment_summary_card.dart';
import '../../widgets/error_dialog.dart';
import '../../widgets/confirmation_dialog.dart';
import '../teleconsultation/teleconsultation_screen.dart';

const _navy=AppStyles.navy;
const _pink=AppStyles.pink;
String physicalText(Map<String,dynamic> row,String key)=>row[key]?.toString()??'';
int physicalId(Map<String,dynamic> row,String key)=>(row[key] as num).toInt();
DateTime physicalMalaysiaTime(Object? raw)=>DateTime.parse(raw.toString()).toUtc().add(const Duration(hours:8));
String physicalTime(Object? raw) {
  if(raw==null)return '—';
  final d=physicalMalaysiaTime(raw);
  final h=d.hour%12==0?12:d.hour%12;
  return '${d.day}/${d.month}/${d.year} · $h:${d.minute.toString().padLeft(2,'0')} ${d.hour<12?'AM':'PM'}';
}
String _status(String s)=>s=='cancelled'?'Cancelled':s=='completed'?'Completed':'Confirmed';
Widget _statusLabel(String status)=>Container(padding:const EdgeInsets.symmetric(horizontal:10,vertical:5),decoration:BoxDecoration(color:status=='confirmed'?const Color(0xFFD8F5F0):status=='cancelled'?const Color(0xFFFCE0E7):const Color(0xFFE9DFF7),borderRadius:BorderRadius.circular(12)),child:Text(_status(status),style:TextStyle(fontSize:12,fontWeight:FontWeight.w700,color:status=='confirmed'?const Color(0xFF117A72):status=='cancelled'?const Color(0xFFB53950):const Color(0xFF8065A7))));
String _follow(String s)=>s=='physical_clinic_visit'?'Physical clinic visit':'Continued monitoring';

class PhysicalConsultationScreen extends StatefulWidget {
  const PhysicalConsultationScreen({super.key,this.doctor=false,this.caregiver=false,this.initialAppointmentId});
  final bool doctor;
  final bool caregiver;
  final int? initialAppointmentId;
  @override State<PhysicalConsultationScreen> createState()=>_PhysicalConsultationScreenState();
}
class _PhysicalConsultationScreenState extends State<PhysicalConsultationScreen> {
  final c=PhysicalConsultationController();
  bool loading=true,busy=false,failed=false,openedInitial=false;
  int tab=0;
  Future<List<Map<String,dynamic>>>? teleFuture;
  DateTime? day;
  final Set<int> selectedTimes={};
  final Set<int> removeIds={};
  String slotFilter='all';
  DateTime get _today { final d=DateTime.now().toUtc().add(const Duration(hours:8));return DateTime(d.year,d.month,d.day); }

  @override void initState(){super.initState();if(widget.doctor)day=_today;_load();}
  Future<void> _load() async {
    if(!mounted)return;
    setState((){loading=true;failed=false;});
    try {
      await c.load(doctor:widget.doctor,caregiver:widget.caregiver);
      if(!mounted)return;
      setState((){loading=false;removeIds.removeWhere((id)=>!_daySlots.any((r)=>r['slot_id']==id&&r['status']=='available'));});
      if(!openedInitial&&widget.initialAppointmentId!=null){
        openedInitial=true;
        for(final row in c.appointments){if(row['appointment_id']==widget.initialAppointmentId){await _openDetail(row);break;}}
      }
    }catch(e){c.api.log('load_failed',e.runtimeType);if(mounted)setState((){loading=false;failed=true;});}
  }
  Future<void> _action(Future<void> Function() fn,String success) async {
    if(busy)return;
    setState(()=>busy=true);
    try{await fn();if(!mounted)return;MomEaseSnackBar.showSuccess(context,message:success);await _load();}
    on FormatException catch(e){if(mounted)MomEaseSnackBar.showError(context,message:e.message);}
    catch(e){c.api.log('action_failed',e is PostgrestException?e.code:e.runtimeType);if(mounted)await MomEaseErrorDialog.show(context,message:_actionError(e));if(mounted)await _load();}
    finally{if(mounted)setState(()=>busy=false);}
  }
  String _actionError(Object e){
    if(e is PostgrestException){
      final m=e.message.toLowerCase();
      if(m.contains('overlap')||e.code=='23505')return 'Time slot unavailable.\nChoose another time.';
      if(m.contains('30 minutes')||m.contains('working time'))return 'Choose a future working time.';
      if(m.contains('already booked')||m.contains('slot unavailable')||e.code=='23503')return 'Slot unavailable.\nChoose another time.';
      if(e.code=='PGRST202')return 'Schedule update required.\nContact support.';
      if(m.contains('active doctors'))return 'Doctor access required.';
    }
    return 'Unable to save.\nPlease try again.';
  }
  Widget _card(List<Widget> children)=>Container(margin:const EdgeInsets.only(bottom:12),padding:const EdgeInsets.all(15),decoration:BoxDecoration(color:const Color(0xFFFFF7FB),borderRadius:BorderRadius.circular(17),border:Border.all(color:const Color(0xFFF7E5EF))),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:children));
  Widget _title(String s)=>Text(s,style:const TextStyle(color:_navy,fontSize:17,fontWeight:FontWeight.w800));
  Widget _muted(String s)=>Text(s,style:const TextStyle(color:AppStyles.textGrey,fontSize:13));
  Widget _tabs()=>Padding(padding:const EdgeInsets.fromLTRB(16,14,16,12),child:Container(height:54,
    decoration:BoxDecoration(border:Border.all(color:const Color(0xFF928695)),borderRadius:BorderRadius.circular(18)),
    child:Row(children:[for(int i=0;i<2;i++)Expanded(child:InkWell(
      onTap:busy?null:()=>setState((){tab=i;if(!widget.doctor&&i==1)teleFuture=c.teleAppointments();}),
      borderRadius:BorderRadius.circular(17),child:Container(height:52,alignment:Alignment.center,
      decoration:BoxDecoration(color:tab==i?const Color(0xFFE9DFF7):Colors.transparent,borderRadius:BorderRadius.circular(17)),
      child:Text(widget.doctor?(i==0?'Appointments':'Availability'):(i==0?'Physical':'Teleconsultation'),maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(fontSize:14,color:_navy,fontWeight:tab==i?FontWeight.w800:FontWeight.w600)))))])));
  @override Widget build(BuildContext context)=>Scaffold(
    backgroundColor:Colors.white,
    appBar:AppBar(backgroundColor:Colors.white,surfaceTintColor:Colors.white,centerTitle:true,elevation:0,automaticallyImplyLeading:false,leading:IconButton(tooltip:'Back',icon:const Icon(Icons.arrow_back_ios_new_rounded,color:Color(0xFF17214A),size:22),onPressed:()=>Navigator.maybePop(context)),title:Text(widget.doctor?'Physical Consultation':'Appointments',style:const TextStyle(color:Color(0xFF17214A),fontSize:18,fontWeight:FontWeight.w800))),
    body:SafeArea(child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:640),child:Column(children:[_tabs(),Expanded(child:!widget.doctor&&tab==1?_tele():loading?const Center(child:CircularProgressIndicator(color:_pink)):failed?Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[const Text('Unable to load appointments.\nPlease try again.'),TextButton(onPressed:_load,child:const Text('Retry'))]))):RefreshIndicator(onRefresh:_load,child:ListView(physics:const AlwaysScrollableScrollPhysics(),padding:const EdgeInsets.all(16),children:widget.doctor?(tab==0?_appointments():_availability()):[if(!widget.caregiver)_bookingCard(),..._appointments()])))])))));
  Widget _tele()=>FutureBuilder<List<Map<String,dynamic>>>(future:teleFuture,builder:(context,snapshot){
    final rows=snapshot.data??[];
    final upcoming=rows.where((r)=>r['status']=='confirmed'&&DateTime.parse(r[widget.caregiver?'end_at':'start_at'].toString()).isAfter(DateTime.now())).toList()..sort((a,b)=>DateTime.parse(a['start_at'].toString()).compareTo(DateTime.parse(b['start_at'].toString())));
    final history=rows.where((r)=>r['status']=='cancelled'||r['status']=='completed'||(r['status']=='confirmed'&&!DateTime.parse(r[widget.caregiver?'end_at':'start_at'].toString()).isAfter(DateTime.now()))).toList();
    Widget summary(Map<String,dynamic> r)=>AppointmentSummaryCard(
      name:physicalText(r,'doctor_name'),startAt:r['start_at'],
      subtitle:physicalText(r,'hospital_name'),status:physicalText(r,'status'),
      onTap:()async{
        await Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>TeleconsultationDetailScreen(booking:r,role:widget.caregiver?'caregiver':'pregnant_woman',onChange:()async{if(mounted)setState((){teleFuture=c.teleAppointments();});})));
        if(mounted)setState((){teleFuture=c.teleAppointments();});
      });
    return RefreshIndicator(onRefresh:()async{final f=c.teleAppointments();setState((){teleFuture=f;});try{await f;}catch(_){}},child:ListView(physics:const AlwaysScrollableScrollPhysics(),padding:const EdgeInsets.all(16),children:[if(!widget.caregiver)_card([_title('Teleconsultation'),const SizedBox(height:8),_muted('Consult your doctor online and manage your existing bookings.'),const SizedBox(height:14),AppStyles.primaryActionButton(label:'Open Teleconsultation',onPressed:()async{if(!await PremiumGate.forPregnantOnly(context)||!mounted)return;await Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>const TeleconsultationScreen()));if(mounted)setState((){teleFuture=c.teleAppointments();});})]),if(snapshot.connectionState==ConnectionState.waiting)const Center(child:CircularProgressIndicator(color:_pink))else if(snapshot.hasError)_card([_muted('Unable to load teleconsultations.'),TextButton(onPressed:()=>setState((){teleFuture=c.teleAppointments();}),child:const Text('Retry'))])else ...[_title('Upcoming Appointments'),const SizedBox(height:10),if(upcoming.isEmpty)_card([_muted('No upcoming appointments')]),for(final r in upcoming)summary(r),_title('Appointment History'),const SizedBox(height:10),if(history.isEmpty)_card([_muted('No appointment history')]),for(final r in history)summary(r)]]));
  });
  Widget _bookingCard()=>_card([_title('Physical Consultation'),const SizedBox(height:8),_muted('Book an in-person consultation with your doctor.'),const SizedBox(height:12),AppStyles.primaryActionButton(label:'Book Appointment',onPressed:busy?null:()=>_openBooking())]);
  Future<void> _openBooking()async{
    final id=await Navigator.push<int>(context,MaterialPageRoute<int>(builder:(_)=>_BookingForm(controller:c)));
    if(!mounted)return;
    await _load();
    if(mounted&&id!=null){for(final r in c.appointments){if(r['appointment_id']==id){await _openDetail(r);break;}}}
  }
  List<Widget> _appointments(){
    final upcoming=c.appointments.where((r)=>r['status']=='confirmed'&&DateTime.parse(r[widget.caregiver?'end_at':'start_at'].toString()).isAfter(DateTime.now())).toList()..sort((a,b)=>DateTime.parse(a['start_at'].toString()).compareTo(DateTime.parse(b['start_at'].toString())));
    final pending=c.appointments.where((r)=>r['status']=='confirmed'&&!DateTime.parse(r[widget.caregiver?'end_at':'start_at'].toString()).isAfter(DateTime.now())).toList();
    final history=c.appointments.where((r)=>r['status']=='completed'||r['status']=='cancelled').toList();
    return [if(!widget.doctor&&!widget.caregiver&&history.any((r)=>r['status']=='cancelled'&&DateTime.parse(r['start_at'].toString()).isAfter(DateTime.now())))_card([_title('Appointment cancelled'),const SizedBox(height:6),_muted('Your doctor is unavailable.\nPlease book another appointment.'),TextButton(onPressed:busy?null:_openBooking,child:const Text('Book Again'))]),_title('Upcoming Appointments'),const SizedBox(height:10),if(upcoming.isEmpty)_card([_muted('No upcoming appointments')]),for(final r in upcoming)_appointmentCard(r),if(pending.isNotEmpty)...[_title('Awaiting Completion'),const SizedBox(height:10),for(final r in pending)_appointmentCard(r)],const SizedBox(height:8),_title('Appointment History'),const SizedBox(height:10),if(history.isEmpty)_card([_muted('No appointment history')]),for(final r in history)_appointmentCard(r)];
  }
  Widget _appointmentCard(Map<String,dynamic> r)=>AppointmentSummaryCard(
    name:physicalText(r,widget.doctor?'patient_name':'doctor_name'),
    startAt:r['start_at'],subtitle:physicalText(r,'hospital_name'),
    status:physicalText(r,'status'),onTap:busy?null:()=>_openDetail(r));
  Future<void> _openDetail(Map<String,dynamic> r)async{await Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>PhysicalAppointmentDetailScreen(controller:c,row:r,doctor:widget.doctor,caregiver:widget.caregiver)));if(mounted)await _load();}
  static const _hours=[9,10,11,13,14,15,16,17];
  DateTime _start(DateTime d,int minute)=>DateTime.utc(d.year,d.month,d.day,minute~/60,minute%60).subtract(const Duration(hours:8));
  String _timeLabel(int minute)=>'${(minute~/60).toString().padLeft(2,'0')}:${(minute%60).toString().padLeft(2,'0')}';
  String? _blocked(int minute){
    final start=_start(day!,minute),end=start.add(const Duration(minutes:30));
    if(!start.isAfter(DateTime.now().add(const Duration(minutes:30))))return 'Too soon';
    if(start.isAfter(DateTime.now().add(const Duration(days:90))))return 'Out of range';
    bool overlaps(Map<String,dynamic> r){
      final a=DateTime.tryParse(r['start_at'].toString()),b=DateTime.tryParse(r['end_at'].toString());
      return a!=null&&b!=null&&a.isBefore(end)&&b.isAfter(start);
    }
    for(final r in c.slots){if(overlaps(r))return r['status']=='cancelled'?'Closed':r['status']=='booked'?'Booked':'Added';}
    if(c.onlineSlots.any(overlaps))return 'Online slot';
    return null;
  }
  List<int> get _eligible=>day==null?[]:[for(final h in _hours)for(final m in [0,30])if(_blocked(h*60+m)==null)h*60+m];
  Future<void> _saveSlots()async{
    if(busy||day==null)return;
    final chosen=selectedTimes.where(_eligible.contains).toList()..sort();
    if(chosen.isEmpty)return;
    final date=day!;
    final yes=await MomEaseConfirmationDialog.show(context,title:'Save Availability?',message:'${chosen.length} time slots\n${date.day}/${date.month}/${date.year}',confirmText:'Save');
    if(!yes||!mounted||busy)return;
    await _action(()async{await c.addSlots(date,chosen);if(mounted)setState((){selectedTimes.clear();});},'Availability saved.');
  }
  List<Map<String,dynamic>> get _daySlots => day==null?[]:c.slots.where((r){final d=physicalMalaysiaTime(r['start_at']);return d.year==day!.year&&d.month==day!.month&&d.day==day!.day;}).toList();
  Future<void> _removeDay()async{
    if(busy||day==null)return;
    final date=day!;
    final yes=await MomEaseConfirmationDialog.show(context,title:'Remove available slots?',message:'Remove unbooked times?\nBooked times are kept.',confirmText:'Remove',isDestructive:true);
    if(!yes||!mounted||busy)return;
    setState(()=>busy=true);
    try{final n=await c.removeDay(date);if(!mounted)return;MomEaseSnackBar.showSuccess(context,message:'$n slots removed.');selectedTimes.clear();await _load();}
    catch(e){c.api.log('remove_day_failed',e.runtimeType);if(mounted)await MomEaseErrorDialog.show(context,message:'Unable to remove slots.\nPlease try again.');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> _pickWorkingDay() async {
    final today=_today;
    final picked=await showDatePicker(context:context,initialDate:day==null||day!.isBefore(today)?today:day!,firstDate:today,lastDate:today.add(const Duration(days:90)));
    if(picked!=null&&mounted&&!busy)setState((){day=picked;selectedTimes.clear();removeIds.clear();});
  }
  Future<void> _removeSelected() async {
    if(busy||removeIds.isEmpty)return;
    final ids=removeIds.toList();
    final yes=await MomEaseConfirmationDialog.show(context,title:'Remove selected slots?',message:'${ids.length} available time slots',confirmText:'Remove',isDestructive:true);
    if(!yes||!mounted||busy)return;
    await _action(()async{await c.removeSelected(ids);if(mounted)setState(removeIds.clear);},'Time slots removed.');
  }
  Widget _slotTile(Map<String,dynamic> r){
    final id=physicalId(r,'slot_id'), status=physicalText(r,'status'), selected=removeIds.contains(id), d=physicalMalaysiaTime(r['start_at']);
    final available=status=='available';
    final color=selected?const Color(0xFFB53950):available?const Color(0xFF23734D):const Color(0xFF8065A7);
    return SizedBox(width:88,child:InkWell(onTap:busy||!available?null:()=>setState((){if(selected){removeIds.remove(id);}else{removeIds.add(id);}}),borderRadius:BorderRadius.circular(10),child:Container(padding:const EdgeInsets.symmetric(vertical:10,horizontal:4),decoration:BoxDecoration(color:selected?const Color(0xFFFCE0E7):available?Colors.white:const Color(0xFFE9DFF7),borderRadius:BorderRadius.circular(10),border:Border.all(color:selected?color:const Color(0xFFE6DFE7))),child:Column(children:[Text(_timeLabel(d.hour*60+d.minute),style:const TextStyle(color:_navy,fontWeight:FontWeight.w800)),const SizedBox(height:3),Text(selected?'Selected':available?'Available':status=='cancelled'?'Closed':'Booked',style:TextStyle(color:color,fontSize:11)),if(r['scheduled_by_admin']==true)const Text('Admin',style:TextStyle(color:AppStyles.textGrey,fontSize:10))]))));
  }
  Future<void> _openAddAvailability() async {
    if(busy||day==null||_eligible.isEmpty)return;
    final date=day!;
    final eligible=_eligible.toList();
    final picked=<int>{};
    final result=await showModalBottomSheet<List<int>>(
      context:context,isScrollControlled:true,backgroundColor:Colors.white,
      shape:const RoundedRectangleBorder(borderRadius:BorderRadius.vertical(top:Radius.circular(24))),
      builder:(sheetContext)=>StatefulBuilder(builder:(context,update){
        Widget period(String label,List<int> hours){
          final all=[for(final h in hours)for(final m in [0,30])h*60+m];
          final choices=all.where(eligible.contains).toList();
          final added=all.every((m)=>_blocked(m)=='Added'||_blocked(m)=='Booked');
          return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            _title(label),const SizedBox(height:6),
            if(choices.isEmpty)_muted(added?'All slots added':'No available times')
            else Wrap(spacing:8,runSpacing:6,children:[for(final m in choices)ChoiceChip(
              label:Text(_timeLabel(m)),selected:picked.contains(m),showCheckmark:false,
              selectedColor:const Color(0xFFF8E4EF),backgroundColor:const Color(0xFFFFF9FC),
              labelStyle:TextStyle(color:picked.contains(m)?_pink:_navy,fontWeight:FontWeight.w600),
              onSelected:(v)=>update((){if(v){picked.add(m);}else{picked.remove(m);}}))]),
          ]);
        }
        return SafeArea(child:SingleChildScrollView(padding:const EdgeInsets.fromLTRB(20,12,20,20),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,mainAxisSize:MainAxisSize.min,children:[
          Row(children:[Expanded(child:_title('Add Availability')),IconButton(tooltip:'Close',onPressed:()=>Navigator.pop(sheetContext),icon:const Icon(Icons.close_rounded,color:_navy))]),
          Text('${date.day}/${date.month}/${date.year}',style:const TextStyle(color:Color(0xFF8065A7),fontWeight:FontWeight.w700)),
          _muted('30-minute appointments'),const SizedBox(height:12),
          Row(children:[Expanded(child:_muted('${picked.length} selected')),TextButton(onPressed:()=>update((){if(picked.length==eligible.length){picked.clear();}else{picked.addAll(eligible);}}),child:Text(picked.length==eligible.length?'Clear all':'Select all'))]),
          period('Morning',[9,10,11]),const SizedBox(height:16),period('Afternoon',[13,14,15,16,17]),const SizedBox(height:20),
          AppStyles.primaryActionButton(label:'Save Availability',onPressed:picked.isEmpty?null:()=>Navigator.pop(sheetContext,picked.toList())),
        ])));
      }),
    );
    if(!mounted||result==null||busy||day!=date)return;
    setState((){selectedTimes.clear();selectedTimes.addAll(result);});
    await _saveSlots();
  }
  List<Widget> _availability(){
    final rows=_daySlots..sort((a,b)=>DateTime.parse(a['start_at'].toString()).compareTo(DateTime.parse(b['start_at'].toString())));
    final available=rows.where((r)=>r['status']=='available').length, booked=rows.where((r)=>r['status']=='booked').length;
    final shown=rows.where((r)=>slotFilter=='all'||r['status']==slotFilter).toList();
    return [_card([_muted('Working date (MYT)'),const SizedBox(height:6),OutlinedButton.icon(onPressed:busy?null:_pickWorkingDay,icon:const Icon(Icons.calendar_today_outlined,color:Color(0xFF8065A7)),label:Text('${day!.day}/${day!.month}/${day!.year}',style:const TextStyle(color:Color(0xFF8065A7),fontWeight:FontWeight.w800,fontSize:17))),const SizedBox(height:12),Row(mainAxisAlignment:MainAxisAlignment.spaceAround,children:[_stat('Total',available+booked,_navy),_stat('Available',available,const Color(0xFF23734D)),_stat('Booked',booked,const Color(0xFF8065A7))]),if(rows.any((r)=>r['scheduled_by_admin']==true))... [const SizedBox(height:10),_muted('Includes Clinic Admin schedule')]]),
      if(_eligible.isNotEmpty)...[AppStyles.primaryActionButton(label:'+ Add Availability',onPressed:busy?null:_openAddAvailability),const SizedBox(height:12)],
      Row(children:[Expanded(child:_title('Your time slots')),DropdownButton<String>(value:slotFilter,items:const [DropdownMenuItem(value:'all',child:Text('All slots')),DropdownMenuItem(value:'available',child:Text('Available')),DropdownMenuItem(value:'booked',child:Text('Booked'))],onChanged:busy?null:(v)=>setState((){slotFilter=v??'all';removeIds.clear();}))]),const SizedBox(height:8),
      _card([if(shown.isEmpty)_muted('No matching slots'),for(final morning in [true,false])if(shown.any((r)=>(physicalMalaysiaTime(r['start_at']).hour<12)==morning))...[_muted(morning?'Morning':'Afternoon'),const SizedBox(height:8),Wrap(spacing:8,runSpacing:8,children:[for(final r in shown.where((r)=>(physicalMalaysiaTime(r['start_at']).hour<12)==morning))_slotTile(r)]),const SizedBox(height:10)]]),
      if(available>0)...[OutlinedButton(onPressed:busy?null:removeIds.isEmpty?_removeDay:_removeSelected,child:Text(removeIds.isEmpty?'Remove Unbooked Slots':'Remove Selected (${removeIds.length})')),const SizedBox(height:8)],
    ];
  }
  Widget _stat(String label,int count,Color color)=>Column(children:[Text('$count',style:TextStyle(color:color,fontWeight:FontWeight.w800,fontSize:23)),_muted(label)]);

}

class _BookingForm extends StatefulWidget{
  const _BookingForm({required this.controller});final PhysicalConsultationController controller;
  @override State<_BookingForm> createState()=>_BookingFormState();
}
class _BookingFormState extends State<_BookingForm>{
  int? branch,doctor,slot;
  DateTime? selectedDay;
  bool busy=false,refreshing=true,refreshFailed=false;
  int revision=0;
  final reason=TextEditingController();final form=GlobalKey<FormState>();
  @override void initState(){super.initState();_refresh();}
  @override void dispose(){reason.dispose();super.dispose();}
  DateTime _day(Object? raw){final d=physicalMalaysiaTime(raw);return DateTime(d.year,d.month,d.day);}
  List<Map<String,dynamic>> _available(int? id)=>widget.controller.slots.where((r)=>r['doctor_id']==id&&r['status']=='available'&&DateTime.parse(r['start_at'].toString()).isAfter(DateTime.now())).toList();
  String _count(int n)=>n==0?'No available slots':'$n available ${n==1?'slot':'slots'}';
  Future<void> _refresh() async {
    if(!mounted)return;
    setState((){refreshing=true;refreshFailed=false;});
    try{
      final c=widget.controller;
      final data=await Future.wait([c.api.doctors(),c.api.slots()]);
      if(!mounted)return;
      setState((){
        c.doctors=data[0];c.slots=data[1];
        if(!c.doctors.any((r)=>r['hospital_branch_id']==branch&&_available(physicalId(r,'doctor_id')).isNotEmpty)){branch=null;doctor=null;}
        if(!c.doctors.any((r)=>r['doctor_id']==doctor&&r['hospital_branch_id']==branch&&_available(physicalId(r,'doctor_id')).isNotEmpty)){doctor=null;selectedDay=null;slot=null;}
        final available=_available(doctor);
        if(!available.any((r)=>_day(r['start_at'])==selectedDay)){selectedDay=null;slot=null;}
        if(!available.any((r)=>r['slot_id']==slot&&_day(r['start_at'])==selectedDay))slot=null;
        revision++;refreshing=false;
      });
    }catch(e){widget.controller.api.log('availability_refresh_failed',e.runtimeType);if(mounted)setState((){refreshing=false;refreshFailed=true;});}
  }
  Future<void> _book()async{
    if(busy||refreshing||refreshFailed||slot==null||!form.currentState!.validate())return;
    final ok=await MomEaseConfirmationDialog.show(context,title:'Confirm booking?',message:'Confirm this in-person appointment?',confirmText:'Confirm');
    if(!ok||!mounted||busy||refreshing||refreshFailed||slot==null)return;
    setState(()=>busy=true);
    try{final id=await widget.controller.book(slot!,reason.text);if(!mounted)return;MomEaseSnackBar.showSuccess(context,message:'Appointment confirmed.');Navigator.pop(context,id);}
    catch(e){widget.controller.api.log('booking_failed',e.runtimeType);if(mounted)await MomEaseErrorDialog.show(context,message:'Unable to book.\nSelect another available time.');if(mounted)await _refresh();}
    finally{if(mounted)setState(()=>busy=false);}
  }
  InputDecoration _dec(String label)=>InputDecoration(labelText:label,labelStyle:const TextStyle(fontSize:13,color:AppStyles.textGrey),isDense:true,filled:true,fillColor:Colors.white,contentPadding:const EdgeInsets.symmetric(horizontal:14,vertical:14),border:OutlineInputBorder(borderRadius:BorderRadius.circular(14)));
  @override Widget build(BuildContext context){
    final c=widget.controller;
    final blocked=busy||refreshing||refreshFailed;
    final bookableDoctors=c.doctors.where((r)=>_available(physicalId(r,'doctor_id')).isNotEmpty).toList();
    final branches=<int,String>{for(final r in bookableDoctors)physicalId(r,'hospital_branch_id'):physicalText(r,'hospital_name')};
    final doctors=bookableDoctors.where((r)=>r['hospital_branch_id']==branch).toList()..sort((a,b)=>physicalText(a,'doctor_name').compareTo(physicalText(b,'doctor_name')));
    final available=_available(doctor);
    final matchingDoctors=doctors.where((r)=>r['doctor_id']==doctor);
    final selectedDoctorRow=matchingDoctors.isEmpty?null:matchingDoctors.first;
    final days=<DateTime,int>{};
    for(final r in available){final d=_day(r['start_at']);days.update(d,(n)=>n+1,ifAbsent:()=>1);}
    final dates=days.keys.toList()..sort();
    final slots=available.where((r)=>_day(r['start_at'])==selectedDay).toList();
    return Scaffold(backgroundColor:Colors.white,appBar:AppBar(backgroundColor:Colors.white,surfaceTintColor:Colors.white,centerTitle:true,elevation:0,automaticallyImplyLeading:false,leading:IconButton(tooltip:'Back',icon:const Icon(Icons.arrow_back_ios_new_rounded,color:Color(0xFF17214A),size:22),onPressed:busy?null:()=>Navigator.maybePop(context)),title:const Text('Book Appointment',style:TextStyle(color:Color(0xFF17214A),fontSize:18,fontWeight:FontWeight.w800))),body:SafeArea(child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:640),child:Form(key:form,child:ListView(padding:const EdgeInsets.fromLTRB(18,18,18,28),children:[
      
      if(refreshing)const LinearProgressIndicator(color:_pink),
      if(!refreshing&&!refreshFailed&&bookableDoctors.isEmpty)const Padding(padding:EdgeInsets.only(bottom:12),child:Text('No appointments available right now.',style:TextStyle(color:AppStyles.textGrey,fontSize:13))),
      if(refreshFailed)Align(alignment:Alignment.centerLeft,child:TextButton(onPressed:_refresh,child:const Text('Retry loading availability'))),
      Container(padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:const Color(0xFFFFF7FB),borderRadius:BorderRadius.circular(18),border:Border.all(color:const Color(0xFFF2E2EC))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Text('Appointment details',style:TextStyle(color:_navy,fontSize:16,fontWeight:FontWeight.w800)),const SizedBox(height:12),
        DropdownButtonFormField<int>(key:ValueKey('branch-$revision'),initialValue:branches.containsKey(branch)?branch:null,isExpanded:true,decoration:_dec('Hospital branch'),style:const TextStyle(color:_navy,fontSize:13),menuMaxHeight:320,items:[for(final b in branches.entries)DropdownMenuItem(value:b.key,child:Text(b.value,overflow:TextOverflow.ellipsis,maxLines:2))],onChanged:blocked?null:(v)=>setState((){branch=v;doctor=null;selectedDay=null;slot=null;}),validator:(v)=>v==null?'Select a hospital':null),const SizedBox(height:12),
        DropdownButtonFormField<int>(key:ValueKey('doctor-$branch-$revision'),initialValue:selectedDoctorRow==null?null:doctor,isExpanded:true,decoration:_dec('Doctor'),style:const TextStyle(color:_navy,fontSize:13),menuMaxHeight:320,items:[for(final r in doctors)DropdownMenuItem(value:physicalId(r,'doctor_id'),child:Text('${physicalText(r,'doctor_name')} · ${_available(physicalId(r,'doctor_id')).length} slots',overflow:TextOverflow.ellipsis,maxLines:1))],onChanged:blocked||branch==null?null:(v)=>setState((){doctor=v;selectedDay=null;slot=null;}),validator:(v)=>v==null?'Select a doctor':null),
        if(selectedDoctorRow!=null)...[const SizedBox(height:8),Text(_count(available.length),style:const TextStyle(color:Color(0xFF23734D),fontSize:12,fontWeight:FontWeight.w700)),if((selectedDoctorRow['specialisation']?.toString()??'').isNotEmpty)Padding(padding:const EdgeInsets.only(top:4),child:Text(selectedDoctorRow['specialisation']?.toString()??'',style:const TextStyle(color:AppStyles.textGrey,fontSize:12)))],
        const SizedBox(height:12),
        DropdownButtonFormField<DateTime>(key:ValueKey('date-$doctor-$revision'),initialValue:dates.contains(selectedDay)?selectedDay:null,isExpanded:true,decoration:_dec('Date (MYT)'),style:const TextStyle(color:_navy,fontSize:13),menuMaxHeight:320,items:[for(final d in dates)DropdownMenuItem(value:d,child:Text('${d.day}/${d.month}/${d.year}',overflow:TextOverflow.ellipsis))],onChanged:blocked||dates.isEmpty?null:(v)=>setState((){selectedDay=v;slot=null;}),validator:(v)=>v==null?'Select a date':null),const SizedBox(height:12),
        DropdownButtonFormField<int>(key:ValueKey('slot-$doctor-$selectedDay-$revision'),initialValue:slots.any((r)=>r['slot_id']==slot)?slot:null,isExpanded:true,decoration:_dec('Available time (MYT)'),style:const TextStyle(color:_navy,fontSize:13),menuMaxHeight:320,items:[for(final r in slots)DropdownMenuItem(value:physicalId(r,'slot_id'),child:Text(physicalTime(r['start_at']).split(' · ').last,overflow:TextOverflow.ellipsis))],onChanged:blocked||slots.isEmpty?null:(v)=>setState(()=>slot=v),validator:(v)=>v==null?'Select a time':null),
      ])),const SizedBox(height:14),
      Container(padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(18),border:Border.all(color:const Color(0xFFE9E0E8))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('Booking for ${physicalText(c.profile,'full_name')}',style:const TextStyle(color:_navy,fontSize:15,fontWeight:FontWeight.w800)),
        if(physicalText(c.profile,'phone_number').isNotEmpty)...[const SizedBox(height:3),Text(physicalText(c.profile,'phone_number'),style:const TextStyle(color:AppStyles.textGrey,fontSize:12))],
        const SizedBox(height:12),
        TextFormField(controller:reason,enabled:!busy,decoration:_dec('Reason for consultation'),maxLines:4,maxLength:500,validator:(v)=>v==null||v.trim().isEmpty?'Enter the consultation reason':null),
        const Text('Your MomEase profile will be used for this booking. No online payment is required.',style:TextStyle(color:AppStyles.textGrey,fontSize:12,height:1.4)),
      ])),const SizedBox(height:18),AppStyles.primaryActionButton(label:'Confirm Booking',onPressed:blocked||slot==null||!slots.any((r)=>r['slot_id']==slot)?null:_book,isLoading:busy)
    ]))))));
  }
}
class PhysicalAppointmentDetailScreen extends StatefulWidget{
  const PhysicalAppointmentDetailScreen({super.key,required this.controller,required this.row,required this.doctor,this.caregiver=false});final PhysicalConsultationController controller;final Map<String,dynamic> row;final bool doctor;final bool caregiver;
  @override State<PhysicalAppointmentDetailScreen> createState()=>_DetailState();
}
class _DetailState extends State<PhysicalAppointmentDetailScreen> with WidgetsBindingObserver {
  Map<String,dynamic>? sharedRow;
  bool sharedLoading=true;
  @override void initState(){super.initState();if(widget.caregiver){WidgetsBinding.instance.addObserver(this);_reloadShared();}}
  @override void didChangeAppLifecycleState(AppLifecycleState state){if(widget.caregiver&&state==AppLifecycleState.resumed)_reloadShared();}
  Future<void> _reloadShared()async{
    if(mounted)setState((){sharedLoading=true;sharedRow=null;});
    try{final rows=await widget.controller.api.appointments();final found=rows.where((r)=>r['appointment_id']==widget.row['appointment_id']);if(mounted)setState(()=>sharedRow=found.isEmpty?null:found.first);}
    catch(e){widget.controller.api.log('shared_detail_failed',e.runtimeType);}
    finally{if(mounted)setState(()=>sharedLoading=false);}
  }

  final notes=TextEditingController(),advice=TextEditingController(),details=TextEditingController();final form=GlobalKey<FormState>();String? type;bool busy=false;
  @override void dispose(){if(widget.caregiver)WidgetsBinding.instance.removeObserver(this);notes.dispose();advice.dispose();details.dispose();super.dispose();}
  Future<void> _save()async{
    if(busy||!form.currentState!.validate()||type==null)return;
    final ok=await MomEaseConfirmationDialog.show(context,title:'Complete consultation?',message:'Save notes and complete the visit?',confirmText:'Save');if(!ok||!mounted||busy)return;
    setState(()=>busy=true);
    try{await widget.controller.complete(physicalId(widget.row,'appointment_id'),notes.text,advice.text,type!,details.text);if(!mounted)return;MomEaseSnackBar.showSuccess(context,message:'Consultation completed.');Navigator.pop(context);}
    catch(e){widget.controller.api.log('complete_failed',e.runtimeType);if(mounted)await MomEaseErrorDialog.show(context,message:'Unable to save.\nPlease try again.');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> _cancel() async {
    if(busy)return;
    final ok=await MomEaseConfirmationDialog.show(context,title:'Cancel Appointment?',message:'Doctor unavailable.\nPatient must book again.',confirmText:'Cancel booking',isDestructive:true);
    if(!ok||!mounted||busy)return;
    setState(()=>busy=true);
    try{await widget.controller.cancel(physicalId(widget.row,'appointment_id'));if(!mounted)return;MomEaseSnackBar.showSuccess(context,message:'Appointment cancelled.');Navigator.pop(context);}
    catch(e){if(mounted)await MomEaseErrorDialog.show(context,message:'Unable to cancel.\nPlease try again.');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Widget _followEditor()=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Follow-up Recommendations',style:TextStyle(color:_navy,fontSize:16,fontWeight:FontWeight.w700)),const SizedBox(height:10),Row(children:[for(final value in ['continued_monitoring','physical_clinic_visit'])Expanded(child:Padding(padding:const EdgeInsets.symmetric(horizontal:3),child:InkWell(onTap:busy?null:()=>setState(()=>type=value),borderRadius:BorderRadius.circular(14),child:Container(padding:const EdgeInsets.symmetric(vertical:16,horizontal:6),decoration:BoxDecoration(color:type==value?const Color(0xFFE9DFF7):const Color(0xFFF5EDF9),borderRadius:BorderRadius.circular(14),border:Border.all(color:type==value?const Color(0xFF8065A7):Colors.transparent)),child:Column(children:[Icon(value=='physical_clinic_visit'?Icons.local_hospital:Icons.monitor_heart,color:const Color(0xFF8065A7)),const SizedBox(height:8),Text(value=='physical_clinic_visit'?'Physical Visit':'Continued Monitoring',textAlign:TextAlign.center,style:const TextStyle(color:_navy,fontSize:12,fontWeight:FontWeight.w600))])))))]),if(type!=null)...[const SizedBox(height:12),TextFormField(controller:details,enabled:!busy,maxLength:3000,minLines:2,maxLines:4,decoration:InputDecoration(labelText:'Additional Notes (Optional)',border:OutlineInputBorder(borderRadius:BorderRadius.circular(12))))]]);
  Widget _field(String label,TextEditingController ctrl,int max)=>Padding(padding:const EdgeInsets.only(bottom:12),child:TextFormField(controller:ctrl,enabled:!busy,maxLines:4,maxLength:max,decoration:InputDecoration(labelText:label,helperText: 'One clear point per line. Include all important clinical details.',helperMaxLines:2,border:const OutlineInputBorder()),validator:(v)=>v==null||v.trim().isEmpty?'Required':null));
  Widget _line(String title,String value)=>Padding(padding:const EdgeInsets.only(bottom:14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(title,style:const TextStyle(color:_navy,fontWeight:FontWeight.w800)),const SizedBox(height:4),Text(value.isEmpty?'—':value,style:TextStyle(color:title.startsWith('Date')?const Color(0xFF8065A7):_navy,fontSize:14,fontWeight:title.startsWith('Date')||title.startsWith('Time')?FontWeight.w700:FontWeight.w400))]));
  @override Widget build(BuildContext context){if(widget.caregiver&&(sharedLoading||sharedRow==null))return Scaffold(backgroundColor:Colors.white,appBar:AppBar(backgroundColor:Colors.white,centerTitle:true,leading:IconButton(onPressed:()=>Navigator.maybePop(context),icon:const Icon(Icons.arrow_back_ios_new_rounded,color:_navy,size:22)),title:const Text('Appointment Details',style:TextStyle(color:_navy,fontSize:18,fontWeight:FontWeight.w800))),body:Center(child:sharedLoading?const CircularProgressIndicator(color:_pink):const Text('Appointment unavailable.')));final r=widget.caregiver?sharedRow!:widget.row;final completed=r['status']=='completed';final cancelled=r['status']=='cancelled';final started=!DateTime.parse(r['start_at'].toString()).isAfter(DateTime.now());return Scaffold(backgroundColor:Colors.white,appBar:AppBar(backgroundColor:Colors.white,surfaceTintColor:Colors.white,centerTitle:true,elevation:0,automaticallyImplyLeading:false,leading:IconButton(tooltip:'Back',icon:const Icon(Icons.arrow_back_ios_new_rounded,color:Color(0xFF17214A),size:22),onPressed:busy?null:()=>Navigator.maybePop(context)),title:const Text('Appointment Details',style:TextStyle(color:Color(0xFF17214A),fontSize:18,fontWeight:FontWeight.w800))),body:SafeArea(child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:640),child:Form(key:form,child:ListView(padding:const EdgeInsets.all(16),children:[
    Card(color:const Color(0xFFFFF7FB),elevation:0,child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[if(!widget.doctor&&r['status']=='confirmed')... [Center(child:Image.asset('assets/images/bunny/bunny_success_message.png',height:100,fit:BoxFit.contain,errorBuilder:(context,error,stack)=>const Icon(Icons.check_circle_outline,color:Color(0xFF117A72),size:48))),const SizedBox(height:8),const Text('Appointment confirmed',textAlign:TextAlign.center,style:TextStyle(color:_navy,fontSize:18,fontWeight:FontWeight.w800)),const SizedBox(height:14)],Row(children:[const Text('Status',style:TextStyle(color:_navy,fontWeight:FontWeight.w700)),const Spacer(),_statusLabel(physicalText(r,'status'))]),const SizedBox(height:14),_line(widget.doctor?'Patient':'Doctor',physicalText(r,widget.doctor?'patient_name':'doctor_name')),_line('Hospital',physicalText(r,'hospital_name')),_line('Date (MYT)',physicalTime(r['start_at']).split(' · ').first),_line('Time (MYT)',physicalTime(r['start_at']).split(' · ').last),_line('Address',physicalText(r,'address')),_line('Reason for consultation',physicalText(r,'reason')),if(!widget.doctor&&physicalText(r,'address').isNotEmpty)OutlinedButton(onPressed:()async{try{final uri=Uri.https('www.google.com','/maps/search/',{'api':'1','query':'${physicalText(r,'hospital_name')} ${physicalText(r,'address')}'});if(!await launchUrl(uri,mode:LaunchMode.externalApplication)&&mounted)MomEaseSnackBar.showError(context,message:'Unable to open Maps.');}catch(e){if(mounted)MomEaseSnackBar.showError(context,message:'Unable to open Maps.');}},child:const Text('Open Google Maps'))]))),
    if(completed)Card(color:Colors.white,child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[_line('Consultation Notes',physicalText(r,'consultation_notes')),_line('Medical Advice',physicalText(r,'medical_advice')),_line('Follow-Up',_follow(physicalText(r,'follow_up_type'))),if(physicalText(r,'follow_up_details').isNotEmpty)_line('Additional Notes',physicalText(r,'follow_up_details')),if(!widget.doctor&&!widget.caregiver&&r['follow_up_type']=='physical_clinic_visit')AppStyles.primaryActionButton(label:'Book Appointment',onPressed:()async{await Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>const PhysicalConsultationScreen()));})]))),
    if(widget.doctor&&!cancelled) Card(color: const Color(0xFFFFF7FB), elevation: 0, child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [const Text('Digital Pink Book', style: TextStyle(color: _navy, fontWeight: FontWeight.w800)), const SizedBox(height: 6), OutlinedButton.icon(onPressed: busy?null:()=>Navigator.push(context, MaterialPageRoute<void>(builder: (_)=>PinkBookScreen(doctor:true, appointmentId:physicalId(r,'appointment_id')))), icon: const Icon(Icons.menu_book_outlined), label: const Text('View Patient Clinical Profile')), if(started && (completed || r['status']=='confirmed')) OutlinedButton.icon(onPressed:busy?null:()=>Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>PinkBookScreen(doctor:true,appointmentId:physicalId(r,'appointment_id'),openRecords:true))),icon:const Icon(Icons.upload_file),label:const Text('Upload Health Record')), if(started) AppStyles.primaryActionButton(label:'Add / Amend Antenatal Record', onPressed:busy?null:()=>Navigator.push(context, MaterialPageRoute<void>(builder:(_)=>PinkBookScreen(doctor:true,appointmentId:physicalId(r,'appointment_id'),openEditor:true))))]))),
    if(cancelled)_line('Cancellation reason',physicalText(r,'cancellation_reason')),
    if(widget.doctor&&!completed&&!cancelled&&!started)OutlinedButton(onPressed:busy?null:_cancel,child:const Text('Cancel Appointment')),
    if(widget.doctor&&!completed&&!cancelled) ...[const SizedBox(height:12),if(!started)const Text('Consultation records can be saved after the appointment starts.')else ...[const Text('Consultation Record',style:TextStyle(color:_navy,fontSize:18,fontWeight:FontWeight.w800)),const SizedBox(height:12),_field('Consultation Notes',notes,5000),_field('Medical Advice',advice,5000),_followEditor(),const SizedBox(height:12),AppStyles.primaryActionButton(label:'Save & Complete',onPressed:busy||type==null?null:_save,isLoading:busy)]]
    ]))))));}
}
