import 'admin_education_screen.dart';
import 'package:material_ui/material_ui.dart';
import '../../controllers/physical_consultation_controller.dart';
import '../../utils/app_styles.dart';
import '../../widgets/confirmation_dialog.dart';
import '../../widgets/error_dialog.dart';
import '../../widgets/snackbar.dart';

class DoctorScheduleScreen extends StatefulWidget {
  const DoctorScheduleScreen({super.key, required this.branchId, required this.branchName});
  final int branchId;
  final String branchName;
  @override
  State<DoctorScheduleScreen> createState() => _DoctorScheduleScreenState();
}

class _DoctorScheduleScreenState extends State<DoctorScheduleScreen> {
  final _controller = PhysicalConsultationController();
  final Set<int> _selected = {};
  String _search = '', _sort = 'name';
  List<Map<String,dynamic>> get _visible {
    final rows = _doctors.where((r)=> '${r['doctor_name']}'.toLowerCase().contains(_search.toLowerCase())).toList();
    rows.sort((a,b){
      final cmp='${a['doctor_name']}'.compareTo('${b['doctor_name']}');
      if(_sort=='reverse') return -cmp;
      if(_sort=='scheduled') { final n=(b['scheduled_day']==true?1:0)-(a['scheduled_day']==true?1:0); return n==0?cmp:n; }
      if(_sort=='unscheduled') { final n=(a['scheduled_day']==true?1:0)-(b['scheduled_day']==true?1:0); return n==0?cmp:n; }
      return cmp;
    }); return rows;
  }
  bool _canSelect(Map<String,dynamic> row)=>row['scheduled_day']!=true;

  late DateTime _day;
  List<Map<String, dynamic>> _doctors = [];
  bool _loading = true, _busy = false, _failed = false;
  int _generation = 0;
  static const _navy = Color(0xFF17214A);
  static const _lavender = Color(0xFFE9DFF7);
  static const _cardColor = Color(0xFFFFF7FB);
  bool get _blocked => _loading || _busy || _failed;
  DateTime get _today {
    final now = DateTime.now().toUtc().add(const Duration(hours: 8));
    return DateTime(now.year, now.month, now.day);
  }
  String get _dateLabel => '${_day.day}/${_day.month}/${_day.year}';
  int _id(Map<String,dynamic> row) => (row['doctor_id'] as num).toInt();
  int _count(Map<String,dynamic> row, String key) => (row[key] as num?)?.toInt() ?? 0;

  @override
  void initState() {
    super.initState();
    _day = _today;
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    final request = ++_generation;
    final date = _day;
    setState(() { _loading = true; _failed = false; _selected.clear(); });
    try {
      final rows = await _controller.adminSchedule(date);
      if (!mounted || request != _generation) return;
      setState(() { _doctors = rows.where((r)=>r['hospital_branch_id']==widget.branchId).toList(); _loading = false; });
    } catch (e) {
      _controller.api.log('admin_schedule_failed', e.runtimeType);
      if (!mounted || request != _generation) return;
      setState(() { _loading = false; _failed = true; _doctors = []; });
    }
  }

  Future<void> _pickDate() async {
    final today = _today;
    final result = await showDatePicker(context: context,
      initialDate: _day.isBefore(today) ? today : _day,
      firstDate: today, lastDate: today.add(const Duration(days: 90)));
    if (result == null || !mounted || _busy) return;
    setState(() => _day = result);
    await _load();
  }

  Future<void> _save() async {
    if (_blocked || _selected.isEmpty) return;
    final ids = _selected.toList()..sort();
    final day = _day;
    final ok = await MomEaseConfirmationDialog.show(context,
      title: 'Save Schedule?',
      message: '${ids.length} doctors\n$_dateLabel',
      confirmText: 'Save');
    if (!ok || !mounted || _blocked || day != _day) return;
    setState(() => _busy = true);
    try {
      final result = await _controller.adminAddDay(day, ids);
      if (!mounted) return;
      final added = result['added'] ?? 0;
      final conflicts = result['conflicts'] ?? 0;
      final message = added == 0 ? 'No new slots added.' : '$added slots added.';
      MomEaseSnackBar.showSuccess(context, message: conflicts == 0 ? message : '$message\n$conflicts online conflicts skipped.');
      await _load();
    } catch (e) {
      _controller.api.log('admin_save_failed', e.runtimeType);
      if (mounted) await MomEaseErrorDialog.show(context, message: 'Unable to save schedule.\nPlease try again.');
      if (mounted) await _load();
    } finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _remove(Map<String,dynamic> row) async {
    if (_blocked) return;
    final day = _day;
    final ok = await MomEaseConfirmationDialog.show(context,
      title: 'Remove available slots?',
      message: '${row['doctor_name']}\n$_dateLabel\nBooked times are kept.',
      confirmText: 'Remove', isDestructive: true);
    if (!ok || !mounted || _blocked || day != _day) return;
    setState(() => _busy = true);
    try {
      final count = await _controller.removeDay(day, doctorId: _id(row));
      if (!mounted) return;
      MomEaseSnackBar.showSuccess(context, message: '$count slots removed.');
      await _load();
    } catch (e) {
      _controller.api.log('admin_remove_failed', e.runtimeType);
      if (mounted) await MomEaseErrorDialog.show(context, message: 'Unable to remove slots.\nPlease try again.');
      if (mounted) await _load();
    } finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _booked(Map<String,dynamic> doctor) async {
    final day=_day;
    try {
      final rows=await _controller.adminBooked(day,_id(doctor));
      if(!mounted||day!=_day)return;
      await Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>_AdminBookedScreen(controller:_controller,doctorName:'${doctor['doctor_name']}',rows:rows)));
      if(mounted)await _load();
    }catch(e){if(mounted)await MomEaseErrorDialog.show(context,message:'Unable to load bookings.');}
  }

  Widget _card(Widget child) => Container(
    margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(color: _cardColor, borderRadius: BorderRadius.circular(17),
      border: Border.all(color: const Color(0xFFF7E5EF))), child: child);
  Widget _title(String label) => Text(label, style: const TextStyle(color: _navy, fontSize: 17, fontWeight: FontWeight.w800));
  Widget _muted(String label) => Text(label, style: const TextStyle(color: AppStyles.textGrey, fontSize: 13));

  Widget _slotPreview(Map<String,dynamic> row){
    final slots=(row['time_slots'] as List? ?? []).whereType<Map>().toList();
    if(slots.isEmpty)return _muted('Time slots unavailable.');
    return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[for(final morning in [true,false])...[ _muted(morning?'Morning':'Afternoon'),const SizedBox(height:5),Wrap(spacing:6,runSpacing:6,children:[for(final slot in slots)if((DateTime.parse(slot['start_at'].toString()).toUtc().add(const Duration(hours:8)).hour<12)==morning)Builder(builder:(_){final d=DateTime.parse(slot['start_at'].toString()).toUtc().add(const Duration(hours:8));final booked=slot['status']=='booked';return Container(padding:const EdgeInsets.all(8),decoration:BoxDecoration(color:booked?const Color(0xFFE9DFF7):const Color(0xFFE2F4EA),borderRadius:BorderRadius.circular(8)),child:Text('${d.hour.toString().padLeft(2,'0')}:${d.minute.toString().padLeft(2,'0')} · ${booked?'Booked':'Available'}',style:const TextStyle(fontSize:11,color:_navy)));})]),const SizedBox(height:8)]]);
  }
  Widget _doctor(Map<String,dynamic> row) {
    final id = _id(row), available = _count(row,'available'), booked = _count(row,'booked'), total = _count(row,'total');
    return _card(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        const CircleAvatar(backgroundColor: _lavender, child: Icon(Icons.medical_services_outlined, color: _navy)),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${row['doctor_name']}', style: const TextStyle(color: _navy, fontWeight: FontWeight.w700)),
          Align(alignment:Alignment.centerLeft,child:Container(padding:const EdgeInsets.symmetric(horizontal:8,vertical:4),decoration:BoxDecoration(color:total==16?const Color(0xFFD8F5F0):total>0?const Color(0xFFFFF0D9):const Color(0xFFF0EDF2),borderRadius:BorderRadius.circular(10)),child:Text(total==16?'All slots':total>0?'Partial schedule':'Not scheduled',style:TextStyle(fontSize:11,fontWeight:FontWeight.w600,color:total==16?const Color(0xFF117A72):total>0?const Color(0xFF98661F):AppStyles.textGrey)))),
        ])),
        Checkbox(value: _selected.contains(id), activeColor: AppStyles.pink,
          onChanged: _blocked || !_canSelect(row) ? null : (v) => setState(() { if (v == true) { _selected.add(id); } else { _selected.remove(id); } })),
      ]),
      const SizedBox(height: 8),
      Text(total == 0 ? 'No active slots' : '$available available · $booked booked',
        style: TextStyle(color: total == 0 ? AppStyles.textGrey : const Color(0xFF23734D), fontWeight: FontWeight.w600)),
      const SizedBox(height:6),_muted('$total / 16 physical slots'),
      if(total==16)...[const SizedBox(height:6),_muted('9:00 AM – 12:00 PM'),_muted('1:00 PM – 6:00 PM')],
      if(total>0)ExpansionTile(tilePadding:EdgeInsets.zero,childrenPadding:const EdgeInsets.only(bottom:8),title:const Text('View time slots',style:TextStyle(color:Color(0xFF8065A7),fontSize:13,fontWeight:FontWeight.w600)),children:[_slotPreview(row)]),
      if (available > 0) Align(alignment: Alignment.centerRight, child: TextButton(
        onPressed: _blocked ? null : () => _remove(row), child: const Text('Remove unbooked slots'))),
      if (booked > 0) TextButton(onPressed: _blocked?null:()=>_booked(row),child:const Text('Manage booked appointments')),
    ]));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    appBar: AppBar(backgroundColor: Colors.white, surfaceTintColor: Colors.white, elevation: 0, centerTitle: true,
      automaticallyImplyLeading: false,
      leading: IconButton(tooltip: 'Back', icon: const Icon(Icons.arrow_back_ios_new_rounded, color: _navy, size: 22), onPressed: _busy ? null : () => Navigator.maybePop(context)),
      title: const Text('Doctor Schedule', style: TextStyle(color: _navy, fontSize: 18, fontWeight: FontWeight.w800))),
    body: SafeArea(child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 640),
      child: Column(children: [
        Expanded(child: RefreshIndicator(onRefresh: () async { if (!_busy) await _load(); }, child: ListView(
          physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(16), children: [
            _card(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _muted('Hospital branch'),Text(widget.branchName.split(' - ').last,style:const TextStyle(color:Color(0xFF8065A7),fontSize:16,fontWeight:FontWeight.w700)), const SizedBox(height: 10), _muted('Working date'),
              OutlinedButton.icon(onPressed: _busy ? null : _pickDate, icon: const Icon(Icons.calendar_today_outlined), label: Text(_dateLabel,style:const TextStyle(color:Color(0xFF8065A7),fontWeight:FontWeight.w700))),
              const SizedBox(height: 8), _muted('30-minute appointments\n9 AM–12 PM · 1 PM–6 PM (MYT)'),
              const SizedBox(height: 6), _muted('Previously removed times stay closed.'),
            ])),
            _title('Select doctors'), const SizedBox(height: 6),
            TextField(onChanged:(v)=>setState((){_search=v;_selected.clear();}),decoration:InputDecoration(suffixIcon:const Icon(Icons.search_rounded,color:Color(0xFF8065A7)),hintText:'Search doctor name',hintStyle:const TextStyle(fontSize:13),isDense:true,filled:true,fillColor:const Color(0xFFF7F4F8),border:OutlineInputBorder(borderRadius:BorderRadius.circular(28),borderSide:BorderSide.none))),
            const SizedBox(height:8),
            DropdownButtonFormField<String>(initialValue:_sort,isExpanded:true,style:const TextStyle(color:_navy,fontSize:13,fontWeight:FontWeight.w600),decoration:InputDecoration(labelText:'Sort by',isDense:true,contentPadding:const EdgeInsets.symmetric(horizontal:12,vertical:10),border:OutlineInputBorder(borderRadius:BorderRadius.circular(14))),items:const [DropdownMenuItem(value:'name',child:Text('Name A–Z')),DropdownMenuItem(value:'reverse',child:Text('Name Z–A')),DropdownMenuItem(value:'scheduled',child:Text('Scheduled first')),DropdownMenuItem(value:'unscheduled',child:Text('Not scheduled first'))],onChanged:(v)=>setState(()=>_sort=v??'name')),
            const SizedBox(height: 10),
            if (_loading) const Center(child: CircularProgressIndicator(color: AppStyles.pink))
            else if (_failed) _card(Column(children: [const Text('Unable to load doctors.'), TextButton(onPressed: _load, child: const Text('Retry'))]))
            else if (_doctors.isEmpty) _card(_muted('No active doctors'))
            else ...[
              Row(children: [Expanded(child: _muted('${_selected.length} selected')), TextButton(onPressed: _blocked ? null : () => setState(() { final ids=_visible.where(_canSelect).map(_id).toSet(); if(ids.every(_selected.contains)){_selected.removeAll(ids);}else{_selected.addAll(ids);} }), child: Text(_visible.where(_canSelect).isNotEmpty && _visible.where(_canSelect).every((r)=>_selected.contains(_id(r)))?'Clear all':'Select all'))]),
              if(_visible.isEmpty)_muted('No matching doctors'),
              for (final row in _visible) _doctor(row),
            ],
          ]))),
        Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 12), child: AppStyles.primaryActionButton(
          label: 'Save Schedule (${_selected.length})', isLoading: _busy, onPressed: _blocked || _selected.isEmpty ? null : _save)),
      ]),
    ))),
  );
}

class AdminScheduleServicesScreen extends StatelessWidget {
  const AdminScheduleServicesScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    appBar: _scheduleBar(context, 'Services'),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          color: const Color(0xFFFFF7FB),
          child: ListTile(
            leading: const Icon(Icons.calendar_month_outlined, color: Color(0xFF8065A7)),
            title: const Text('Doctor Schedule', style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF17214A))),
            subtitle: const Text('Manage physical consultation schedules'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const _BranchScreen())),
          ),
        ),
        Card(
          color: const Color(0xFFFFF7FB),
          child: ListTile(
            leading: const Icon(Icons.menu_book_outlined, color: Color(0xFF8065A7)),
            title: const Text('Education Management', style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF17214A))),
            subtitle: const Text('Manage pregnancy education resources'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              debugPrint('[AdminServices] event=education_opened');
              Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AdminEducationScreen()));
            },
          ),
        ),
      ],
    ),
  );
}
AppBar _scheduleBar(BuildContext context,String title)=>AppBar(backgroundColor:Colors.white,surfaceTintColor:Colors.white,elevation:0,centerTitle:true,automaticallyImplyLeading:false,leading:IconButton(tooltip:'Back',icon:const Icon(Icons.arrow_back_ios_new_rounded,size:22,color:Color(0xFF17214A)),onPressed:()=>Navigator.maybePop(context)),title:Text(title,style:const TextStyle(color:Color(0xFF17214A),fontSize:18,fontWeight:FontWeight.w800)));
class _BranchScreen extends StatefulWidget {
  const _BranchScreen();
  @override State<_BranchScreen> createState()=>_BranchScreenState();
}
class _BranchScreenState extends State<_BranchScreen>{
  final c=PhysicalConsultationController();
  late Future<List<Map<String,dynamic>>> data;
  String query='';
  @override void initState(){super.initState();data=_load();}
  Future<List<Map<String,dynamic>>> _load() async {
    final now=DateTime.now().toUtc().add(const Duration(hours:8));
    final result=await Future.wait([c.adminBranches(),c.adminSchedule(DateTime(now.year,now.month,now.day))]);
    final rows=<Map<String,dynamic>>[for(final b in result[0]) {...b,'count':result[1].where((d)=>d['hospital_branch_id']==b['id']).length}];
    return rows.where((b)=>(b['count'] as int)>0).toList()..sort((a,b)=>'${a['hospital_name']}'.compareTo('${b['hospital_name']}')); 
  }
  @override Widget build(BuildContext context)=>Scaffold(backgroundColor:Colors.white,appBar:_scheduleBar(context,'Select Hospital Branch'),body:SafeArea(child:Column(children:[Padding(padding:const EdgeInsets.all(16),child:TextField(onChanged:(v)=>setState(()=>query=v),decoration:InputDecoration(suffixIcon:const Icon(Icons.search_rounded,color:Color(0xFF8065A7)),hintText:'Search hospital branch',hintStyle:const TextStyle(fontSize:13),isDense:true,filled:true,fillColor:const Color(0xFFF7F4F8),border:OutlineInputBorder(borderRadius:BorderRadius.circular(28),borderSide:BorderSide.none)))),Expanded(child:FutureBuilder<List<Map<String,dynamic>>>(future:data,builder:(context,snapshot){if(snapshot.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());if(snapshot.hasError)return Center(child:TextButton(onPressed:()=>setState(()=>data=_load()),child:const Text('Unable to load. Retry')));final rows=(snapshot.data??[]).where((b)=>'${b['hospital_name']} ${b['state']} ${b['city']}'.toLowerCase().contains(query.toLowerCase())).toList();if(rows.isEmpty)return const Center(child:Text('No matching branches'));return ListView(padding:const EdgeInsets.symmetric(horizontal:16),children:[for(final b in rows)Card(elevation:0,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(14),side:const BorderSide(color:Color(0xFFF0E6ED))),color:const Color(0xFFFFF7FB),child:ListTile(contentPadding:const EdgeInsets.symmetric(horizontal:14,vertical:10),leading:const Icon(Icons.local_hospital_outlined,color:Color(0xFF8065A7)),title:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('${b['hospital_name']}'.split(' - ').first,style:const TextStyle(color:Color(0xFF17214A),fontSize:13,fontWeight:FontWeight.w600)),const SizedBox(height:4),Text('${b['hospital_name']}'.split(' - ').last,style:const TextStyle(color:Color(0xFF8065A7),fontSize:15,fontWeight:FontWeight.w700))]),subtitle:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('${b['state']}',style:const TextStyle(fontSize:12,color:AppStyles.textGrey)),const SizedBox(height:3),Text("${b['count']} active ${b['count']==1?'doctor':'doctors'}",style:const TextStyle(fontSize:12,color:Color(0xFF23734D)))]),enabled:b['count']!=0,trailing:const Icon(Icons.chevron_right),onTap:b['count']==0?null:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>DoctorScheduleScreen(branchId:(b['id'] as num).toInt(),branchName:'${b['hospital_name']}')))))]);}))])));
}
class _AdminBookedScreen extends StatefulWidget {
  const _AdminBookedScreen({required this.controller,required this.doctorName,required this.rows});
  final PhysicalConsultationController controller;final String doctorName;final List<Map<String,dynamic>> rows;
  @override State<_AdminBookedScreen> createState()=>_AdminBookedScreenState();
}
class _AdminBookedScreenState extends State<_AdminBookedScreen>{
  bool busy=false;
  Future<void> _cancel(Map<String,dynamic> r) async {
    final ok=await MomEaseConfirmationDialog.show(context,title:'Cancel Appointment?',message:'Doctor unavailable.\nPatient must book again.',confirmText:'Cancel booking',isDestructive:true);
    if(!ok||!mounted||busy)return;
    setState(()=>busy=true);
    try{await widget.controller.cancel((r['appointment_id'] as num).toInt());if(!mounted)return;setState(()=>widget.rows.remove(r));MomEaseSnackBar.showSuccess(context,message:'Appointment cancelled.');}
    catch(e){if(mounted)await MomEaseErrorDialog.show(context,message:'Unable to cancel.\nRefresh and try again.');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(backgroundColor:Colors.white,appBar:_scheduleBar(context,'Booked Appointments'),body:ListView(padding:const EdgeInsets.all(16),children:[Text(widget.doctorName,style:const TextStyle(color:Color(0xFF17214A),fontWeight:FontWeight.w700,fontSize:18)),const SizedBox(height:12),if(widget.rows.isEmpty)const Text('No upcoming bookings'),for(final r in widget.rows)Card(color:const Color(0xFFFFF7FB),child:ListTile(title:Text(_label(r['start_at']),style:const TextStyle(fontWeight:FontWeight.w700)),subtitle:const Text('Confirmed'),trailing:TextButton(onPressed:busy?null:()=>_cancel(r),child:const Text('Cancel booking'))))]));
  String _label(Object? raw){final d=DateTime.parse(raw.toString()).toUtc().add(const Duration(hours:8));return '${d.day}/${d.month}/${d.year}  ·  ${d.hour.toString().padLeft(2,'0')}:${d.minute.toString().padLeft(2,'0')}';}
}
