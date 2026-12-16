import 'package:material_ui/material_ui.dart';
import '../../services/pregnancy_care_service.dart';
import '../../services/care_notification_service.dart';
import '../../controllers/physical_consultation_controller.dart';
import '../physical_consultation/physical_consultation_screen.dart';
import '../../widgets/snackbar.dart';
import '../../widgets/confirmation_dialog.dart';
import '../teleconsultation/teleconsultation_screen.dart';
import 'pregnant_profile_screen.dart';

const _navy=Color(0xFF19264B);
const _pink=Color(0xFFD91C78);
class PregnancyCareScreen extends StatefulWidget {
  const PregnancyCareScreen({super.key});
  @override State<PregnancyCareScreen> createState()=>_PregnancyCareScreenState();
}
class _PregnancyCareScreenState extends State<PregnancyCareScreen> {
  final api=PregnancyCareService();
  final appointments=PhysicalConsultationController();
  PregnancyCareData? data;
  DateTime? selectedDate;
  List<Map<String,dynamic>> bookings=[], caregivers=[];
  bool loading=true, bookingError=false, profileError=false, preferenceError=false, caregiverError=false, saving=false, sharing=false, fetching=false;
  late final String? uid;
  @override void initState(){super.initState();uid=api.db.auth.currentUser?.id;_load();}
  Future<void> _load() async {
    if(fetching || api.db.auth.currentUser?.id!=uid)return;
    fetching=true;
    PregnancyCareData? d;List<Map<String,dynamic>> b=[],cg=[];bool pe=false,be=false,se=false,ce=false,s=false;
    await Future.wait([
      () async {try{d=await api.load();}catch(_){pe=true;}}(),
      () async {try{b=await appointments.combinedAppointments();}catch(_){be=true;}}(),
      () async {try{s=await api.stageSharing();}catch(_){se=true;}}(),
      () async {try{cg=await api.caregivers();}catch(_){ce=true;}}(),
    ]);
    fetching=false;
    if(mounted&&api.db.auth.currentUser?.id==uid)setState((){data=d;selectedDate ??= d?.today;bookings=b;caregivers=cg;profileError=pe;bookingError=be;preferenceError=se;caregiverError=ce;sharing=s;loading=false;});
  }
  Future<void> _setSharing(bool value) async {
    if(saving||fetching||api.db.auth.currentUser?.id!=uid)return;setState(()=>saving=true);
    try{await api.setStageSharing(value);if(mounted)setState(()=>sharing=value);}
    catch(_){if(mounted)MomEaseSnackBar.showError(context,message:'Unable to save sharing preference.');}
    finally{if(mounted)setState(()=>saving=false);}
  }
  Future<void> _setAccess(Map<String,dynamic> caregiver,bool enabled) async {
    if(saving || fetching || api.db.auth.currentUser?.id!=uid)return;
    final id=caregiver['caregiver_user_id']?.toString()??'';
    final name=caregiver['full_name']?.toString()??'this caregiver';
    final yes=await MomEaseConfirmationDialog.show(context,
      title:enabled?'Grant Caregiver Access?':'Revoke Caregiver Access?',
      message:enabled?'Allow $name to access shared health readings, experimental risk assessments, pregnancy and appointment information under MomEase’s existing sharing rules, and receive pregnancy care reminders?':'Stop $name from receiving shared pregnancy care reminders and accessing information that requires this permission?',
      confirmText:enabled?'Grant Access':'Revoke Access',isDestructive:!enabled);
    if(!yes||!mounted||api.db.auth.currentUser?.id!=uid)return;
    setState(()=>saving=true);
    try{
      await api.setCaregiverPermission(id,enabled);
      if(!mounted)return;
      setState(()=>caregivers=caregivers.map((c)=>c['caregiver_user_id']?.toString()==id?{...c,'permission_granted':enabled}:c).toList());
      MomEaseSnackBar.showSuccess(context,message:enabled?'Caregiver access granted.':'Caregiver access revoked.');
      await _load();
    }catch(e){
      debugPrint('[PregnancyCare] event=permission_update_failed type=${e.runtimeType}');
      if(mounted)MomEaseSnackBar.showError(context,message:'Unable to change caregiver access.');
    }finally{if(mounted)setState(()=>saving=false);}
  }
  Future<void> _open(Map<String,dynamic> b) async {
    if(api.db.auth.currentUser?.id!=uid)return;
    await Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>b['appointment_type']=='Physical Consultation'
      ? PhysicalAppointmentDetailScreen(controller:appointments,row:b,doctor:false,caregiver:false)
      : TeleconsultationDetailScreen(booking:b,role:'pregnant_woman',onChange:_load)));
    if(mounted)await _load();
  }
  Widget _card(Widget child)=>Container(margin:const EdgeInsets.only(bottom:12),padding:const EdgeInsets.all(15),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(17),border:Border.all(color:const Color(0xFFF0E8EF))),child:child);
  Widget _heading(String text)=>Padding(padding:const EdgeInsets.only(top:8,bottom:10),child:Text(text,style:const TextStyle(color:_navy,fontSize:16,fontWeight:FontWeight.w800)));
  Widget _booking(Map<String,dynamic> b,{bool instructions=false}){
    final start=DateTime.tryParse(b['start_at']?.toString()??'');
    return _card(ListTile(contentPadding:EdgeInsets.zero,leading:Icon(instructions?Icons.assignment_outlined:Icons.calendar_month_outlined,color:_pink),
      title:Text(b['doctor_name']?.toString()??'Doctor',style:const TextStyle(color:_navy,fontWeight:FontWeight.w700)),
      subtitle:Text('${start==null?'Date unavailable':CareNotificationService.displayTime(start)}\n${b['appointment_type'] ?? 'Consultation'}${instructions?' · View instructions':''}'),
      trailing:const Icon(Icons.chevron_right_rounded,color:_navy),onTap:()=>_open(b)));
  }
  @override Widget build(BuildContext context){
    if (api.db.auth.currentUser?.id != uid || uid == null) return const Scaffold(body:Center(child:Text('Please sign in again.')));
    final d=data;
    final upcoming=bookings.where((b)=>b['status']=='confirmed'&&(DateTime.tryParse(b['start_at']?.toString()??'')?.isAfter(DateTime.now())??false)).toList()..sort((a,b)=>DateTime.parse(a['start_at'].toString()).compareTo(DateTime.parse(b['start_at'].toString())));
    final completed=bookings.where((b)=>b['status']=='completed').toList()..sort((a,b)=>DateTime.parse(b['start_at'].toString()).compareTo(DateTime.parse(a['start_at'].toString())));
    final now=CareNotificationService.malaysiaTime(DateTime.now());
    final initial=selectedDate??d?.today??DateTime.utc(now.year,now.month,now.day);
    final selected=DateTime.utc(initial.year,initial.month,initial.day);
    final estimated=d?.due==null?null:280-d!.due!.difference(selected).inDays;
    final dayBookings=bookings.where((b){
      final start=DateTime.tryParse(b['start_at']?.toString()??'');
      if(start==null)return false;
      final myt=CareNotificationService.malaysiaTime(start);
      return myt.year==selected.year&&myt.month==selected.month&&myt.day==selected.day;
    }).toList();
    return Scaffold(backgroundColor:const Color(0xFFF9F7FB),appBar:AppBar(backgroundColor:Colors.white,foregroundColor:_navy,centerTitle:true,leading:IconButton(icon:const Icon(Icons.chevron_left_rounded,size:28),onPressed:()=>Navigator.maybePop(context)),title:const Text('Pregnancy Care',style:TextStyle(color:_navy,fontSize:18,fontWeight:FontWeight.w800))),
      body:loading?const Center(child:CircularProgressIndicator(color:_pink)):RefreshIndicator(onRefresh:_load,child:ListView(physics:const AlwaysScrollableScrollPhysics(),padding:const EdgeInsets.all(16),children:[
        _heading('Pregnancy Calendar'),
        _card(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          if(profileError)const Text('Unable to load pregnancy profile. Pull down to retry.') else ...[
            Text(d?.weeksLabel??'Pregnancy stage unavailable',style:const TextStyle(color:Color(0xFF743D92),fontSize:23,fontWeight:FontWeight.w800)),
            Text(d?.stage??'Not available',style:const TextStyle(color:Color(0xFF743D92),fontWeight:FontWeight.w600)),
            const SizedBox(height:12),if(d?.progress!=null)LinearProgressIndicator(value:d!.progress,color:_pink,backgroundColor:const Color(0xFFF7D7E9)),
            const SizedBox(height:12),Text('Expected Delivery Date: ${PregnancyCareData.dateLabel(d?.due)}',style:const TextStyle(color:_navy,fontWeight:FontWeight.w700)),
            if(d?.remaining!=null)Text(d!.remaining!>=0?'${d.remaining} days until estimated due date':'${-d.remaining!} days since estimated due date'),
            const SizedBox(height:8),const Text('Pregnancy dates are estimates, not a medical assessment.',style:TextStyle(fontSize:11,color:Color(0xFF77717E))),
            TextButton(onPressed:()async{await Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>const PregnantProfileScreen()));if(mounted)await _load();},child:const Text('Manage pregnancy profile',style:TextStyle(color:_pink))),
          ],
        ])),
        _card(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          SizedBox(height:320,child:CalendarDatePicker(initialDate:DateTime(initial.year,initial.month,initial.day),firstDate:DateTime(now.year-2),lastDate:DateTime(now.year+2,12,31),onDateChanged:(day){
            if(mounted)setState(()=>selectedDate=DateTime.utc(day.year,day.month,day.day));
          })),
          const Divider(),
          Text(PregnancyCareData.dateLabel(selected),style:const TextStyle(color:_navy,fontWeight:FontWeight.w800)),
          const SizedBox(height:5),
          if(d?.due==selected)const Text('Estimated due date',style:TextStyle(color:_pink,fontWeight:FontWeight.w700)),
          Text(estimated==null||estimated<0||estimated>294?'Pregnancy stage unavailable for this date.':'Estimated week ${estimated~/7}, day ${estimated%7}',style:const TextStyle(color:Color(0xFF77717E),fontSize:12)),
          if(bookingError)const Text('Unable to load appointments. Pull down to retry.'),
          if(!bookingError && dayBookings.isEmpty)const Text('No appointments on this date.'),
          if(!bookingError)for(final b in dayBookings)ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.calendar_today_outlined,color:_pink),title:Text(b['doctor_name']?.toString()??'Doctor'),subtitle:Text("${b['appointment_type']} · ${b['status']=='completed'?'Completed':'Confirmed'}\n${CareNotificationService.displayTime(DateTime.parse(b['start_at'].toString()))}"),trailing:const Icon(Icons.chevron_right),onTap:()=>_open(b)),
        ])),
        _card(SwitchListTile(contentPadding:EdgeInsets.zero,activeThumbColor:_pink,title:const Text('Share weekly pregnancy updates',style:TextStyle(color:_navy,fontWeight:FontWeight.w700)),subtitle:Text(preferenceError?'Sharing preference unavailable. Pull down to retry.':'Send weekly stage updates to caregivers with granted access.'),value:sharing,onChanged:saving||fetching||preferenceError?null:_setSharing)),
        _heading('Caregiver Access'),
        _card(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Text('Only caregivers with granted access can view shared health readings and screening results, and receive non-emergency pregnancy and appointment reminders.',style:TextStyle(color:Color(0xFF77717E),fontSize:12,height:1.4)),
          const SizedBox(height:8),
          if(caregiverError)const Text('Unable to load caregivers. Pull down to retry.')
          else if(caregivers.isEmpty)const Text('No active linked caregivers.')
          else for(final c in caregivers)SwitchListTile(contentPadding:EdgeInsets.zero,
            title:Text(c['full_name']?.toString()??'Caregiver',style:const TextStyle(color:_navy,fontWeight:FontWeight.w600)),
            subtitle:Text(c['permission_granted']==true?'Access granted':'Access not granted'),
            value:c['permission_granted']==true,activeThumbColor:_pink,onChanged:saving||fetching?null:(v)=>_setAccess(c,v)),
        ])),
        _heading('Upcoming Appointments'),
        if(bookingError)_card(const Text('Unable to load appointments.')) else if(upcoming.isEmpty)_card(const Text('No upcoming appointments.')) else for(final b in upcoming)_booking(b),
        _heading('Doctor Instructions'),
        if(bookingError)_card(const Text('Unable to load doctor instructions.')) else if(completed.isEmpty)_card(const Text('No completed consultation instructions yet.')) else for(final b in completed)_booking(b,instructions:true),
      ])));
  }
}
