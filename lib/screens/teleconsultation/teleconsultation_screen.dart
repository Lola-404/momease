import '../../widgets/appointment_summary_card.dart';
import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../services/teleconsultation/teleconsultation_service.dart';
import '../../services/physical_consultation_service.dart';
import '../../widgets/snackbar.dart';
import '../../widgets/error_dialog.dart';
import '../../widgets/success_dialog.dart';
import '../../widgets/confirmation_dialog.dart';
import '../physical_consultation/physical_consultation_screen.dart';

const _pink = Color(0xFFE84494);
const _navy = Color(0xFF132046);
const _muted = Color(0xFF756C7A);
const _purple = Color(0xFF7E5FA8);

String _time(Object? raw) {
  final dt = DateTime.tryParse(raw?.toString() ?? '')?.toLocal();
  if (dt == null) return '--';
  final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
  return '${dt.day}/${dt.month}/${dt.year}  $h:${dt.minute.toString().padLeft(2, '0')} ${dt.hour < 12 ? 'AM' : 'PM'}';
}
int _id(Map<String,dynamic> row) => (row['id'] as num).toInt();
String _s(Map<String,dynamic> row, String key, [String fallback='']) => row[key]?.toString() ?? fallback;

class TeleconsultationScreen extends StatefulWidget {
  const TeleconsultationScreen({super.key});
  @override
  State<TeleconsultationScreen> createState() => _TeleconsultationScreenState();
}

class _TeleconsultationScreenState extends State<TeleconsultationScreen> {
  final api = TeleconsultationService();
  String? _role, _error;
  bool _loading = true, _busy = false;
  List<Map<String,dynamic>> _slots = [], _bookings = [];
  List<Map<String,dynamic>> _directory=[];
  bool _directoryLoaded=false;
  int? _selectedDoctor;
  int _page = 0;
  DateTime? _filterDay;
  String _doctorQuery='';
  String _speciality='All Specialisations';
  bool _newestFirst=false;
  String _bookingFilter='All';


  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    if (!mounted) return;
    setState(() { _loading=true; _error=null; });
    try {
      final role = await api.role();
      final result = await Future.wait([api.slots(),api.bookings()]);
      List<Map<String,dynamic>> directory=[];
      bool directoryLoaded=false;
      if(role=='pregnant_woman'){
        try{directory=await PhysicalConsultationService().doctors();directoryLoaded=true;}
        catch(e){api.log('doctor_directory_unavailable',code:e.runtimeType);}
      }
      if (!mounted) return;
      setState(() { _role=role;_slots=result[0];_bookings=result[1];_directory=directory;_directoryLoaded=directoryLoaded;if(_selectedDoctor!=null&&!_slots.any((r)=>r['doctor_id']==_selectedDoctor&&_bookableOnline(r)))_selectedDoctor=null;_loading=false; });
    } catch (e) {
      api.log('load_failed',code:e.runtimeType);
      if (mounted) setState(() { _loading=false; _error='Unable to load teleconsultation. Check database migration, access permissions, and network.'; });
    }
  }

  Future<void> _action(Future<void> Function() callback, {String? success}) async {
    if (_busy) return;
    setState(() => _busy=true);
    try {
      await callback();
      if (!mounted) return;
      if (success!=null) MomEaseSnackBar.showSuccess(context,message:success);
      await _load();
    } on FormatException catch(e) {
      if (mounted) MomEaseSnackBar.showError(context,message:e.message);
    } catch(e) {
      api.log('action_failed',code:e.runtimeType);
      if (mounted) await MomEaseErrorDialog.show(context,message:_safeError(e));
    } finally { if (mounted) setState(()=>_busy=false); }
  }
  String _safeError(Object e) {
    if (e is FormatException) return e.message;
    if (e is StateError) return e.message;
    // Database errors can contain sensitive context: do not surface raw database text.
    return 'Unable to complete action.\nPlease try again.';
  }
  Future<bool> _confirm(String text) => MomEaseConfirmationDialog.show(
    context,title:'Confirm Action',message:text,confirmText:'Confirm');

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor:Colors.white,
    appBar: AppBar(backgroundColor:Colors.white,surfaceTintColor:Colors.white,centerTitle:true,elevation:0,automaticallyImplyLeading:false,
      leading:IconButton(tooltip:'Back',icon:const Icon(Icons.arrow_back_ios_new_rounded,color:Color(0xFF17214A),size:22),onPressed:()=>Navigator.maybePop(context)),
      title:const Text('Teleconsultation',style:TextStyle(fontWeight:FontWeight.w800,color:_navy,fontSize:19))),
    body:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:640),child:
      _loading?const Center(child:CircularProgressIndicator(color:_pink)):
      _error!=null?Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(_error!,textAlign:TextAlign.center),const SizedBox(height:14),OutlinedButton(onPressed:_load,child:const Text('Retry'))]))):
      Column(children:[
        if (_role!='caregiver') Padding(
          padding:const EdgeInsets.fromLTRB(16,14,16,12),
          child:Container(height:54,
            decoration:BoxDecoration(border:Border.all(color:const Color(0xFF928695)),
              borderRadius:BorderRadius.circular(18)),
            child:Row(children:[
              Expanded(child:_tabButton(0,_role=='doctor'?'My Schedule':'Find a Doctor')),
              Expanded(child:_tabButton(1,_role=='doctor'?'Bookings':'My Appointments')),
            ]))),
        Expanded(child:RefreshIndicator(onRefresh:_load,child:ListView(physics:const AlwaysScrollableScrollPhysics(),padding:const EdgeInsets.fromLTRB(16,8,16,30),children:[
          if (_page==0) ..._firstPage() else ..._bookingsPage(),
        ]))),
      ]))),

  );

  String _scheduleFilter='All';
  Widget _tabButton(int index,String label)=>InkWell(
    onTap:()=>setState((){_page=index;_filterDay=null;}),
    borderRadius:BorderRadius.circular(17),
    child:Container(height:52,alignment:Alignment.center,
      decoration:BoxDecoration(
        color:_page==index?const Color(0xFFE9DFF7):Colors.transparent,
        borderRadius:BorderRadius.circular(17)),
      child:Text(label,maxLines:1,overflow:TextOverflow.ellipsis,
        style:TextStyle(fontSize:14,color:_navy,
          fontWeight:_page==index?FontWeight.w800:FontWeight.w600))));

  String _slotState(Map<String,dynamic> slot){
    if(slot['reserved']!=true)return 'Available';
    final entries=_bookings.where((b)=>b['slot_id']==slot['id']);
    if(entries.any((b)=>['confirmed','completed'].contains(_s(b,'status')))){
      return 'Confirmed';
    }
    return 'On Hold';
  }
  Widget _filters()=>SingleChildScrollView(scrollDirection:Axis.horizontal,
    child:Row(children:[for(final label in const ['All','Available','On Hold','Confirmed'])
      Padding(padding:const EdgeInsets.only(right:7),
        child:ChoiceChip(label:Text(label),selected:label==_scheduleFilter,
          showCheckmark:false,visualDensity:VisualDensity.compact,
          padding:const EdgeInsets.symmetric(horizontal:5,vertical:2),
          shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(10),
            side:BorderSide(color:label==_scheduleFilter
              ?const Color(0xFFE9A2C7):const Color(0xFFE5DCE5))),
          backgroundColor:const Color(0xFFFFF9FC),
          selectedColor:const Color(0xFFF8E4EF),
          labelStyle:TextStyle(color:label==_scheduleFilter?_pink:_navy,
            fontWeight:label==_scheduleFilter?FontWeight.w700:FontWeight.w500,fontSize:12),
          onSelected:(_)=>setState(()=>_scheduleFilter=label))) ]));

  // Equal-width Date / Sort controls. A historical date is allowed for viewing,
  // but past availability cannot be edited or removed.
  Widget _sortAndDateControls({required bool isDoctor}) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: _filterControl(
        label: 'Date',
        icon: Icons.calendar_today_outlined,
        value: _filterDay == null
            ? 'All Dates'
            : '${_filterDay!.day.toString().padLeft(2, '0')}/${_filterDay!.month.toString().padLeft(2, '0')}/${_filterDay!.year}',
        onTap: () async {
          final now = DateTime.now();
          final chosen = await showDatePicker(
            context: context,
            initialDate: _filterDay ?? now,
            firstDate: DateTime(2020, 1, 1),
            lastDate: now.add(const Duration(days: 365)),
          );
          if (chosen != null && mounted) {
            setState(() => _filterDay = chosen);
          }
        },
        onClear: _filterDay == null ? null : () => setState(() => _filterDay = null),
      )),
      const SizedBox(width: 10),
      Expanded(child: _filterControl(
        label: 'Sort',
        value: _newestFirst ? 'Latest First' : 'Earliest First',
        onTap: () => setState(() => _newestFirst = !_newestFirst),
        showDropdown: true,
      )),
    ]),
  );

  Widget _filterControl({
    required String label,
    required String value,
    required VoidCallback onTap,
    IconData? icon,
    VoidCallback? onClear,
    bool showDropdown = false,
  }) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Padding(
      padding: const EdgeInsets.only(left: 3, bottom: 5),
      child: Text(label, style: const TextStyle(
        color: _muted, fontSize: 11, fontWeight: FontWeight.w600)),
    ),
    Material(
      color: const Color(0xFFFFF9FC),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: const BorderSide(color: Color(0xFFE5DCE5)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: onTap,
        child: SizedBox(
          width: double.infinity,
          height: 46,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(children: [
              if (icon != null) ...[
                Icon(icon, size: 17, color: _purple),
                const SizedBox(width: 7),
              ],
              Expanded(child: Text(value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: _navy,
                  fontSize: 12, fontWeight: FontWeight.w600))),
              if (onClear != null)
                IconButton(
                  tooltip: 'Clear date filter',
                  constraints: const BoxConstraints(minWidth: 30, minHeight: 36),
                  padding: EdgeInsets.zero,
                  onPressed: onClear,
                  icon: const Icon(Icons.close_rounded, size: 17, color: _muted),
                )
              else if (showDropdown)
                const Icon(Icons.keyboard_arrow_down_rounded,
                  size: 20, color: _purple),
            ]),
          ),
        ),
      ),
    ),
  ]);
  bool _matchesDay(Map<String,dynamic> row){
    if(_filterDay==null)return true;
    final dt=DateTime.tryParse(_s(row,'start_at'))?.toUtc().add(const Duration(hours:8));
    return dt!=null&&dt.year==_filterDay!.year&&dt.month==_filterDay!.month&&dt.day==_filterDay!.day;
  }
  bool _bookableOnline(Map<String,dynamic> r){
    final start=DateTime.tryParse(_s(r,'start_at'));
    return r['reserved']!=true&&start!=null&&start.isAfter(DateTime.now().add(const Duration(minutes:30)))&&(!_directoryLoaded||_directory.any((d)=>d['doctor_id']==r['doctor_id']));
  }
  String _availableCount(int n)=>n==0?'No available slots':'$n available ${n==1?'slot':'slots'}';
  bool _doctorMatches(Map<String,dynamic> r)=>
    (_doctorQuery.isEmpty||_s(r,'doctor_name').toLowerCase().contains(_doctorQuery))&&
    (_speciality=='All Specialisations'||_s(r,'specialisation')==_speciality);
  Widget _doctorAvailability(){
    final doctors=<int,Map<String,dynamic>>{};
    for(final r in (_directoryLoaded?_directory:_slots)){
      if(r['doctor_id'] is num)doctors[(r['doctor_id'] as num).toInt()]=r;
    }
    final entries=doctors.entries.where((e){
      final count=_slots.where((r)=>r['doctor_id']==e.key&&_bookableOnline(r)).length;
      return count>0&&_doctorMatches(e.value);
    }).toList()..sort((a,b)=>_s(a.value,'doctor_name').compareTo(_s(b.value,'doctor_name')));
    final selectedSlots=_slots.where((r)=>_bookableOnline(r)&&_doctorMatches(r)&&(_selectedDoctor==null||r['doctor_id']==_selectedDoctor));
    return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const _Heading('Select Doctor'),
      
      for(final e in entries)Builder(builder:(context){
        final count=_slots.where((r)=>r['doctor_id']==e.key&&_bookableOnline(r)).length;
        final selected=_selectedDoctor==e.key;
        return _card(ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.medical_services_outlined,color:_pink),title:Text(_s(e.value,'doctor_name'),style:const TextStyle(color:_navy,fontWeight:FontWeight.w700)),subtitle:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(_s(e.value,'hospital_name'),style:const TextStyle(color:_muted,fontSize:12)),Text(_availableCount(count),style:const TextStyle(color:Color(0xFF23734D),fontWeight:FontWeight.w700))]),trailing:Icon(selected?Icons.check_circle:Icons.chevron_right,color:selected?_pink:_muted),selected:selected,onTap:()=>setState((){_selectedDoctor=selected?null:e.key;_filterDay=null;})));
      }),
      if(entries.isEmpty)const Padding(padding:EdgeInsets.symmetric(vertical:8),child:Text('No doctors are available right now.',style:TextStyle(color:_muted))),
      const SizedBox(height:8),
      if(_selectedDoctor!=null)Text(_availableCount(selectedSlots.length),style:const TextStyle(color:_navy,fontWeight:FontWeight.w700)),const SizedBox(height:8),
    ]);
  }
  Widget _doctorSearchControls(){
    final specialities={'All Specialisations',...(_directoryLoaded?_directory:_slots).map((s)=>_s(s,'specialisation')).where((x)=>x.trim().isNotEmpty)}.toList()..sort();
    return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      TextField(style:const TextStyle(fontSize:14,color:_navy),onChanged:(v)=>setState((){_doctorQuery=v.trim().toLowerCase();_selectedDoctor=null;}),
        decoration:InputDecoration(suffixIcon:const Icon(Icons.search_rounded,color:_purple,size:21),
        hintText:'Search doctor name',hintStyle:const TextStyle(fontSize:13,color:_muted),isDense:true,filled:true,fillColor:const Color(0xFFF7F4F8),contentPadding:const EdgeInsets.symmetric(horizontal:18,vertical:13),
        border:OutlineInputBorder(borderRadius:BorderRadius.circular(28),borderSide:BorderSide.none),enabledBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(28),borderSide:const BorderSide(color:Color(0xFFE9E0EA))),focusedBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(28),borderSide:const BorderSide(color:_purple)))),
      const SizedBox(height:9),
      if(specialities.length>2)DropdownButtonFormField<String>(initialValue:specialities.contains(_speciality)?_speciality:'All Specialisations',
        isExpanded:true,decoration:InputDecoration(labelText:'Specialisation',isDense:true,
        border:OutlineInputBorder(borderRadius:BorderRadius.circular(14))),
        items:[for(final v in specialities)DropdownMenuItem(value:v,child:Text(v,overflow:TextOverflow.ellipsis))],
        onChanged:(v)=>setState((){_speciality=v??'All Specialisations';_selectedDoctor=null;})),
      const SizedBox(height:9),
    ]);
  }

  String _clock(Object? raw){
    final d=DateTime.tryParse(raw.toString())?.toUtc().add(const Duration(hours:8));
    if(d==null)return '—';
    return '${d.hour%12==0?12:d.hour%12}:${d.minute.toString().padLeft(2,'0')} ${d.hour<12?'AM':'PM'}';
  }
  String _date(Object? raw){
    final d=DateTime.tryParse(raw.toString())?.toUtc().add(const Duration(hours:8));
    if(d==null)return '—';
    return '${d.day}/${d.month}/${d.year}';
  }
  List<Widget> _doctorSchedule(){
    final rows=_slots.where((r)=>r['reserved']!=true&&_matchesDay(r)&&(DateTime.tryParse(_s(r,'start_at'))?.isAfter(DateTime.now())??false)).toList()..sort((a,b)=>_newestFirst?_s(b,'start_at').compareTo(_s(a,'start_at')):_s(a,'start_at').compareTo(_s(b,'start_at')));
    return [_primary('＋ Set Availability',_busy?null:_addSlot),const SizedBox(height:14),_sortAndDateControls(isDoctor:true),const _Heading('Available time slots'),const SizedBox(height:10),if(rows.isEmpty)_empty('No available time slots.'),for(int i=0;i<rows.length;i++)...[if(i==0||_date(rows[i]['start_at'])!=_date(rows[i-1]['start_at']))Padding(padding:const EdgeInsets.only(bottom:8,top:4),child:Text(_date(rows[i]['start_at']),style:const TextStyle(color:_purple,fontWeight:FontWeight.w700,fontSize:13))),_card(Row(children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('${_clock(rows[i]['start_at'])} – ${_clock(rows[i]['end_at'])}',style:const TextStyle(color:_navy,fontSize:14,fontWeight:FontWeight.w700)),const SizedBox(height:4),const Text('Available',style:TextStyle(color:Color(0xFF23734D),fontSize:12))])),IconButton(tooltip:'Remove slot',onPressed:_busy?null:()async{final id=_id(rows[i]);if(await MomEaseConfirmationDialog.show(context,title:'Remove Availability?',message:'Remove this time slot?',confirmText:'Remove',isDestructive:true)&&mounted)await _action(()=>api.removeSlot(id),success:'Slot removed.');},icon:const Icon(Icons.delete_outline,color:_pink))]))]];
  }
  List<Widget> _doctorBookings(){
    final active=_bookings.where((b)=>_s(b,'status')=='confirmed').toList()..sort((a,b)=>_s(a,'start_at').compareTo(_s(b,'start_at')));
    final history=_bookings.where((b)=>_s(b,'status')=='completed'||(_s(b,'status')=='cancelled'&&b['paid_at']!=null)).toList()..sort((a,b)=>_s(b,'start_at').compareTo(_s(a,'start_at')));
    Widget card(Map<String,dynamic> b)=>AppointmentSummaryCard(
      name:_s(b,'patient_name','Patient'),startAt:b['start_at'],endAt:b['end_at'],
      subtitle:'Online consultation',status:_s(b,'status'),
      onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>TeleconsultationDetailScreen(booking:b,role:'doctor',onChange:_load))));
    return [const _Heading('Upcoming Appointments'),const SizedBox(height:10),if(active.isEmpty)_empty('No upcoming appointments'),for(final b in active)card(b),const _Heading('Appointment History'),const SizedBox(height:10),if(history.isEmpty)_empty('No appointment history'),for(final b in history)card(b)];
  }
  List<Widget> _firstPage(){
    if(_role=='caregiver')return _bookingsPage();
    final isDoctor=_role=='doctor';
    if(isDoctor)return _doctorSchedule();
    final items=_slots.where((item){
      if(!isDoctor && (!_bookableOnline(item)||_selectedDoctor==null||item['doctor_id']!=_selectedDoctor))return false;
      if(!_matchesDay(item))return false;
      if(isDoctor && _filterDay==null) {
        final start=DateTime.tryParse(_s(item,'start_at'));
        if(start==null || !start.isAfter(DateTime.now()))return false;
      }
      if(!isDoctor && _doctorQuery.isNotEmpty &&
          !_s(item,'doctor_name').toLowerCase().contains(_doctorQuery)) {
        return false;
      }
      if(!isDoctor && _speciality!='All Specialisations' &&
          _s(item,'specialisation')!=_speciality) {
        return false;
      }
      return !isDoctor||_scheduleFilter=='All'||_slotState(item)==_scheduleFilter;
    }).toList()..sort((a,b){
      final x=DateTime.tryParse(_s(a,'start_at'));
      final y=DateTime.tryParse(_s(b,'start_at'));
      final cmp=(x??DateTime(1970)).compareTo(y??DateTime(1970));
      return _newestFirst?-cmp:cmp;
    });
    return [
      _Heading(isDoctor?'Teleconsultation Schedule':'Available Teleconsultations'),
      const SizedBox(height:10),
      if(isDoctor)...[_filters(),const SizedBox(height:10)]
      else ...[_doctorSearchControls(),_doctorAvailability()],
      if(isDoctor)_sortAndDateControls(isDoctor:isDoctor),
      if(items.isEmpty&&(isDoctor||_selectedDoctor!=null))_empty(isDoctor?'No matching time slots.':'No available online consultation slots.'),
      for(final slot in items)_card(Column(
        crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[Expanded(child:Text(isDoctor
          ? _time(slot['start_at'])
          : _s(slot,'doctor_name','Doctor'),
          style:const TextStyle(color:_navy,fontSize:16,fontWeight:FontWeight.w800))),
          if(isDoctor)Container(padding:const EdgeInsets.symmetric(horizontal:9,vertical:5),
            decoration:BoxDecoration(borderRadius:BorderRadius.circular(12),
              color:_slotState(slot)=='Confirmed'?const Color(0xFFDFF3E4):
                _slotState(slot)=='On Hold'?const Color(0xFFFFF0D4):const Color(0xFFEDE4F7)),
            child:Text(_slotState(slot),style:TextStyle(fontSize:11,
              color:_slotState(slot)=='Confirmed'?const Color(0xFF1A7742):
              _slotState(slot)=='On Hold'?const Color(0xFF98661F):_purple))),
        ]),
        const SizedBox(height:5),
        if(!isDoctor)Text('${_s(slot,'specialisation')} · ${_s(slot,'hospital_name')}',
          style:const TextStyle(color:_muted,fontSize:12)),
        const SizedBox(height:11),
        if(!isDoctor)_detail(Icons.calendar_today_outlined,_time(slot['start_at'])),
        const SizedBox(height:7),
        _detail(Icons.videocam_outlined,'Online Consultation · 1 hour'),
        if(isDoctor && _slotState(slot)=='Confirmed') ...[
          const SizedBox(height:7),
          _detail(Icons.person_outline,'Patient: ${_patientForSlot(slot)}'),
        ],
        const SizedBox(height:12),
        if(isDoctor)Align(alignment:Alignment.centerRight,
          child:OutlinedButton.icon(
            onPressed:(_busy||slot['reserved']==true||
              !(DateTime.tryParse(_s(slot,'start_at'))?.isAfter(DateTime.now())??false))?null:()async{
              if(await MomEaseConfirmationDialog.show(context,
                  title:'Remove Availability?',message:'Remove this available time slot?',
                  confirmText:'Remove',isDestructive:true)){
                await _action(()=>api.removeSlot(_id(slot)),success:'Slot removed.');
              }
            },icon:Icon(slot['reserved']==true?Icons.lock_outline:Icons.delete_outline),
            label:Text(slot['reserved']==true?'Reserved':
              !(DateTime.tryParse(_s(slot,'start_at'))?.isAfter(DateTime.now())??false)
                ?'Past Slot':'Remove Slot')))
        else _primary('Book Teleconsultation',_busy?null:()=>_bookSlot(slot)),
      ])),
    ];
  }

  String _patientForSlot(Map<String,dynamic> slot){
    for(final b in _bookings){
      if(b['slot_id']==slot['id'] && ['confirmed','completed'].contains(_s(b,'status'))){
        return _s(b,'patient_name','Patient');
      }
    }
    return 'Booked patient';
  }

  List<Widget> _bookingsPage() {
    if(_role=='doctor')return _doctorBookings();
    final items = _bookings.where((b){
      if(_role!='doctor'&&_role!='caregiver'&&b['status']=='cancelled'&&_bookingFilter=='All')return false;
      if(!_matchesDay(b))return false;
      if(_bookingFilter=='All')return true;
      final status=_s(b,'status');
      if(_bookingFilter=='Upcoming')return status=='confirmed';
      if(_bookingFilter=='Pending')return status=='pending_payment'||status=='processing_payment';
      if(_bookingFilter=='Completed')return status=='completed';
      if(_bookingFilter=='Cancelled')return status=='cancelled';
      return true;
    }).toList()..sort((a,b){
      final x=DateTime.tryParse(_s(a,'start_at'));
      final y=DateTime.tryParse(_s(b,'start_at'));
      final cmp=(x??DateTime(1970)).compareTo(y??DateTime(1970));
      return _newestFirst?-cmp:cmp;
    });
    return [const _Heading('My Appointments'),const SizedBox(height:10),
      SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(children:[
        for(final choice in const ['All','Upcoming','Pending','Completed','Cancelled'])
          Padding(padding:const EdgeInsets.only(right:7),child:ChoiceChip(label:Text(choice),
            selected:_bookingFilter==choice,selectedColor:const Color(0xFFF8DEEF),
            onSelected:(_)=>setState(()=>_bookingFilter=choice))),
      ])),const SizedBox(height:9),_sortAndDateControls(isDoctor:_role=='doctor'),
      if(items.isEmpty)_empty('No matching teleconsultation appointments.'),
      for(final b in items)AppointmentSummaryCard(
        name:_s(b,'doctor_name','Doctor'),startAt:b['start_at'],
        subtitle:_s(b,'hospital_name'),status:_s(b,'status'),
        onTap:()=>Navigator.push(context,MaterialPageRoute(
          builder:(_)=>TeleconsultationDetailScreen(booking:b,role:_role!,onChange:_load)))),
    ];
  }

  Future<void> _addSlot()async{
    final result=await showDialog<Map<String,List<int>>>(context:context,
      builder:(_)=>_BulkAvailabilityDialog(existingSlots:_slots));
    if(result!=null&&result.isNotEmpty&&mounted){
      await _action(()=>api.addSchedule(result),success:'Availability saved.');
    }
  }

  Future<void> _bookSlot(Map<String,dynamic> slot) async {
    double amount;
    try{amount=await api.price();}catch(e){
      if(mounted) {
        MomEaseSnackBar.showError(context,
        message:'Unable to load the consultation fee. Please retry.');
      }
      return;
    }
    if(!mounted)return;
    if(!await MomEaseConfirmationDialog.show(context,title:'Confirm Booking',
       message:'${_time(slot['start_at'])}\nConsultation Fee: RM ${amount.toStringAsFixed(2)}\nPay within 15 minutes to confirm.',
       confirmText:'Continue')) {
      return;
    }
    int? bookingId;
    await _action(() async {
      bookingId=await api.holdSlot(_id(slot));
    });
    if(!mounted)return;
    if(bookingId==null){await _load();return;}
    await _load();
    if(!mounted)return;
    final matches=_bookings.where((e)=>_id(e)==bookingId).toList();
    if(matches.isNotEmpty){
      await Navigator.push(context,MaterialPageRoute(builder:(_)=>TeleconsultationDetailScreen(
        booking:matches.first,role:'pregnant_woman',onChange:_load)));
      if(mounted)await _load();
    }
  }
}

String _bookingTimeRange(Map<String,dynamic> b){
  final a=DateTime.tryParse(_s(b,'start_at'))?.toLocal();
  final z=DateTime.tryParse(_s(b,'end_at'))?.toLocal();
  if(a==null)return '--';
  String fmt(DateTime v)=>'${v.hour.toString().padLeft(2,'0')}:${v.minute.toString().padLeft(2,'0')}';
  return '${a.day}/${a.month}/${a.year}  ${fmt(a)} – ${z==null?'--':fmt(z)}';
}

class _BulkAvailabilityDialog extends StatefulWidget {
  const _BulkAvailabilityDialog({required this.existingSlots});
  final List<Map<String,dynamic>> existingSlots;
  @override
  State<_BulkAvailabilityDialog> createState()=>_BulkAvailabilityDialogState();
}

class _BulkAvailabilityDialogState extends State<_BulkAvailabilityDialog>{
  DateTime start=DateTime.now().add(const Duration(days:1));
  DateTime end=DateTime.now().add(const Duration(days:3));
  DateTime? focused;
  int fromHour=10,toHour=15;
  bool multiple=false;
  bool editingExceptions=false;
  bool reviewing=false;
  final Set<String> exclusions={};

  String key(DateTime d,int h)=>'${d.year}-${d.month}-${d.day}-$h';
  String fmt(DateTime d)=>'${d.day.toString().padLeft(2,'0')}/${d.month.toString().padLeft(2,'0')}/${d.year}';
  String slotLabel(int h)=>'${h.toString().padLeft(2,'0')}:00 – ${(h+1).toString().padLeft(2,'0')}:00';
  List<DateTime> get days {
    final first=DateTime(start.year,start.month,start.day);
    final last=multiple?DateTime(end.year,end.month,end.day):first;
    final n=last.difference(first).inDays;
    if(n<0||n>30)return [];
    return [for(var i=0;i<=n;i++)first.add(Duration(days:i))];
  }
  List<int> get hours=>[for(var h=fromHour;h<toHour;h++)if(h!=12)h];
  bool existing(DateTime d,int h)=>widget.existingSlots.any((slot){
    final a=DateTime.tryParse(_s(slot,'start_at'))?.toLocal();
    return a!=null&&a.year==d.year&&a.month==d.month&&a.day==d.day&&a.hour==h;
  });
  bool past(DateTime d,int h)=>DateTime(d.year,d.month,d.day,h).isBefore(DateTime.now().add(const Duration(hours:1)));
  bool eligible(DateTime d,int h)=>!existing(d,h)&&!past(d,h);
  bool enabled(DateTime d,int h)=>eligible(d,h)&&!exclusions.contains(key(d,h));
  int dayCount(DateTime d)=>hours.where((h)=>enabled(d,h)).length;
  int get count=>days.fold(0,(sum,d)=>sum+dayCount(d));

  Future<void> pickDate(bool first)async{
    final now=DateTime.now();
    final result=await showDatePicker(context:context,
      initialDate:first?start:end,
      firstDate:DateTime(now.year,now.month,now.day),
      lastDate:now.add(const Duration(days:90)));
    if(result!=null&&mounted) {
      setState((){
      if(first){start=result;if(end.isBefore(start))end=start;}
      else{end=result;if(start.isAfter(end))start=end;}
      focused=null;reviewing=false;
    });
    }
  }
  Widget _dateButton(String title,DateTime value,VoidCallback onTap)=>
    Expanded(child:OutlinedButton(onPressed:onTap,
      style:OutlinedButton.styleFrom(padding:const EdgeInsets.symmetric(vertical:11,horizontal:6),
        shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(13))),
      child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(title,style:const TextStyle(fontSize:10,color:_muted)),
        const SizedBox(height:3),Text(fmt(value),maxLines:1,overflow:TextOverflow.ellipsis,
          style:const TextStyle(color:_purple,fontSize:13,fontWeight:FontWeight.w700)),
      ])));
  Widget _hourDropdown(String label,int value,bool isEnd,ValueChanged<int> change)=>
    Expanded(child:DropdownButtonFormField<int>(initialValue:value,isExpanded:true,
      decoration:InputDecoration(labelText:label,isDense:true,
        contentPadding:const EdgeInsets.symmetric(horizontal:10,vertical:12),
        border:OutlineInputBorder(borderRadius:BorderRadius.circular(12))),
      items:[for(var h=isEnd?10:9;h<=(isEnd?18:17);h++)
        DropdownMenuItem(value:h,child:Text('${h.toString().padLeft(2,'0')}:00'))],
      onChanged:(v){if(v!=null)setState((){change(v);reviewing=false;});}));

  Widget _slotCard(DateTime day,int hour){
    final isExisting=existing(day,hour);
    final isPast=past(day,hour);
    final on=enabled(day,hour);
    final inactive=isExisting||isPast;
    return InkWell(
      onTap:inactive?null:()=>setState((){
        if(on){exclusions.add(key(day,hour));}
        else{exclusions.remove(key(day,hour));}
        reviewing=false;
      }),
      borderRadius:BorderRadius.circular(13),
      child:Container(
        constraints:const BoxConstraints(minHeight:75),
        alignment:Alignment.center,
        padding:const EdgeInsets.symmetric(horizontal:5,vertical:12),
        decoration:BoxDecoration(
          color:on?const Color(0xFFFCEBF5):const Color(0xFFF4F1F5),
          border:Border.all(color:on?const Color(0xFFE68AB6):const Color(0xFFE1D9E1)),
          borderRadius:BorderRadius.circular(13)),
        child:Column(mainAxisSize:MainAxisSize.min,children:[
          Text(slotLabel(hour),maxLines:1,overflow:TextOverflow.ellipsis,
            style:const TextStyle(fontSize:12,color:_navy,fontWeight:FontWeight.w700)),
          const SizedBox(height:5),
          Text(isExisting?'Already Added':isPast?'Too Soon':on?'Available':'Unavailable',
            style:TextStyle(fontSize:10,color:on?_pink:_muted)),
        ]),
      ),
    );
  }
  Widget _grid(DateTime d)=>LayoutBuilder(builder:(context,box){
    const spacing=8.0;
    final width=(box.maxWidth-spacing)/2;
    return Wrap(spacing:spacing,runSpacing:spacing,children:[
      for(final h in hours)SizedBox(width:width,child:_slotCard(d,h)),
    ]);
  });
  void _markDayOff(DateTime d){
    final selectable=hours.where((h)=>eligible(d,h)).toList();
    final any=selectable.any((h)=>enabled(d,h));
    setState((){
      for(final h in selectable){
        if(any){exclusions.add(key(d,h));}else{exclusions.remove(key(d,h));}
      }
      reviewing=false;
    });
  }
  void _toggleAll(DateTime d){
    _markDayOff(d);
  }
  Map<String,List<int>> _buildPlan(){
    final plan=<String,List<int>>{};
    for(final d in days){
      final chosen=hours.where((h)=>enabled(d,h)).toList();
      if(chosen.isNotEmpty){
        plan['${d.year.toString().padLeft(4,'0')}-${d.month.toString().padLeft(2,'0')}-${d.day.toString().padLeft(2,'0')}']=chosen;
      }
    }
    return plan;
  }
  Widget _modeSelector()=>Container(height:46,
    decoration:BoxDecoration(border:Border.all(color:const Color(0xFFDFD3DE)),
      borderRadius:BorderRadius.circular(14),color:Colors.white),
    child:Row(children:[
      _modeTab(false,'Single Day'),_modeTab(true,'Multiple Days'),
    ]));
  Widget _modeTab(bool value,String title)=>Expanded(child:InkWell(
    onTap:()=>setState((){multiple=value;reviewing=false;editingExceptions=false;focused=null;}),
    borderRadius:BorderRadius.circular(13),
    child:Container(alignment:Alignment.center,
      decoration:BoxDecoration(color:multiple==value?const Color(0xFFEADFF6):Colors.transparent,
        borderRadius:BorderRadius.circular(13)),
      child:Text(title,style:TextStyle(color:_navy,fontSize:13,
        fontWeight:multiple==value?FontWeight.w800:FontWeight.w600)))));

  @override Widget build(BuildContext context){
    final dates=days;
    final selected=dates.any((d)=>d.year==focused?.year&&d.month==focused?.month&&d.day==focused?.day)
      ?focused:(dates.isEmpty?null:dates.first);
    final valid=dates.isNotEmpty&&fromHour<toHour&&hours.isNotEmpty;
    return Dialog(backgroundColor:const Color(0xFFFFF9FC),
      insetPadding:const EdgeInsets.symmetric(horizontal:18,vertical:22),
      shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(23)),
      child:SafeArea(child:ConstrainedBox(
        constraints:const BoxConstraints(maxWidth:480,maxHeight:690),
        child:Padding(padding:const EdgeInsets.fromLTRB(17,17,17,12),
          child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
            if(editingExceptions)...[
              Row(children:[
                IconButton(onPressed:()=>setState(()=>editingExceptions=false),
                  icon:const Icon(Icons.arrow_back_ios_new_rounded,size:22,color:Color(0xFF17214A))),
                const Expanded(child:Text('Adjust Exceptions',
                  style:TextStyle(color:_navy,fontSize:20,fontWeight:FontWeight.w800))),
              ]),
            ]else...[
              const Text('Set Availability',style:TextStyle(color:_navy,fontSize:21,fontWeight:FontWeight.w800)),
            ],
            const SizedBox(height:14),
            Expanded(child:SingleChildScrollView(child:Column(
              crossAxisAlignment:CrossAxisAlignment.start,children:[
                if(editingExceptions)...[
                  if(!valid)const Text('Select valid hours before adjusting your schedule.'),
                  if(valid)...[
                    SizedBox(height:66,child:ListView(scrollDirection:Axis.horizontal,children:[
                      for(final d in dates)Padding(padding:const EdgeInsets.only(right:7),
                        child:InkWell(onTap:()=>setState(()=>focused=d),
                          borderRadius:BorderRadius.circular(12),
                          child:Container(width:78,
                            padding:const EdgeInsets.symmetric(horizontal:5,vertical:9),
                            decoration:BoxDecoration(
                              color:selected==d?const Color(0xFFFBE8F2):Colors.white,
                              border:Border.all(color:selected==d?_pink:const Color(0xFFE1D8E1)),
                              borderRadius:BorderRadius.circular(12)),
                            child:Column(children:[
                              Text('${d.day}/${d.month}',style:const TextStyle(fontSize:12,fontWeight:FontWeight.w800)),
                              const SizedBox(height:4),
                              Text('${dayCount(d)} slots',style:const TextStyle(fontSize:10,color:_muted)),
                            ])),
                        )),
                    ])),
                    const SizedBox(height:15),
                    Row(children:[
                      Expanded(child:Text(fmt(selected!),style:const TextStyle(color:_navy,
                        fontSize:15,fontWeight:FontWeight.w800))),
                      TextButton(onPressed:()=>_markDayOff(selected),
                        child:Text(dayCount(selected)>0?'Mark Day Off':'Enable Day',
                          style:const TextStyle(color:_purple,fontSize:12))),
                    ]),
                    const SizedBox(height:6),
                    _grid(selected),
                  ],
                ]else...[
                  _modeSelector(),
                  const SizedBox(height:17),
                  Text(multiple?'Date Range':'Date',style:const TextStyle(color:_navy,fontWeight:FontWeight.w800)),
                  const SizedBox(height:7),
                  Row(children:[
                    _dateButton(multiple?'Start Date':'Select Date',start,()=>pickDate(true)),
                    if(multiple)...[
                      const SizedBox(width:9),
                      _dateButton('End Date',end,()=>pickDate(false)),
                    ],
                  ]),
                  const SizedBox(height:17),
                  const Text('Working Hours',style:TextStyle(color:_navy,fontWeight:FontWeight.w800)),
                  const SizedBox(height:7),
                  Row(children:[
                    _hourDropdown('Start Time',fromHour,false,(h)=>fromHour=h),
                    const SizedBox(width:9),
                    _hourDropdown('End Time',toHour,true,(h)=>toHour=h),
                  ]),
                  const SizedBox(height:7),
                  const Text('1-hour slots · Lunch 12:00–13:00 excluded',
                    style:TextStyle(color:_muted,fontSize:11)),
                  if(!valid)...[
                    const SizedBox(height:10),
                    const Text('Choose valid hours and a date range of up to 31 days.',
                      style:TextStyle(color:Colors.red,fontSize:12)),
                  ]else if(!multiple)...[
                    const SizedBox(height:17),
                    Row(children:[
                      const Expanded(child:Text('Available Slots',
                        style:TextStyle(color:_navy,fontWeight:FontWeight.w800))),
                      TextButton(onPressed:()=>_toggleAll(start),
                        child:Text(dayCount(start)>0?'Clear All':'Select All',
                          style:const TextStyle(color:_purple,fontSize:12))),
                    ]),
                    const SizedBox(height:5),
                    _grid(start),
                  ]else...[
                    const SizedBox(height:17),
                    Container(padding:const EdgeInsets.symmetric(horizontal:12,vertical:12),
                      decoration:BoxDecoration(color:Colors.white,
                        borderRadius:BorderRadius.circular(14),
                        border:Border.all(color:const Color(0xFFE8DCE5))),
                      child:Row(children:[
                        const Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                          Text('Exceptions',style:TextStyle(color:_navy,fontWeight:FontWeight.w800)),
                          SizedBox(height:3),
                          Text('Adjust unavailable hours',style:TextStyle(color:_muted,fontSize:11)),
                        ])),
                        OutlinedButton.icon(onPressed:()=>setState((){editingExceptions=true;focused=dates.first;}),
                          icon:const Icon(Icons.chevron_right,size:16),label:const Text('Adjust')),
                      ])),
                    const SizedBox(height:8),
                    Text('${dates.length} days · $count slots selected',
                      style:const TextStyle(color:_muted,fontSize:12)),
                  ],
                  if(valid)...[
                    const SizedBox(height:14),
                    const Divider(height:1),
                    const SizedBox(height:12),
                    Row(children:[
                      Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                        const Text('Total Available',style:TextStyle(color:_muted,fontSize:11)),
                        Text('$count slots',style:const TextStyle(color:_navy,
                          fontSize:19,fontWeight:FontWeight.w800)),
                      ])),
                      OutlinedButton(onPressed:count>0?()=>setState(()=>reviewing=!reviewing):null,
                        child:Text(reviewing?'Hide Preview':'Review')),
                    ]),
                    if(reviewing)...[
                      const SizedBox(height:10),
                      Container(padding:const EdgeInsets.all(12),
                        decoration:BoxDecoration(color:const Color(0xFFF4EDF7),
                          borderRadius:BorderRadius.circular(12)),
                        child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                          const Text('Schedule Review',style:TextStyle(color:_navy,fontWeight:FontWeight.w800)),
                          const SizedBox(height:6),
                          for(final d in dates)Padding(padding:const EdgeInsets.only(bottom:5),
                            child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
                              Text(fmt(d),style:const TextStyle(fontSize:12,color:_navy)),
                              Text('${dayCount(d)} slots',style:const TextStyle(fontSize:12,color:_purple)),
                            ])),
                        ])),
                    ],
                  ],
                ],
              ]))),
            const SizedBox(height:11),
            if(editingExceptions)...[
              Row(children:[
                Expanded(child:Text('Selected: $count slots',style:const TextStyle(color:_purple,fontSize:12,fontWeight:FontWeight.w700))),
                FilledButton(style:FilledButton.styleFrom(backgroundColor:_pink),
                  onPressed:()=>setState(()=>editingExceptions=false),child:const Text('Done')),
              ]),
            ]else...[
              Row(children:[
                TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Cancel')),
                const Spacer(),
                FilledButton(style:FilledButton.styleFrom(backgroundColor:_pink),
                  onPressed:count>0?(){
                    final plan=_buildPlan();
                    if(plan.isNotEmpty)Navigator.pop(context,plan);
                  }:null,
                  child:const Text('Save Availability')),
              ]),
            ],
          ])))),
    );
  }
}

class TeleconsultationDetailScreen extends StatefulWidget {
 const TeleconsultationDetailScreen({super.key,required this.booking,required this.role,required this.onChange});
 final Map<String,dynamic> booking;
 final String role;
 final Future<void> Function() onChange;
 @override State<TeleconsultationDetailScreen> createState()=>_TeleconsultationDetailScreenState();
}
class _TeleconsultationDetailScreenState extends State<TeleconsultationDetailScreen> with WidgetsBindingObserver {
 final api=TeleconsultationService();
 late Map<String,dynamic> b;
 bool working=false;
 bool checkingPayment=false;
 bool _reconciliationAlertShown=false;
 Map<String,dynamic> draft={};
 Map<String,dynamic> avatars={};
 @override void initState(){
   super.initState();b=Map.of(widget.booking);
   WidgetsBinding.instance.addObserver(this);
   WidgetsBinding.instance.addPostFrameCallback((_)async{
     if(mounted){await refresh();if(mounted)await checkPayment();}
   });
 }
 @override void dispose(){WidgetsBinding.instance.removeObserver(this);followNote.dispose();super.dispose();}
 @override void didChangeAppLifecycleState(AppLifecycleState state){
   if(state==AppLifecycleState.resumed){if(['pending_payment','processing_payment'].contains(_s(b,'status'))){checkPayment();}else{refresh();}}
 }
 Future<void> checkPayment()async{
   if(checkingPayment || widget.role!='pregnant_woman'||
      !['pending_payment','processing_payment'].contains(_s(b,'status'))) {
     return;
   }
   checkingPayment=true;
   if(mounted)setState((){});
   try{
     final result=await api.paypal(_id(b),'capture');
     if(!mounted)return;
     await refresh();
     if(!mounted)return;
     if(result['status']=='confirmed'){
       await MomEaseSuccessDialog.show(context,title:'Booking Confirmed!',
         message:'Your teleconsultation is confirmed.');
     }
   }catch(e){
     // An unapproved/cancelled PayPal order must never cause false success.
     api.log('payment_not_confirmed',code:e.runtimeType);
     if(mounted && !_reconciliationAlertShown && e is StateError &&
       (e.message.contains('captured') || e.message.contains('reconciliation'))){
       _reconciliationAlertShown=true;
       await MomEaseErrorDialog.show(context,
         message:'Payment was captured but your booking needs verification.\nDo not pay again. Contact support.');
     }
   }finally{
     checkingPayment=false;
     if(mounted)setState((){});
   }
 }
 Future<void> loadPrivate()async{
   try{
     final value=await api.avatars(_id(b));
     if(mounted)setState(()=>avatars=value);
   }catch(e){api.log('avatar_load_failed',code:e.runtimeType);}
   if(widget.role=='doctor'){
     try{
       final value=await api.draft(_id(b));
       if(mounted)setState((){draft=value;_restoreFollow(_s(value,'follow_up'));});
     }catch(e){api.log('draft_load_failed',code:e.runtimeType);}
   }
 }
 Widget avatar(String imageUrl,{required bool isDoctor}){
   final uri=Uri.tryParse(imageUrl.trim());
   final valid=uri!=null && uri.scheme=='https' && uri.host.isNotEmpty;
   return CircleAvatar(radius:48,backgroundColor:Colors.white,
     backgroundImage:valid?NetworkImage(imageUrl.trim()):null,
     onBackgroundImageError:valid?(_,_){}:null,
     child:valid?null:Icon(isDoctor?Icons.medical_services_outlined:Icons.pregnant_woman,
       color:_pink,size:42));
 }
 bool _refreshingDetail = false;
 Future<void> refresh() async {
   if (_refreshingDetail || !mounted) return;
   _refreshingDetail = true;
   final bookingId = _id(b);
   try {
     try {
       final rows = await api.bookings();
       if (!mounted) return;
       final found = rows.where((r) => _id(r) == bookingId).toList();
       if (found.isNotEmpty) {
         setState(() { b = found.first; });
       } else if (widget.role == 'caregiver') {
         setState(() { b = {'id': bookingId, 'status': 'unavailable'}; avatars = {}; });
         return;
       }
     } catch (e) {
       api.log('detail_read_failed', code: e.runtimeType);
       if (mounted && widget.role == 'caregiver') {
         setState(() { b = {'id': bookingId, 'status': 'read_error'}; avatars = {}; });
       }
       return;
     }
     await loadPrivate();
     if (!mounted) return;
     try { await widget.onChange(); }
     catch (e) { api.log('parent_update_failed', code: e.runtimeType); }
   } finally { _refreshingDetail = false; }
 }
 Future<void> doAction(Future<void> Function() callback,String success,{bool dialog=true})async{
   if(working)return;
   setState(()=>working=true);
   try {await callback();if(!mounted)return;await refresh();if(!mounted)return;
     if(dialog){
       await MomEaseSuccessDialog.show(context,title:'Success!',message:success);
     }else{
       MomEaseSnackBar.showSuccess(context,message:success);
     }
   }on FormatException catch(e){if(mounted)MomEaseSnackBar.showError(context,message:e.message);
   }catch(e){api.log('detail_action_error',code:e.runtimeType);
     if(mounted)await MomEaseErrorDialog.show(context,message:e is StateError?e.message:'Unable to complete your request. Please try again.');
   }finally{if(mounted)setState(()=>working=false);}
 }
 Future<void> launchMeet(String url) async {
   if(widget.role=='caregiver'){try{final rows=await api.bookings();final matches=rows.where((r)=>_id(r)==_id(b)&&_s(r,'status')=='confirmed');if(!mounted)return;if(matches.isEmpty){setState(()=>b={'id':_id(b),'status':'unavailable'});return;}url=_s(matches.first,'meeting_link');}catch(e){if(mounted)MomEaseSnackBar.showError(context,message:'Unable to verify appointment access.');return;}}
   final parsed=Uri.tryParse(url);
   if(parsed==null||parsed.scheme!='https'||parsed.host!='meet.google.com'||
     !RegExp(r'^/[a-z]{3}-[a-z]{4}-[a-z]{3}$').hasMatch(parsed.path)){
     MomEaseSnackBar.showError(context,message:'The doctor has not provided a valid Google Meet link.');return;
   }
   if(!await launchUrl(parsed,mode:LaunchMode.externalApplication)&&mounted){
     MomEaseSnackBar.showError(context,message:'Unable to open Google Meet.');
   }
 }
 Future<void> editMeet() async {
   if(working)return;
   final text=await showDialog<String>(context:context,builder:(_)=>_ConsultationEditDialog(initial:_s(b,'meeting_link'),label:'Google Meet Link',meet:true,maxLength:2048));
   if(text!=null&&mounted)await doAction(()=>api.setMeet(_id(b),text),'Meeting link saved.');
 }
 Future<void> editSection(String field,String label)async{
   if(working||_s(b,'status')!='confirmed')return;
   final value=await showDialog<String>(context:context,builder:(_)=>_ConsultationEditDialog(initial:_s(draft,field),label:label,maxLength:field=='follow_up'?3000:5000));
   if(value!=null&&mounted)await doAction(()=>api.saveDraft(_id(b),field,value),'Notes saved.',dialog:false);
 }
 String? followChoice;
 final followNote=TextEditingController();
 bool followEdited=false;
 void _restoreFollow(String value){
   if(followEdited)return;
   for(final label in ['Continued Monitoring','Physical Visit']){
     if(value.toLowerCase().startsWith(label.toLowerCase())){
       followChoice=label;followNote.text=value.substring(label.length).replaceFirst(RegExp(r'^[:\s]+'),'');return;
     }
   }
   followChoice=null;followNote.text=value;
 }
 String get _followValue=>followChoice==null?'':followNote.text.trim().isEmpty?followChoice!:'$followChoice: ${followNote.text.trim()}';
 Widget _followEditor()=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   const _Heading('Follow-up Recommendations'),const SizedBox(height:10),
   Row(children:[for(final label in ['Continued Monitoring','Physical Visit'])Expanded(child:Padding(padding:const EdgeInsets.symmetric(horizontal:3),child:InkWell(onTap:working?null:()=>setState((){followChoice=label;followEdited=true;}),borderRadius:BorderRadius.circular(14),child:Container(padding:const EdgeInsets.symmetric(vertical:16,horizontal:6),decoration:BoxDecoration(color:followChoice==label?const Color(0xFFE9DFF7):const Color(0xFFF5EDF9),borderRadius:BorderRadius.circular(14),border:Border.all(color:followChoice==label?_purple:Colors.transparent)),child:Column(children:[Icon(label=='Physical Visit'?Icons.local_hospital:Icons.monitor_heart,color:_purple),const SizedBox(height:8),Text(label,textAlign:TextAlign.center,style:const TextStyle(color:_navy,fontSize:12,fontWeight:FontWeight.w600))])))))]),
   if(followChoice!=null)...[const SizedBox(height:12),TextField(controller:followNote,enabled:!working,onChanged:(_)=>followEdited=true,maxLength:2950,minLines:2,maxLines:4,decoration:InputDecoration(labelText:'Additional Notes (Optional)',border:OutlineInputBorder(borderRadius:BorderRadius.circular(12))))]
 ]);
 bool get _meetingEnded {final end=DateTime.tryParse(_s(b,'end_at'));return end!=null&&!DateTime.now().isBefore(end);}
 Future<void> completeConsultation()async{
   if(working||_s(b,'status')!='confirmed')return;
   if(!_meetingEnded){MomEaseSnackBar.showError(context,message:'Complete after the scheduled end time.');return;}

   final notes=_s(draft,'consultation_notes').trim();
   final advice=_s(draft,'advice_plan').trim();
   final follow=_followValue;
   if(notes.length<10||advice.length<10||followChoice==null||follow.length>3000){
     MomEaseSnackBar.showError(context,
       message:'Complete Notes, Advice and Follow-up before confirming.');
     return;
   }
   final confirm=await MomEaseConfirmationDialog.show(context,
     title:'Save & Confirm?',
     message:'Finalise this consultation?\nYour notes will become visible to the patient.',
     confirmText:'Save & Confirm');
   if(confirm&&mounted) {
     await doAction(
     ()async{await api.saveDraft(_id(b),'follow_up',follow);await api.completeDraft(_id(b));},'Consultation confirmed.');
   }
 }
 Future<void> pay()async{
   if(working)return;
   setState(()=>working=true);
   try{
     final data=await api.paypal(_id(b),'create');
     if(data['status']=='confirmed'){await refresh();return;}
     final checkout=Uri.tryParse(data['approve_url']?.toString()??'');
     if(checkout==null||checkout.scheme!='https'||
       !(checkout.host=='www.sandbox.paypal.com'||
         checkout.host=='www.paypal.com'||checkout.host.endsWith('.paypal.com'))){
       throw StateError('PayPal Checkout link is unavailable.');
     }
     if(!await launchUrl(checkout,mode:LaunchMode.externalApplication)){
       throw StateError('Unable to open PayPal.');
     }
     // Do NOT show a success dialog just because the browser was opened.
     // After browser returns to Android, lifecycle calls checkPayment().
   }catch(e){
     api.log('paypal_launch_error',code:e.runtimeType);
     if(mounted) {
       await MomEaseErrorDialog.show(context,
       message:e is StateError?e.message:'Unable to open PayPal Checkout.');
     }
   }finally{if(mounted)setState(()=>working=false);}
 }
 @override Widget build(BuildContext context){
   final status=_s(b,'status');if(widget.role=='caregiver'&&(status=='unavailable'||status=='read_error'))return Scaffold(backgroundColor:Colors.white,appBar:AppBar(backgroundColor:Colors.white,centerTitle:true,leading:IconButton(onPressed:()=>Navigator.maybePop(context),icon:const Icon(Icons.arrow_back_ios_new_rounded,color:_navy,size:22)),title:const Text('Teleconsultation',style:TextStyle(color:_navy,fontSize:18,fontWeight:FontWeight.w800))),body:Center(child:status=='read_error'?Column(mainAxisSize:MainAxisSize.min,children:[const Text('Unable to load appointment.'),TextButton(onPressed:refresh,child:const Text('Retry'))]):const Text('Appointment unavailable.')));final isDoctor=widget.role=='doctor';final isMother=widget.role=='pregnant_woman';
   final link=_s(b,'meeting_link');final done=status=='completed';
   final canJoin=status=='confirmed'&&link.isNotEmpty;
   return Scaffold(backgroundColor:Colors.white,appBar:AppBar(automaticallyImplyLeading:false,elevation:0,surfaceTintColor:Colors.white,leading:IconButton(tooltip:'Back',onPressed:()=>Navigator.maybePop(context),icon:const Icon(Icons.arrow_back_ios_new_rounded,color:Color(0xFF17214A),size:22)),centerTitle:true,backgroundColor:Colors.white,
    title:const Text('Teleconsultation',style:TextStyle(fontWeight:FontWeight.w800,fontSize:19,color:_navy))),
    body:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:640),child:ListView(padding:const EdgeInsets.all(18),children:[
     Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(
       gradient:const LinearGradient(colors:[Color(0xFFFDEBF6),Color(0xFFF8DAEC)]),borderRadius:BorderRadius.circular(22)),
       child:Column(children:[
         avatar(_s(avatars,isDoctor?'patient_avatar_url':'doctor_avatar_url'),isDoctor:!isDoctor),
         const SizedBox(height:10),Text(isDoctor?_s(b,'patient_name','Patient'):_s(b,'doctor_name','Doctor'),
           textAlign:TextAlign.center,style:const TextStyle(fontSize:21,fontWeight:FontWeight.w800,color:_navy)),
         const SizedBox(height:4),Text(isDoctor?'Patient':_s(b,'specialisation'),style:const TextStyle(color:_navy)),
         if(!isDoctor)Padding(padding:const EdgeInsets.only(top:4),child:Text(_s(b,'hospital_name'),textAlign:TextAlign.center,style:const TextStyle(color:_muted,fontSize:12))),

         const SizedBox(height:16),_appointmentDateCard(b['start_at'],b['end_at']),
         const SizedBox(height:8),_status(status),const SizedBox(height:12),
         if(isDoctor&&status=='confirmed') _card(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
           const Text('Google Meet Link',style:TextStyle(fontWeight:FontWeight.bold,color:_navy)),
           const SizedBox(height:8),Text(link.isEmpty?'No meeting link added':link),
           const SizedBox(height:8),_primary('Add / Edit Meet Link',working?null:editMeet),
         ])),
         if(!isDoctor&&['confirmed','completed'].contains(status)&&link.isEmpty)
          const Padding(padding:EdgeInsets.all(8),child:Text('Your doctor will provide the Google Meet link before the scheduled consultation.',textAlign:TextAlign.center)),
         if(canJoin)...[const SizedBox(height:8),_primary('Join Google Meet',working?null:()=>launchMeet(link))],
         if(isMother&&status=='processing_payment') const Padding(
           padding:EdgeInsets.all(14),
           child:Text('Payment verification in progress.\nDo not pay again.',
             textAlign:TextAlign.center,style:TextStyle(color:_navy,fontWeight:FontWeight.w700))),
         if(isMother&&status=='pending_payment') ...[
           const SizedBox(height:10),Text('Consultation Fee: RM ${b['amount_myr']}\nPay within 15 minutes to confirm.',textAlign:TextAlign.center),
           const SizedBox(height:8),_primary('Pay with PayPal Sandbox',working?null:pay),
           if(checkingPayment)const Padding(padding:EdgeInsets.symmetric(vertical:8),
             child:Text('Verifying payment securely...',textAlign:TextAlign.center)),
           TextButton(onPressed:working?null:()async{
             final yes=await MomEaseConfirmationDialog.show(context,title:'Cancel Reservation?',
               message:'Only cancel if you have NOT completed payment.',confirmText:'Cancel Reservation',isDestructive:true);
             if(yes)await doAction(()=>api.cancelHold(_id(b)),'Reservation cancelled.');},child:const Text('Cancel Unpaid Hold')),
         ],
       ])),
     if((isDoctor&&['confirmed','completed'].contains(status))||done&&(isMother||widget.role=='caregiver'))...[
       const SizedBox(height:18),
       recordSection('Consultation Notes',
         isDoctor&&!done?_s(draft,'consultation_notes'):_s(b,'consultation_notes'),
         const Color(0xFFFCEAF4),Icons.notes_rounded,'consultation_notes',isDoctor&&!done),
       const SizedBox(height:12),
       recordSection('Medical Advice Plan',
         isDoctor&&!done?_s(draft,'advice_plan'):_s(b,'advice_plan'),
         const Color(0xFFEBF0FD),Icons.check_circle_outline,'advice_plan',isDoctor&&!done),
       const SizedBox(height:12),
       if(isDoctor&&!done)_followEditor() else recordSection('Follow-up Recommendations',
         _s(b,'follow_up'),
         const Color(0xFFF1E7F9),Icons.event_available,'follow_up',isDoctor&&!done),
       if(done&&isMother&&_s(b,'follow_up').toLowerCase().startsWith('physical visit'))... [const SizedBox(height:12),_primary('Book Appointment',()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const PhysicalConsultationScreen())))],
       if(isDoctor)...[
         const SizedBox(height:15),
         if(!done)...[if(!_meetingEnded)const Padding(padding:EdgeInsets.only(bottom:8),child:Text('Available after the scheduled end time.',style:TextStyle(color:_muted,fontSize:12))),_primary('Complete Consultation',working?null:completeConsultation)],
         const SizedBox(height:9),
         OutlinedButton.icon(onPressed:()=>Navigator.push(context,
           MaterialPageRoute(builder:(_)=>_PatientHealthScreen(bookingId:_id(b)))),
           icon:const Icon(Icons.monitor_heart_outlined),
           label:const Text('Patient Health & Symptom Trends')),
       ],
     ],

    ]))),
   );
 }
 Widget _appointmentDateCard(Object? start,Object? end){
   final a=DateTime.tryParse(start?.toString()??'')?.toLocal();
   final z=DateTime.tryParse(end?.toString()??'')?.toLocal();
   String clock(DateTime? d){
     if(d==null)return '--';
     final hour=d.hour%12==0?12:d.hour%12;
     return '${d.hour.toString().padLeft(2,'0')}:${d.minute.toString().padLeft(2,'0')}';
   }
   return Container(padding:const EdgeInsets.symmetric(horizontal:12,vertical:16),
     decoration:BoxDecoration(color:Colors.white.withValues(alpha:0.75),
       borderRadius:BorderRadius.circular(18)),
     child:Row(children:[
       const Icon(Icons.calendar_month_outlined,color:_pink,size:23),
       const SizedBox(width:8),
       Expanded(child:Text(a==null?'--':'${a.day}/${a.month}/${a.year}',
         style:const TextStyle(fontSize:12,fontWeight:FontWeight.w800,color:_navy))),
       Container(width:1,height:32,color:const Color(0xFFD8CBD3)),
       const SizedBox(width:10),
       const Icon(Icons.access_time,color:_pink,size:22),
       const SizedBox(width:6),
       Expanded(child:FittedBox(fit:BoxFit.scaleDown,alignment:Alignment.centerLeft,child:Text('${clock(a)} – ${clock(z)}',
         maxLines:1,style:const TextStyle(fontSize:12,fontWeight:FontWeight.w800,color:_navy)))),
     ]));
 }
 Widget recordSection(String title,String value,Color bg,IconData icon,
   String field,bool editable)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   Row(children:[Expanded(child:Text(title,
      style:const TextStyle(color:_navy,fontSize:16,fontWeight:FontWeight.w800))),
     if(editable)IconButton(
       tooltip:'Edit $title',onPressed:working?null:()=>editSection(field,title),
       icon:const Icon(Icons.edit_outlined,size:18,color:_pink),
       style:IconButton.styleFrom(backgroundColor:const Color(0xFFFCEAF4))),
   ]),const SizedBox(height:7),
   Container(width:double.infinity,padding:const EdgeInsets.all(16),
     decoration:BoxDecoration(color:bg,borderRadius:BorderRadius.circular(16)),
     child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
       Icon(icon,color:_pink),const SizedBox(width:12),
       Expanded(child:Text(value.trim().isEmpty?'Not recorded yet':value,
         style:const TextStyle(color:_navy,height:1.5)))])),
 ]);

}

class _PatientHealthScreen extends StatefulWidget {
 const _PatientHealthScreen({required this.bookingId});final int bookingId;
 @override State<_PatientHealthScreen> createState()=>_PatientHealthScreenState();
}
class _PatientHealthScreenState extends State<_PatientHealthScreen>{
 final api=TeleconsultationService();Map<String,dynamic>? data;String? error;
 @override void initState(){super.initState();_load();}
 Future<void> _load() async {try{final result=await api.patientHealth(widget.bookingId);
  if(mounted)setState((){data=result;error=null;});}catch(e){api.log('health_load_failed',code:e.runtimeType);
  if(mounted)setState(()=>error='Unable to load authorised patient records. Check the symptom/health table schema and security permissions.');}}
 @override Widget build(BuildContext context){
 final wear=(data?['wearables'] as List?)??[];final sym=(data?['symptoms'] as List?)??[];
 return Scaffold(appBar:AppBar(automaticallyImplyLeading:false,elevation:0,backgroundColor:Colors.white,centerTitle:true,leading:IconButton(tooltip:'Back',onPressed:()=>Navigator.maybePop(context),icon:const Icon(Icons.arrow_back_ios_new_rounded,color:Color(0xFF17214A),size:22)),title:const Text('Patient Health & Symptoms',style:TextStyle(fontSize:17,color:_navy))),
  body:data==null&&error==null?const Center(child:CircularProgressIndicator(color:_pink)):
  error!=null?Center(child:Column(mainAxisSize:MainAxisSize.min,children:[Text(error!,textAlign:TextAlign.center),TextButton(onPressed:_load,child:const Text('Retry'))])):
  ListView(padding:const EdgeInsets.all(16),children:[
    const _Heading('Wearable Health Trends'),if(wear.isEmpty)_empty('No wearable measurements yet.'),
    for(final r in wear) _card(ListTile(leading:const Icon(Icons.monitor_heart_outlined,color:_pink),
      title:Text('${r['metric_type']} · ${r['metric_value']} ${r['unit']}'),subtitle:Text(_time(r['measured_at'])))),
    const SizedBox(height:16),const _Heading('Recorded Symptoms'),if(sym.isEmpty)_empty('No recorded symptoms yet.'),
    for(final r in sym)_card(ListTile(leading:const Icon(Icons.healing_outlined,color:_pink),
      title:Text('${r['symptom']??'Symptom'}  ·  Severity ${r['severity']??'--'}'),subtitle:Text(_time(r['start_at'])))),
   ]));
 }
}

class _Heading extends StatelessWidget{const _Heading(this.title);final String title;
 @override Widget build(BuildContext context)=>Text(title,style:const TextStyle(color:_navy,fontSize:17,fontWeight:FontWeight.w800));}
Widget _card(Widget child)=>Container(margin:const EdgeInsets.only(bottom:12),padding:const EdgeInsets.all(15),decoration:
 BoxDecoration(color:const Color(0xFFFFF7FB),borderRadius:BorderRadius.circular(17),border:Border.all(color:const Color(0xFFF7E5EF))),child:child);
Widget _detail(IconData icon,String text)=>Row(children:[Icon(icon,color:_pink,size:19),const SizedBox(width:9),Expanded(child:Text(text,style:const TextStyle(color:_navy,fontSize:13,fontWeight:FontWeight.w600)))]);
Widget _status(String status){final confirmed=status=='confirmed';final completed=status=='completed';final cancelled=status=='cancelled';final color=confirmed?const Color(0xFF117A72):completed?_purple:cancelled?const Color(0xFFB53950):const Color(0xFF945018);
 final bg=confirmed?const Color(0xFFD8F5F0):completed?const Color(0xFFE9DFF7):cancelled?const Color(0xFFFCE0E7):const Color(0xFFFFF2E1);
 return Container(width:double.infinity,padding:const EdgeInsets.symmetric(vertical:9),decoration:BoxDecoration(color:bg,borderRadius:BorderRadius.circular(14)),child:Row(mainAxisAlignment:MainAxisAlignment.center,children:[Icon(confirmed||completed?Icons.check_circle_outline:cancelled?Icons.cancel_outlined:Icons.access_time,color:color,size:18),const SizedBox(width:8),Flexible(child:Text(status.replaceAll('_',' ').toUpperCase(),style:TextStyle(color:color,fontWeight:FontWeight.w700)))]));}
Widget _primary(String label,VoidCallback? onTap)=>SizedBox(width:double.infinity,child:FilledButton(onPressed:onTap,
 style:FilledButton.styleFrom(backgroundColor:_pink,foregroundColor:Colors.white,padding:const EdgeInsets.symmetric(vertical:14),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(12))),
 child:Text(label,style:const TextStyle(fontWeight:FontWeight.w800))));
Widget _empty(String text)=>Padding(padding:const EdgeInsets.symmetric(vertical:36),child:Center(child:Text(text,textAlign:TextAlign.center,style:const TextStyle(color:_muted))));


class TeleNotificationScreen extends StatefulWidget {
 const TeleNotificationScreen({super.key});
 @override State<TeleNotificationScreen> createState()=>_TeleNotificationScreenState();
}
class _TeleNotificationScreenState extends State<TeleNotificationScreen> {
 final api=TeleconsultationService();List<Map<String,dynamic>> entries=[];bool loading=true;String? error;
 @override void initState(){super.initState();_load();}
 Future<void> _load()async{try{final result=await api.notifications();if(mounted)setState((){entries=result;loading=false;error=null;});}
 catch(e){api.log('notifications_load_failed',code:e.runtimeType);if(mounted)setState((){loading=false;error='Unable to load notifications.';});}}
 @override Widget build(BuildContext context)=>Scaffold(backgroundColor:Colors.white,
 appBar:AppBar(automaticallyImplyLeading:false,elevation:0,backgroundColor:Colors.white,leading:IconButton(tooltip:'Back',onPressed:()=>Navigator.maybePop(context),icon:const Icon(Icons.arrow_back_ios_new_rounded,color:Color(0xFF17214A),size:22)),centerTitle:true,title:const Text('Teleconsultation Alerts',style:TextStyle(fontSize:18,color:_navy,fontWeight:FontWeight.bold))),
 body:loading?const Center(child:CircularProgressIndicator(color:_pink)):
 error!=null?Center(child:TextButton(onPressed:_load,child:Text(error!))):
 entries.isEmpty?_empty('No teleconsultation notifications yet.'):
 ListView(padding:const EdgeInsets.all(16),children:[for(final n in entries)_card(ListTile(
 leading:const Icon(Icons.notifications_active_outlined,color:_pink),
 title:Text(_s(n,'title'),style:const TextStyle(color:_navy,fontWeight:FontWeight.w700)),
 subtitle:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(_s(n,'body')),const SizedBox(height:4),Text(_time(n['created_at']),style:const TextStyle(fontSize:11,color:_muted))]),
 ))]));
}

// Own the controller for the full dialog route lifetime, including exit animation.
class _ConsultationEditDialog extends StatefulWidget {
 const _ConsultationEditDialog({required this.initial,required this.label,required this.maxLength,this.meet=false});
 final String initial,label; final int maxLength; final bool meet;
 @override State<_ConsultationEditDialog> createState()=>_ConsultationEditDialogState();
}
class _ConsultationEditDialogState extends State<_ConsultationEditDialog>{
 late final TextEditingController controller; final form=GlobalKey<FormState>();
 @override void initState(){super.initState();controller=TextEditingController(text:widget.initial);}
 @override void dispose(){controller.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>AlertDialog(
 title:Text(widget.label),backgroundColor:const Color(0xFFFFF7FC),
 content:Form(key:form,child:TextFormField(controller:controller,keyboardType:widget.meet?TextInputType.url:TextInputType.multiline,maxLength:widget.maxLength,minLines:widget.meet?1:3,maxLines:widget.meet?3:6,decoration:InputDecoration(hintText:widget.meet?'https://meet.google.com/abc-defg-hij':widget.label),validator:(v)=>widget.meet&&!RegExp(r'^https://meet\.google\.com/[a-z]{3}-[a-z]{4}-[a-z]{3}(?:[/?#].*)?$').hasMatch(v?.trim()??'')?'Enter a valid Google Meet URL':null)),
 actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Cancel')),FilledButton(style:FilledButton.styleFrom(backgroundColor:_pink),onPressed:(){if(form.currentState!.validate()){FocusScope.of(context).unfocus();Navigator.pop(context,controller.text.trim());}},child:const Text('Save'))]);
}
