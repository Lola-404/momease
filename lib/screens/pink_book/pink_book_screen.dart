import 'dart:typed_data';
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../models/health_record_model.dart';
import '../../services/health_records_service.dart';
import '../pregnant_woman/health_records_screen.dart';
import '../../services/pink_book_service.dart';
import '../../utils/app_styles.dart';
import '../../widgets/confirmation_dialog.dart';
import '../../widgets/error_dialog.dart';
import '../../widgets/success_dialog.dart';

const _navy=Color(0xFF17214A), _pink=Color(0xFFD91C78), _pale=Color(0xFFFDF0F7);
String _txt(dynamic v)=>v==null||v.toString().trim().isEmpty?'Not recorded':v.toString();
String _date(dynamic v){final d=DateTime.tryParse('$v');if(d==null)return 'Not recorded';return (d.isUtc?d.add(const Duration(hours:8)):d).toIso8601String().substring(0,10);}
String _week(dynamic visit,dynamic edd){final a=DateTime.tryParse(_date(visit)), b=DateTime.tryParse(_date(edd));if(a==null||b==null)return 'Not recorded';final n=280-b.difference(a).inDays;return n<0||n>315?'Not recorded':'${n~/7}w ${n%7}d';}
String _pdfText(dynamic v)=>_txt(v).replaceAll(RegExp(r'[^\x20-\x7E\n\r]'),'[?]');
Widget _card(List<Widget> children)=>Card(color:_pale,elevation:0,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(16)),child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:children)));
Widget _heading(String text)=>Padding(padding:const EdgeInsets.symmetric(vertical:8),child:Text(text,style:const TextStyle(color:_navy,fontSize:18,fontWeight:FontWeight.w800)));
Widget _line(String label,dynamic value)=>Padding(padding:const EdgeInsets.symmetric(vertical:7),child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(flex:5,child:Text(label,style:const TextStyle(color:Color(0xFF786477),fontSize:12))),const SizedBox(width:12),Expanded(flex:5,child:Text(_txt(value),textAlign:TextAlign.end,style:const TextStyle(color:_navy,fontSize:13,fontWeight:FontWeight.w600)))]));
Widget _paragraph(String label,dynamic value)=>Padding(padding:const EdgeInsets.only(bottom:12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(label,style:const TextStyle(color:_navy,fontSize:13,fontWeight:FontWeight.w700)),const SizedBox(height:5),Text(_txt(value),style:const TextStyle(color:_navy,fontSize:13,height:1.45))]));
// Split existing notes only at line/sentence boundaries. Never infer clinical findings.
List<String> _noteItems(dynamic value){final text=value?.toString().trim()??'';if(text.isEmpty)return [];return text.split(RegExp(r'\r?\n+|(?<=[.!?])\s+(?=[A-Z])')).map((v)=>v.trim()).where((v)=>v.isNotEmpty).toList();}
Widget _notePoints(String label,dynamic value,{bool highlighted=false})=>Padding(padding:const EdgeInsets.only(bottom:12),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Row(children:[Icon(highlighted?Icons.favorite_border:Icons.assignment_outlined,color:_pink,size:18),const SizedBox(width:7),Expanded(child:Text(label,style:const TextStyle(color:_navy,fontWeight:FontWeight.w700,fontSize:13)))]),const SizedBox(height:8),Container(padding:const EdgeInsets.all(10),decoration:BoxDecoration(color:highlighted?_pale:Colors.white,borderRadius:BorderRadius.circular(12)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[if(_noteItems(value).isEmpty)const Text('Not recorded'),for(final item in _noteItems(value))Padding(padding:const EdgeInsets.only(bottom:6),child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[const Padding(padding:EdgeInsets.only(top:5),child:Icon(Icons.circle,color:_pink,size:6)),const SizedBox(width:9),Expanded(child:Text(item,style:const TextStyle(color:_navy,fontSize:13,height:1.4)))]))]))]));
Color _severity(dynamic value){switch('$value'.trim().toLowerCase()){case 'severe':return const Color(0xFFC62828);case 'moderate':return const Color(0xFFEF7900);case 'mild':return const Color(0xFF008F91);default:return Colors.grey;}}
Widget _severityLabel(dynamic value)=>Text(_txt(value),style:TextStyle(color:_severity(value),fontSize:12,fontWeight:FontWeight.w700));
AppBar _bar(String title,{List<Widget>? actions})=>AppBar(backgroundColor:Colors.white,surfaceTintColor:Colors.white,centerTitle:true,foregroundColor:_navy,leading:Builder(builder:(context)=>Navigator.canPop(context)?IconButton(tooltip:'Back',icon:const Icon(Icons.arrow_back_ios_new_rounded),onPressed:()=>Navigator.maybePop(context)):const SizedBox.shrink()),title:Text(title,style:const TextStyle(fontSize:18,fontWeight:FontWeight.w800)),actions:actions);
Future<void> _error(BuildContext c,String message)=>MomEaseErrorDialog.show(c,message:message);

class _Field {
 const _Field(this.key,this.label,{this.unit='',this.kind='number',this.required=false,this.max=100.0,this.zero=false,this.options=const []});
 final String key,label,unit,kind;final bool required,zero;final double max;final List<String> options;
 String get title=>unit.isEmpty?label:'$label ($unit)';
}
const _visitFields=[
 _Field('maternal_weight','Maternal Weight',unit:'kg',required:true,max:500),
 _Field('systolic_bp','Systolic Blood Pressure',unit:'mmHg',kind:'integer',required:true,max:350),
 _Field('diastolic_bp','Diastolic Blood Pressure',unit:'mmHg',kind:'integer',required:true,max:350),
 _Field('fetal_heart_rate','Fetal Heart Rate',unit:'bpm',kind:'integer',max:350),
 _Field('fundal_height','Fundal Height',unit:'cm'),
 _Field('urine_protein','Urine Protein',kind:'choice',options:['Negative','Trace','1+','2+','3+','4+']),
 _Field('fetal_weight_g','Estimated Fetal Weight',unit:'g',max:15000),
 _Field('haemoglobin','Haemoglobin',unit:'g/dL',max:30),
 _Field('blood_glucose','Blood Glucose',unit:'mmol/L'),
 _Field('glucose_type','Glucose Test Type',kind:'choice',options:['Fasting','Random','OGTT 1h','OGTT 2h']),
 _Field('fetal_presentation','Fetal Presentation',kind:'choice',options:['Cephalic','Breech','Transverse','Other']),
 _Field('afi','Amniotic Fluid Index',unit:'cm',zero:true),
 _Field('measurement_notes','Measurement Notes / Not Measured Reason',kind:'text'),
];
const _profileFields=[
 _Field('blood_group','Blood Group & Rh',kind:'choice',options:['A+','A-','B+','B-','AB+','AB-','O+','O-','Unknown']),
 _Field('height_cm','Maternal Height',unit:'cm',max:300),_Field('pre_weight_kg','Pre-pregnancy Weight',unit:'kg',max:500),
 _Field('lmp','Last Menstrual Period',kind:'date'),_Field('confirmed_edd','Doctor-confirmed EDD',kind:'date'),
 _Field('gravida','Gravida',kind:'integer',zero:true),_Field('para','Para',kind:'integer',zero:true),
 _Field('pregnancy_type','Pregnancy Type',kind:'choice',options:['Singleton','Multiple','Unknown']),
 _Field('conditions','Medical Conditions',kind:'text'),_Field('allergies','Allergies',kind:'text'),
];

Widget _patientAvatar(dynamic url,{double radius=25}) {
 final value=url is String?url.trim():'';
 final fallback=Icon(Icons.person_outline,color:_pink,size:radius*1.1);
 return CircleAvatar(radius:radius,backgroundColor:const Color(0xFFF5D3E7),child:value.isEmpty?fallback:ClipOval(child:Image.network(value,width:radius*2,height:radius*2,fit:BoxFit.cover,errorBuilder:(_,_,_)=>fallback,loadingBuilder:(_,child,progress)=>progress==null?child:fallback)));
}
String _patientDate(dynamic value){final d=DateTime.tryParse(_date(value));if(d==null)return 'Not recorded';return '${d.day} ${const ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'][d.month-1]} ${d.year}';}

class PinkBookPatientsScreen extends StatefulWidget {
 const PinkBookPatientsScreen({super.key});
 @override State<PinkBookPatientsScreen> createState()=>_PatientsState();
}
class _PatientsState extends State<PinkBookPatientsScreen>{
 final api=PinkBookService();
 List<Map<String,dynamic>> patients=[];
 bool loading=true,failed=false;
 String query='',sort='Latest first';
 @override void initState(){super.initState();_load();}
 Future<void> _load()async{if(!mounted)return;setState(()=>loading=true);try{final rows=await api.patients();if(mounted)setState((){patients=rows;failed=false;});}catch(e){debugPrint('[PinkBook] patients ${e.runtimeType}');if(mounted)setState(()=>failed=true);}finally{if(mounted)setState(()=>loading=false);}}
 List<Map<String,dynamic>> get _shown {
   final rows=patients.where((r)=>_txt(r['full_name']).toLowerCase().contains(query.trim().toLowerCase())).toList();
   rows.sort((a,b){final name=_txt(a['full_name']).toLowerCase().compareTo(_txt(b['full_name']).toLowerCase());if(sort=='Name A–Z')return name;final x=DateTime.tryParse('${a['last_checkup']}'),y=DateTime.tryParse('${b['last_checkup']}');if(x==null)return y==null?name:1;if(y==null)return -1;final c=sort=='Oldest first'?x.compareTo(y):y.compareTo(x);return c==0?name:c;});
   return rows;
 }
 Widget _sortMenu()=>PopupMenuButton<String>(tooltip:'Sort by last check-up',color:Colors.white,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(12)),position:PopupMenuPosition.under,onSelected:(v)=>setState(()=>sort=v),itemBuilder:(_)=>[for(final item in ['Latest first','Oldest first','Name A–Z'])PopupMenuItem<String>(value:item,child:Container(width:double.infinity,padding:const EdgeInsets.symmetric(vertical:9,horizontal:6),decoration:BoxDecoration(color:item==sort?_pale:Colors.white,borderRadius:BorderRadius.circular(8)),child:Text(item,style:TextStyle(color:item==sort?_pink:_navy,fontWeight:item==sort?FontWeight.w700:FontWeight.normal))))],child:Container(padding:const EdgeInsets.symmetric(horizontal:12,vertical:11),decoration:BoxDecoration(border:Border.all(color:const Color(0xFFE2B1CE)),borderRadius:BorderRadius.circular(12)),child:Row(mainAxisSize:MainAxisSize.min,children:[Text(sort,style:const TextStyle(color:_navy,fontSize:13,fontWeight:FontWeight.w600)),const SizedBox(width:6),const Icon(Icons.keyboard_arrow_down,color:_pink,size:19)])));
 @override Widget build(BuildContext context){final rows=_shown;return Scaffold(backgroundColor:Colors.white,appBar:_bar('My Patients'),body:SafeArea(child:loading?const Center(child:CircularProgressIndicator(color:_pink)):RefreshIndicator(onRefresh:_load,child:ListView(physics:const AlwaysScrollableScrollPhysics(),padding:const EdgeInsets.all(16),children:[TextField(onChanged:(v)=>setState(()=>query=v),decoration:InputDecoration(hintText:'Search patient name',prefixIcon:const Icon(Icons.search),border:OutlineInputBorder(borderRadius:BorderRadius.circular(14)))),const SizedBox(height:12),Wrap(alignment:WrapAlignment.spaceBetween,crossAxisAlignment:WrapCrossAlignment.center,spacing:10,runSpacing:8,children:[Text('${rows.length} patients found',style:const TextStyle(color:Colors.grey,fontSize:12)),_sortMenu()]),const SizedBox(height:12),if(failed)_card([const Text('Unable to load patients. Pull down to retry.'),TextButton(onPressed:_load,child:const Text('Retry'))])else if(rows.isEmpty)_card([Text(patients.isEmpty?'No patients with confirmed or completed physical appointments.':'No patients found.')])else for(final p in rows)_card([ListTile(contentPadding:EdgeInsets.zero,leading:_patientAvatar(p['avatar_url']),title:Text(_txt(p['full_name']),style:const TextStyle(color:_navy,fontWeight:FontWeight.w700)),subtitle:Text('Last check-up: ${_patientDate(p['last_checkup'])}'),trailing:const Icon(Icons.chevron_right,color:_pink),onTap:()async{await Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>PinkBookScreen(doctor:true,patientId:p['patient_id'].toString())));if(mounted)await _load();})])]))));}
}

class PinkBookScreen extends StatefulWidget {
 const PinkBookScreen({super.key,this.doctor=false,this.patientId,this.appointmentId,this.openEditor=false,this.openRecords=false});
 final bool doctor,openEditor,openRecords;final String? patientId;final int? appointmentId;
 @override State<PinkBookScreen> createState()=>_PinkBookState();
}
class _PinkBookState extends State<PinkBookScreen>{
 final scroll=ScrollController();
 @override void dispose(){scroll.dispose();super.dispose();}
 void _switchTab(int value,{int? metric}){setState((){tab=value;if(metric!=null){selectedMetric=metric;recentOnly=false;}});if(scroll.hasClients)scroll.jumpTo(0);}
 final api=PinkBookService();Map<String,dynamic> data={};String? patient;bool loading=true,failed=false,busy=false,opened=false;int tab=0; int? recordAppointment;
 bool historyNewest=true; String historyFilter="all"; DateTime? historyDate; String? expandedVisit;
 Map<String,dynamic> get profile=>Map<String,dynamic>.from(data['profile'] as Map? ?? {});
 List<Map<String,dynamic>> get visits=>PinkBookService.rows(data['visits']);
 List<Map<String,dynamic>> get appointments=>PinkBookService.rows(data['appointments']);
 List<Map<String,dynamic>> get symptoms=>PinkBookService.rows(data['symptoms']);
 dynamic get edd=>profile['confirmed_edd']??data['existing_edd'];
 @override void initState(){super.initState();if(widget.openRecords)tab=3;recordAppointment=widget.appointmentId;_load();}
 Future<void> _load()async{
  if(!mounted)return;setState(()=>loading=true);
  try{patient=widget.patientId??(widget.appointmentId!=null?await api.appointmentPatient(widget.appointmentId!):null);final r=await api.report(patient);patient=r['patient_id'].toString();
   if(!mounted)return;setState((){data=r;failed=false;loading=false;});
   if(widget.openEditor&&!opened&&widget.appointmentId!=null){opened=true;WidgetsBinding.instance.addPostFrameCallback((_){if(mounted)_editVisit(widget.appointmentId!);});}
  }catch(e){debugPrint('[PinkBook] report ${e.runtimeType}');if(mounted)setState((){failed=true;loading=false;data={};});}
 }
 Future<void> _editProfile()async{if(!widget.doctor||patient==null)return;final saved=await Navigator.push<bool>(context,MaterialPageRoute(builder:(_)=>_PinkEditor(profile:true,initial:profile,save:(v)async{await api.saveProfile(patient!,v);return null;})));if(saved==true&&mounted)await _load();}
 Map<String,dynamic>? _visitFor(int id){for(final v in visits){if(v['appointment_id']==id)return v;}return null;}
 Future<void> _editVisit(int id)async{if(!widget.doctor)return;final old=_visitFor(id);if(old!=null&&old['doctor_user_id']!=api.currentUser){await _error(context,'Only the recording doctor can amend this visit.');return;}
 await Navigator.push<bool>(context,MaterialPageRoute(builder:(_)=>_PinkEditor(profile:false,initial:old??{},save:(v)=>api.saveVisit(id,v),openFiles:()=>_openRecordPage(id))));if(mounted)await _load();}
 Map<String,dynamic>? _appointmentFor(int id){for(final a in appointments){if(a['appointment_id']==id)return a;}return null;}
 DateTime? _appointmentDate(int id)=>DateTime.tryParse(_date(_appointmentFor(id)?['visit_at']));
 Future<void> _openRecordPage(int id)async{if(!widget.doctor||patient==null)return;await Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>HealthRecordsScreen(patientId:patient,appointmentId:id,appointmentDate:_appointmentDate(id),patientName:_txt(data['patient_name']))));if(mounted&&tab==3)await _load();}
 int selectedMetric=0; bool recentOnly=false;
 static const _clinicalMetrics=[_Metric('fetal_heart_rate','Fetal Heart Rate','bpm'),_Metric('fetal_weight_g','Estimated Fetal Weight','g'),_Metric('systolic_bp','Blood Pressure','mmHg'),_Metric('maternal_weight','Maternal Weight','kg'),_Metric('fundal_height','Fundal Height','cm'),_Metric('haemoglobin','Haemoglobin','g/dL')];
 List<_Metric> get _uiMetrics => widget.doctor ? _clinicalMetrics : [
   const _Metric('fetal_heart_rate', "Baby's Heart Rate", 'bpm'),
   const _Metric('fetal_weight_g', 'Est. Baby Weight', 'g'),
   ..._clinicalMetrics.skip(2),
 ];
 String _visitLabel(_Field field) {
   if (widget.doctor) return field.title;
   if (field.key == 'fetal_heart_rate') return "Baby's Heart Rate";
   if (field.key == 'fetal_weight_g') return 'Est. Baby Weight';
   return field.title;
 }
 static const _icons=[Icons.favorite_border,Icons.child_care,Icons.monitor_heart_outlined,Icons.monitor_weight_outlined,Icons.straighten,Icons.water_drop_outlined];
 String _displayDate(dynamic raw){final d=DateTime.tryParse(_date(raw));if(d==null)return 'Not recorded';return '${d.day} ${const ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'][d.month-1]} ${d.year}';}
 String _value(Map<String,dynamic> v,int i){final x=v[_uiMetrics[i].key];if(x==null)return 'Not measured';if(i==2)return v['diastolic_bp']==null?'Not measured':'$x/${v['diastolic_bp']}';return x is num&&x==x.roundToDouble()?x.toInt().toString():x.toString();}
 Widget _smallInfo(String label,String value)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(label,style:const TextStyle(fontSize:11,color:Color(0xFF786477))),const SizedBox(height:4),Text(value,style:const TextStyle(color:_navy,fontWeight:FontWeight.w700,fontSize:14))]);
 Widget _profileCard()=>_card([
 Row(children:[_patientAvatar(data['avatar_url'],radius:26),const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(_txt(data['patient_name']),style:const TextStyle(fontSize:20,color:_navy,fontWeight:FontWeight.w800)),Text(_week(DateTime.now(),edd)=='Not recorded'?'Gestational age not recorded':'${_week(DateTime.now(),edd).replaceFirst('w',' weeks').replaceFirst('d',' days')} pregnant',style:const TextStyle(color:_pink,fontSize:13)),Text('EDD: ${_displayDate(edd)}',style:const TextStyle(fontSize:12,color:Color(0xFF746477)))]))]),
 const SizedBox(height:12),const Divider(color:Color(0xFFEAD6E2)),const SizedBox(height:8),Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(child:_smallInfo('Blood Group',_txt(profile['blood_group']))),Expanded(child:_smallInfo('Pregnancy',_txt(profile['pregnancy_type']))),Expanded(child:_smallInfo('Gravida / Para',profile['gravida']==null||profile['para']==null?'Not recorded':'G${profile['gravida']} P${profile['para']}'))]),
 if(profile['confirmed_edd']==null)const Padding(padding:EdgeInsets.only(top:8),child:Text('EDD not yet confirmed by doctor.',style:TextStyle(fontSize:11))),
 if(widget.doctor)...[const SizedBox(height:10),OutlinedButton.icon(style:OutlinedButton.styleFrom(foregroundColor:_pink,side:const BorderSide(color:Color(0xFFE2B1CE)),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(10))),onPressed:_editProfile,icon:const Icon(Icons.edit_outlined,size:16),label:const Text('Edit Medical Profile'))],
 ExpansionTile(tilePadding:EdgeInsets.zero,title:const Text('More medical profile details',style:TextStyle(fontSize:12,color:_navy)),expandedCrossAxisAlignment:CrossAxisAlignment.stretch,children:[for(final f in _profileFields)_line(f.title,profile[f.key])])]);
 Widget _overview(){final latest=visits.isEmpty?null:visits.last;final completed=appointments.where((a)=>a['status']=='completed').toList()..sort((a,b)=>'${b['visit_at']}'.compareTo('${a['visit_at']}'));return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Row(children:[Expanded(child:_heading('Latest Check-up')),if(latest!=null)Text(_displayDate(latest['visit_at']),style:const TextStyle(fontSize:11,color:Color(0xFF786477)))]),if(latest==null)_card([const Text('No antenatal records yet.')])else GridView.count(crossAxisCount:2,shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),childAspectRatio:1.65,mainAxisSpacing:8,crossAxisSpacing:8,children:[for(var i=0;i<6;i++)_metricTile(latest,i)]),const SizedBox(height:12),_card([const Row(children:[Icon(Icons.assignment_outlined,color:_pink,size:19),SizedBox(width:8),Expanded(child:Text('Recently Reported Symptoms',style:TextStyle(fontWeight:FontWeight.w700,color:_navy)))]),const SizedBox(height:5),const Text('Patient-reported · Last 30 days',style:TextStyle(fontSize:12,color:Color(0xFF786477))),const Divider(color:Color(0xFFEAD6E2)),if(symptoms.isEmpty)const Text('No recent symptoms recorded.'),for(final s in symptoms.take(5))Padding(padding:const EdgeInsets.symmetric(vertical:6),child:Row(children:[Expanded(child:Text(_txt(s['name']),style:const TextStyle(color:_navy,fontSize:13))),_severityLabel(s['severity'])])),if(symptoms.length>5)ExpansionTile(title:Text('View all ${symptoms.length} symptoms'),children:[for(final s in symptoms.skip(5))ListTile(title:Text(_txt(s['name'])),subtitle:Text(_date(s['start_at'])),trailing:_severityLabel(s['severity']))])]),if(completed.isNotEmpty)_consultationCard(completed.first)]);}
 Widget _consultationCard(Map<String,dynamic> a)=>Container(margin:const EdgeInsets.symmetric(vertical:8),padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:Colors.white,border:Border.all(color:const Color(0xFFEAD6E2)),borderRadius:BorderRadius.circular(16)),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[const Text('Latest Consultation',style:TextStyle(color:_navy,fontSize:16,fontWeight:FontWeight.w800)),const SizedBox(height:10),Container(padding:const EdgeInsets.all(10),decoration:BoxDecoration(color:_pale,borderRadius:BorderRadius.circular(12)),child:Row(children:[_dateBadge(a['visit_at']),const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(_txt(a['doctor_name']),style:const TextStyle(color:_navy,fontWeight:FontWeight.w700)),const Text('Physical Consultation',style:TextStyle(fontSize:12,color:Colors.grey))]))])),const SizedBox(height:14),_notePoints('Consultation Notes',a['consultation_notes']),const Divider(color:Color(0xFFEAD6E2)),_notePoints("Medical Advice",a['medical_advice'],highlighted:true),Container(padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:_pale,borderRadius:BorderRadius.circular(12)),child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[const Icon(Icons.calendar_month_outlined,color:_pink),const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('${a['follow_up_details']??''}'.startsWith('Suggested follow-up:')?'Suggested Next Appointment':'Follow-up',style:const TextStyle(color:Color(0xFF786477),fontSize:12)),const SizedBox(height:5),Text('${a['follow_up_details']??''}'.startsWith('Suggested follow-up:')?'${a['follow_up_details']}'.replaceFirst('Suggested follow-up: ','').replaceFirst(RegExp(r'\.$'),''):_followLabel(a['follow_up_type']),style:const TextStyle(color:_navy,fontWeight:FontWeight.w700)),if(a['follow_up_details']!=null&&!'${a['follow_up_details']}'.startsWith('Suggested follow-up:'))Text(_txt(a['follow_up_details']))]))]))]));
 Widget _metricTile(Map<String,dynamic> v,int i)=>Material(color:const Color(0xFFFDF0F7),borderRadius:BorderRadius.circular(14),child:InkWell(borderRadius:BorderRadius.circular(14),onTap:()=>_switchTab(2,metric:i),child:Padding(padding:const EdgeInsets.all(10),child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisAlignment:MainAxisAlignment.center,children:[Row(children:[Icon(_icons[i],color:_pink,size:18),const Spacer(),const Icon(Icons.show_chart,color:Color(0xFFC88BAE),size:14)]),const SizedBox(height:4),Text(widget.doctor&&i==1?'Est. Fetal Weight':_uiMetrics[i].label,style:const TextStyle(fontSize:11,color:Color(0xFF786477)),maxLines:1,overflow:TextOverflow.ellipsis),const SizedBox(height:3),FittedBox(fit:BoxFit.scaleDown,child:Text.rich(TextSpan(style:const TextStyle(color:_navy,fontWeight:FontWeight.w800,fontSize:19),children:[TextSpan(text:_value(v,i)),if(_value(v,i)!='Not measured')TextSpan(text:' ${_uiMetrics[i].unit}',style:const TextStyle(fontSize:11,fontWeight:FontWeight.normal,color:Color(0xFF786477)))]))) ]))));
 Widget _historySelect<T>(T value,List<DropdownMenuItem<T>> items,ValueChanged<T?> changed)=>Container(padding:const EdgeInsets.symmetric(horizontal:10),decoration:BoxDecoration(border:Border.all(color:const Color(0xFFE2B1CE)),borderRadius:BorderRadius.circular(12)),child:DropdownButtonHideUnderline(child:DropdownButton<T>(isExpanded:true,isDense:false,itemHeight:48,value:value,items:items,onChanged:changed,style:const TextStyle(color:_navy,fontSize:12,fontWeight:FontWeight.w600),iconEnabledColor:_pink)));
 bool _historyMatches(dynamic raw){final d=DateTime.tryParse(_date(raw));if(historyFilter=='all')return true;if(d==null)return false;if(historyFilter=='specific')return historyDate!=null&&_date(raw)==_date(historyDate);final now=DateTime.now().toUtc().add(const Duration(hours:8));final today=DateTime(now.year,now.month,now.day);return !d.isBefore(today.subtract(const Duration(days:30)))&&!d.isAfter(today);}
 Future<void> _chooseHistoryDate() async {final now=DateTime.now();final picked=await showDatePicker(context:context,initialDate:historyDate??now,firstDate:DateTime(1900),lastDate:DateTime(2100),builder:(c,child)=>Theme(data:Theme.of(c).copyWith(colorScheme:Theme.of(c).colorScheme.copyWith(primary:_pink)),child:child!));if(picked!=null&&mounted)setState((){historyDate=picked;expandedVisit=null;});}
 Widget _dateBadge(dynamic raw){final d=DateTime.tryParse(_date(raw));return Container(width:66,padding:const EdgeInsets.symmetric(vertical:8,horizontal:3),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(10)),child:Column(children:[Text(d==null?'--':d.day.toString().padLeft(2,'0'),style:const TextStyle(color:_pink,fontSize:24,fontWeight:FontWeight.w800)),Text(d==null?'Unknown':'${const ['JAN','FEB','MAR','APR','MAY','JUN','JUL','AUG','SEP','OCT','NOV','DEC'][d.month-1]} ${d.year}',style:const TextStyle(color:_pink,fontSize:10,fontWeight:FontWeight.w600))]));}
 String _followLabel(dynamic v)=>v=='continued_monitoring'?'Continued monitoring':v=='physical_clinic_visit'?'Physical clinic visit':_txt(v);
 Widget _history(){
 final ordered=visits.toList()..sort((a,b)=>'${a['visit_at']}'.compareTo('${b['visit_at']}'));
 final numbers=<String,int>{for(var i=0;i<ordered.length;i++)ordered[i]['id'].toString():i+1};
 final rows=ordered.where((v)=>_historyMatches(v['visit_at'])).toList();if(historyNewest)rows.sort((a,b)=>'${b['visit_at']}'.compareTo('${a['visit_at']}'));
 final other=appointments.where((a)=>a['status']=='completed'&&_historyMatches(a['visit_at'])&&!visits.any((v)=>v['appointment_id'].toString()==a['appointment_id'].toString())).toList()..sort((a,b)=>historyNewest?'${b['visit_at']}'.compareTo('${a['visit_at']}'):'${a['visit_at']}'.compareTo('${b['visit_at']}'));
 return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[_heading('Antenatal Visit History'),const Text('Find and review previous check-ups',style:TextStyle(fontSize:12,color:Colors.grey)),const SizedBox(height:12),Row(children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Sort by Date',style:TextStyle(fontSize:12,color:_navy)),const SizedBox(height:5),_historySelect<bool>(historyNewest,const [DropdownMenuItem(value:true,child:Text('Latest First')),DropdownMenuItem(value:false,child:Text('Oldest First'))],(v){if(v!=null)setState(()=>historyNewest=v);})])),const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Filter by Date',style:TextStyle(fontSize:12,color:_navy)),const SizedBox(height:5),_historySelect<String>(historyFilter,const [DropdownMenuItem(value:'all',child:Text('All Visits')),DropdownMenuItem(value:'recent',child:Text('Last 30 Days')),DropdownMenuItem(value:'specific',child:Text('Specific Date'))],(v){if(v!=null){setState((){historyFilter=v;expandedVisit=null;});if(v=='specific')_chooseHistoryDate();}})]))]),
 if(historyFilter=='specific')_card([const Text('Select Check-up Date',style:TextStyle(fontSize:12,color:_navy)),OutlinedButton.icon(onPressed:_chooseHistoryDate,icon:const Icon(Icons.calendar_today_outlined,color:_pink,size:16),label:Text(historyDate==null?'Choose date':_displayDate(historyDate),style:const TextStyle(color:_pink)))]),
 Row(children:[Expanded(child:Text('Showing ${rows.length} of ${visits.length} records',style:const TextStyle(fontSize:12,color:Colors.grey))),if(!historyNewest||historyFilter!='all')TextButton(onPressed:(){setState((){historyNewest=true;historyFilter='all';historyDate=null;expandedVisit=null;});},child:const Text('Reset',style:TextStyle(color:_pink)))]),
 if(rows.isEmpty)_card([const Center(child:Icon(Icons.calendar_today_outlined,color:_pink,size:30)),const SizedBox(height:8),const Center(child:Text('No records found')),TextButton(onPressed:()=>setState((){historyFilter='all';historyDate=null;}),child:const Text('View All Visits'))]),
 for(final v in rows)_historyVisit(v,numbers[v['id'].toString()]!),
 if(other.isNotEmpty)...[_heading('Other Consultation Records'),for(final a in other)_card([Row(children:[_dateBadge(a['visit_at']),const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(_txt(a['doctor_name']),style:const TextStyle(color:_navy,fontWeight:FontWeight.w700)),Text(_txt(a['status']))]))]),if(a['status']=='completed')...[_notePoints('Consultation Notes',a['consultation_notes']),_notePoints('Medical Advice',a['medical_advice'],highlighted:true),_paragraph('Follow-up',_followLabel(a['follow_up_type'])),if(a['follow_up_details']!=null)_paragraph('Follow-up Details',a['follow_up_details'])],if(widget.doctor&&['confirmed','completed'].contains(a['status'])&&(DateTime.tryParse('${a['visit_at']}')?.isBefore(DateTime.now())??false)&&_visitFor((a['appointment_id'] as num).toInt())==null)AppStyles.primaryActionButton(label:'Add Antenatal Record',onPressed:()=>_editVisit((a['appointment_id'] as num).toInt()))])]]);
 }
 Widget _historyVisit(Map<String,dynamic> v,int number){final id=v['id'].toString(),open=expandedVisit==id;return Container(margin:const EdgeInsets.only(bottom:12),clipBehavior:Clip.antiAlias,decoration:BoxDecoration(color:Colors.white,border:Border.all(color:const Color(0xFFEAD6E2)),borderRadius:BorderRadius.circular(16)),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[InkWell(onTap:()=>setState(()=>expandedVisit=open?null:id),child:Container(color:const Color(0xFFFCEEF6),padding:const EdgeInsets.all(12),child:Row(children:[_dateBadge(v['visit_at']),const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Antenatal Check-up',style:TextStyle(color:_navy,fontWeight:FontWeight.w700,fontSize:14)),const SizedBox(height:4),Text('${_week(v['visit_at'],v['edd_at_visit'])} pregnant',style:const TextStyle(color:_pink,fontSize:12)),Text(_txt(v['doctor_name']),style:const TextStyle(fontSize:12,color:Colors.grey))])),Column(children:[Text('Visit ${number.toString().padLeft(2,'0')}',style:const TextStyle(color:_pink,fontSize:10)),const SizedBox(height:8),Icon(open?Icons.keyboard_arrow_up:Icons.keyboard_arrow_down,color:_pink)])]))),Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Row(children:[Expanded(child:_smallInfo(_uiMetrics[0].label,v['fetal_heart_rate']==null?'Not measured':'${v['fetal_heart_rate']} bpm')),Expanded(child:_smallInfo(widget.doctor?'Est. Fetal Weight':_uiMetrics[1].label,v['fetal_weight_g']==null?'Not measured':'${v['fetal_weight_g']} g'))]),if(open)...[const Divider(),_heading('Clinical Measurements'),_line('Hospital',v['hospital_name']),for(final f in _visitFields)if(v[f.key]!=null)_line(_visitLabel(f),v[f.key]),for(final a in appointments.where((a)=>a['appointment_id']==v['appointment_id']&&a['status']=='completed'))...[const Divider(),_notePoints('Consultation Notes',a['consultation_notes']),_notePoints('Medical Advice',a['medical_advice'],highlighted:true),_paragraph('Follow-up',_followLabel(a['follow_up_type'])),if(a['follow_up_details']!=null&&'${a['follow_up_details']}'.trim().isNotEmpty)_paragraph('${a['follow_up_details']}'.startsWith('Suggested follow-up:')?'Suggested Next Visit':'Follow-up Details',a['follow_up_details'])],if(widget.doctor&&v['doctor_user_id']==api.currentUser)OutlinedButton(onPressed:()=>_editVisit((v['appointment_id'] as num).toInt()),child:const Text('Amend Record / Upload Health Record'))]else TextButton(onPressed:()=>setState(()=>expandedVisit=id),child:const Text('View Full Record',style:TextStyle(color:_pink))) ]))]));}

 Widget _measurementMenu()=>PopupMenuButton<int>(
   tooltip:'Select Measurement',color:Colors.white,elevation:4,
   shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(12)),
   constraints:const BoxConstraints(minWidth:200,maxWidth:310),
   initialValue:selectedMetric,
   onSelected:(v)=>setState(()=>selectedMetric=v),
   itemBuilder:(context)=>[for(var i=0;i<_uiMetrics.length;i++)PopupMenuItem<int>(
     value:i,height:40,padding:const EdgeInsets.symmetric(horizontal:14),
     child:Text(_uiMetrics[i].label,style:TextStyle(fontSize:13,color:i==selectedMetric?_pink:_navy,fontWeight:i==selectedMetric?FontWeight.w700:FontWeight.w400)))],
   child:Container(height:44,padding:const EdgeInsets.symmetric(horizontal:12),
     decoration:BoxDecoration(color:Colors.white,border:Border.all(color:const Color(0xFFE2B1CE)),borderRadius:BorderRadius.circular(12)),
     child:Row(children:[Expanded(child:Text(_uiMetrics[selectedMetric].label,style:const TextStyle(color:_navy,fontSize:13,fontWeight:FontWeight.w600))),const Icon(Icons.keyboard_arrow_down,color:_pink,size:19)])));
 Widget _periodBar()=>Row(children:[for(final r in [false,true])Expanded(child:InkWell(
   borderRadius:BorderRadius.circular(30),onTap:()=>setState(()=>recentOnly=r),
   child:Container(height:38,alignment:Alignment.center,decoration:BoxDecoration(color:recentOnly==r?const Color(0xFFF6D6E9):Colors.transparent,borderRadius:BorderRadius.circular(30)),
   child:Text(r?'Last 30 Days':'All Visits',style:TextStyle(fontSize:12,color:recentOnly==r?_pink:Colors.grey,fontWeight:recentOnly==r?FontWeight.w700:FontWeight.normal)))))]);
 Widget _trends(){final m=_uiMetrics[selectedMetric];final rows=visits.where((v)=>!recentOnly||(DateTime.tryParse('${v['visit_at']}')?.isAfter(DateTime.now().subtract(const Duration(days:30)))??false)).toList();final pts=_points(rows,m);final bp=selectedMetric==2;final second=bp?_points(rows,_Metric('diastolic_bp','Diastolic','mmHg')):<_Point>[];final all=_points(visits,m);final last=all.isEmpty?null:visits[all.last.index];final prev=all.length<2?null:visits[all[all.length-2].index];return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[_heading('Pregnancy Health Trends'),const Text('Doctor-recorded clinical measurements',style:TextStyle(fontSize:12,color:Colors.grey)),const SizedBox(height:12),const Text('Select Measurement',style:TextStyle(fontSize:12,color:_navy)),const SizedBox(height:5),_measurementMenu(),const SizedBox(height:10),_periodBar(),const SizedBox(height:8),Container(padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:Colors.white,border:Border.all(color:const Color(0xFFF0DCE8)),borderRadius:BorderRadius.circular(16)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(children:[CircleAvatar(backgroundColor:const Color(0xFFFCE4F1),child:Icon(_icons[selectedMetric],color:_pink)),const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Latest recorded value',style:TextStyle(fontSize:12,color:Colors.grey)),Text(last==null?'Not measured':'${_value(last,selectedMetric)} ${m.unit}',style:const TextStyle(fontSize:23,color:_navy,fontWeight:FontWeight.w800)),if(last!=null)Text(_displayDate(last['visit_at']),style:const TextStyle(fontSize:12,color:Colors.grey))]))]),const Divider(),Text('${m.label} Trend',style:const TextStyle(color:_navy,fontWeight:FontWeight.w700)),const SizedBox(height:12),if(pts.isEmpty)const Padding(padding:EdgeInsets.symmetric(vertical:30),child:Center(child:Text('No measurements available.')))else _InteractiveTrend(key:ValueKey('$selectedMetric-$recentOnly-${pts.map((p)=>p.date.toIso8601String()).join(",")}'),points:pts,second:second,unit:m.unit),if(bp)const Row(mainAxisAlignment:MainAxisAlignment.center,children:[Icon(Icons.circle,color:_pink,size:10),SizedBox(width:4),Text('Systolic'),SizedBox(width:16),Icon(Icons.circle,color:Color(0xFF8E70C5),size:10),SizedBox(width:4),Text('Diastolic')])])),const SizedBox(height:8),IntrinsicHeight(child:Row(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Expanded(child:_card([_smallInfo('Recorded Measurements','${pts.length}'),const Text('Selected period',style:TextStyle(fontSize:11,color:Colors.grey))])),const SizedBox(width:4),Expanded(child:_card([_smallInfo('Previous Reading',prev==null?'Not measured':_value(prev,selectedMetric)),Text(m.unit,style:const TextStyle(fontSize:11,color:Colors.grey))]))])),_card([_heading('Measurement History'),if(rows.isEmpty)const Text('No visits in selected period.'),for(final v in rows.reversed)...[Row(children:[Expanded(child:_smallInfo(_displayDate(v['visit_at']),_week(v['visit_at'],v['edd_at_visit']))),Flexible(child:Text(_value(v,selectedMetric)=='Not measured'?'Not measured':'${_value(v,selectedMetric)} ${m.unit}',textAlign:TextAlign.end,style:const TextStyle(color:_pink,fontWeight:FontWeight.w600)))]),const Divider()]])]);}
 Widget _recordsTab(){
  final eligible=appointments.where((a)=>['confirmed','completed'].contains(a['status'])&&(DateTime.tryParse('${a['visit_at']}')?.isBefore(DateTime.now())??false)).toList();
  final selected=eligible.any((a)=>a['appointment_id']==recordAppointment)?recordAppointment:null;
  return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[_heading('Health Records'),const Text('Medical images, test results and reports',style:TextStyle(fontSize:12,color:Colors.grey)),if(widget.doctor)...[const SizedBox(height:10),const Text('Select appointment for upload',style:TextStyle(fontSize:12,color:_navy)),_historySelect<int>(selected??0,[const DropdownMenuItem<int>(value:0,child:Text('Select appointment')),for(final a in eligible)DropdownMenuItem<int>(value:(a['appointment_id'] as num).toInt(),child:Text('${_displayDate(a['visit_at'])} · #${a['appointment_id']}'))],(id)=>setState(()=>recordAppointment=id==0?null:id)),if(eligible.isEmpty)const Text('Uploads are available after an assigned appointment starts.',style:TextStyle(fontSize:12,color:Colors.grey))],HealthRecordsScreen(key:ValueKey('records-$patient-$selected'),patientId:patient,appointmentId:widget.doctor?selected:null,appointmentDate:selected==null?null:_appointmentDate(selected),patientName:_txt(data['patient_name']),embedded:true)]);
 }
 Future<void> _pdf()async{if(busy)return;final ok=await MomEaseConfirmationDialog.show(context,title:'Export Pink Book as PDF?',message:widget.doctor?"Create a PDF of the patient's antenatal records.\n\nPreview the report before downloading.":'Create a PDF of your antenatal records.\n\nPreview your report before downloading.',confirmText:'Export PDF',cancelText:'Cancel');if(!ok||!mounted)return;setState(()=>busy=true);try{List<HealthRecord> records=[];bool recordsFailed=false;try{records=await HealthRecordsService().list(patientId:patient);}catch(_){recordsFailed=true;}final bytes=await _buildPdf(data,records,recordsFailed);if(!mounted)return;
 final stamp=DateTime.now().toUtc().add(const Duration(hours:8)).toIso8601String().replaceAll(RegExp(r'[^0-9]'),'');
 final filename='MomEase_Antenatal_Report_$stamp.pdf';
 await Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>_PinkPdfPreview(bytes:bytes,filename:filename)));}catch(e){if(mounted)await _error(context,'Unable to export report. Please try again.');}finally{if(mounted)setState(()=>busy=false);}}
 @override Widget build(BuildContext context)=>Scaffold(backgroundColor:Colors.white,appBar:_bar(widget.doctor?'Patient Clinical Profile':'My Pink Book',actions:[IconButton(tooltip:'Export Antenatal Report (PDF)',onPressed:loading||failed||busy?null:_pdf,icon:const Icon(Icons.picture_as_pdf_outlined,color:_pink))]),body:SafeArea(child:loading?const Center(child:CircularProgressIndicator(color:_pink)):RefreshIndicator(onRefresh:_load,child:ListView(controller:scroll,padding:const EdgeInsets.all(12),children:[if(failed)_card([const Text('Unable to load Pink Book. Please refresh or contact support.'),TextButton(onPressed:_load,child:const Text('Retry'))])else ...[_profileCard(),const SizedBox(height:8),Row(children:[for(var i=0;i<4;i++)Expanded(child:InkWell(borderRadius:BorderRadius.circular(30),onTap:()=>_switchTab(i),child:Container(padding:const EdgeInsets.symmetric(vertical:10),decoration:BoxDecoration(color:tab==i?const Color(0xFFF6D6E9):Colors.transparent,borderRadius:BorderRadius.circular(30)),alignment:Alignment.center,child:Text(['Overview','History','Trends','Records'][i],style:TextStyle(fontSize:12,color:tab==i?_pink:Colors.grey,fontWeight:tab==i?FontWeight.w700:FontWeight.normal)))))]),const SizedBox(height:10),if(tab==0)_overview(),if(tab==1)_history(),if(tab==2)_trends(),if(tab==3)_recordsTab(),const SizedBox(height:20)]]))));
}

class _PinkEditor extends StatefulWidget{
 const _PinkEditor({required this.profile,required this.initial,required this.save,this.openFiles});final bool profile;final Map<String,dynamic> initial;final Future<String?> Function(Map<String,dynamic>) save;final Future<void> Function()? openFiles;
 @override State<_PinkEditor> createState()=>_EditorState();
}
class _EditorState extends State<_PinkEditor>{
 final form=GlobalKey<FormState>();final controls=<String,TextEditingController>{};final choices=<String,String?>{};bool busy=false,saved=false;String? visitId;
 List<_Field> get fields=>widget.profile?_profileFields:_visitFields;
 @override void initState(){super.initState();visitId=widget.profile?null:widget.initial['id']?.toString();for(final f in fields){final v=widget.initial[f.key];if(f.kind=='choice'){choices[f.key]=f.options.contains(v)?v.toString():null;}else{controls[f.key]=TextEditingController(text:v==null?'':v.toString());}}}
 @override void dispose(){for(final c in controls.values) {
   c.dispose();
 }super.dispose();}
 String? _validate(_Field f,String? input){final v=input?.trim()??'';if(v.isEmpty)return f.required?'Required':null;if(f.kind=='text')return v.length>3000?'Maximum 3000 characters':null;if(f.kind=='date'){final d=DateTime.tryParse(v);return d==null||!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(v)||d.toIso8601String().substring(0,10)!=v?'Use YYYY-MM-DD':null;}final n=double.tryParse(v);if(n==null||!n.isFinite||n<0||(!f.zero&&n==0)||n>f.max||f.kind=='integer'&&n!=n.roundToDouble())return 'Enter a valid ${f.kind=='integer'?'whole number':'number'}';return null;}
 Widget _field(_Field f){final decoration=InputDecoration(labelText:'${f.title}${f.required?' *':''}',helperText:f.required?null:f.kind=='date'?'YYYY-MM-DD':'Leave blank if not recorded',border:OutlineInputBorder(borderRadius:BorderRadius.circular(12)));return Padding(padding:const EdgeInsets.only(bottom:12),child:f.kind=='choice'?DropdownButtonFormField<String>(initialValue:choices[f.key],isExpanded:true,decoration:decoration,items:[const DropdownMenuItem(value:'',child:Text('Not recorded')),for(final v in f.options)DropdownMenuItem(value:v,child:Text(v))],onChanged:busy?null:(v)=>setState(()=>choices[f.key]=v==''?null:v)):TextFormField(controller:controls[f.key],enabled:!busy,decoration:decoration,keyboardType:f.kind=='number'?const TextInputType.numberWithOptions(decimal:true):f.kind=='integer'?TextInputType.number:TextInputType.text,maxLines:f.kind=='text'?3:1,validator:(v)=>_validate(f,v)));}
 Future<void> _save()async{if(busy||!form.currentState!.validate())return;final values=<String,dynamic>{};for(final f in fields){if(f.kind=='choice'){values[f.key]=choices[f.key];continue;}final t=controls[f.key]!.text.trim();values[f.key]=t.isEmpty?null:f.kind=='integer'?int.tryParse(t)??double.parse(t).toInt():f.kind=='number'?double.parse(t):t;}
 if(!widget.profile&&((values['blood_glucose']==null)!=(values['glucose_type']==null))){await _error(context,'Enter both blood glucose and its test type, or leave both blank.');return;}
 final ok=await MomEaseConfirmationDialog.show(context,title:widget.profile?'Save medical profile?':'Save antenatal record?',message:'Please confirm the clinical information is accurate. The patient can view the saved record.',confirmText:'Save');if(!ok||!mounted)return;setState(()=>busy=true);try{final id=await widget.save(values);if(!mounted)return;setState((){saved=true;visitId=id??visitId;});await MomEaseSuccessDialog.show(context,message:widget.profile?'Medical profile saved.':'Antenatal record saved. You can now upload health records.');if(mounted&&widget.profile){setState(()=>busy=false);Navigator.pop(context,true);}}catch(e){debugPrint('[PinkBook] save ${e.runtimeType}');if(mounted)await _error(context,'Unable to save the record. Check the information and your access.');}finally{if(mounted)setState(()=>busy=false);}}
 @override Widget build(BuildContext context)=>PopScope(canPop:!busy,onPopInvokedWithResult:(didPop,result){},child:Scaffold(backgroundColor:Colors.white,appBar:_bar(widget.profile?'Medical Profile':'Antenatal Check-up'),body:SafeArea(child:Form(key:form,child:ListView(padding:const EdgeInsets.all(16),children:[_card([Text(widget.profile?'Confirm once, then edit only when needed.':'Enter actual measurements. Weight and blood pressure are required; leave unmeasured fields blank. Fetal values represent one fetus only; for multiple pregnancies do not enter combined values.',style:const TextStyle(color:_navy))]),const SizedBox(height:12),for(var i=0;i<fields.length;i++)... [if(!widget.profile&&i==0)_heading('Routine Measurements'),if(!widget.profile&&i==6)_heading('Additional Examinations'),_field(fields[i])],AppStyles.primaryActionButton(label:widget.profile?'Save Medical Profile':'Save Antenatal Record',onPressed:busy?null:_save,isLoading:busy),if(!widget.profile)...[const SizedBox(height:14),_heading('Health Records'),const Text('PDF, JPG, PNG · Maximum 10 MB each. Uploaded files also appear in the patient’s profile.'),OutlinedButton.icon(onPressed:busy||visitId==null||widget.openFiles==null?null:()=>widget.openFiles!(),icon:const Icon(Icons.upload_file),label:const Text('Upload Health Record')),TextButton(onPressed:busy?null:()=>Navigator.pop(context,saved),child:const Text('Done'))]])))));
}

class _Metric{const _Metric(this.key,this.label,this.unit,{this.test});final String key,label,unit;final String? test;}
const _metrics=[_Metric('fetal_heart_rate','Fetal Heart Rate','bpm'),_Metric('fetal_weight_g','Estimated Fetal Weight','g'),_Metric('maternal_weight','Maternal Weight','kg'),_Metric('systolic_bp','Systolic Blood Pressure','mmHg'),_Metric('diastolic_bp','Diastolic Blood Pressure','mmHg'),_Metric('fundal_height','Fundal Height','cm'),_Metric('haemoglobin','Haemoglobin','g/dL'),_Metric('afi','Amniotic Fluid Index','cm'),_Metric('blood_glucose','Fasting Blood Glucose','mmol/L',test:'Fasting'),_Metric('blood_glucose','Random Blood Glucose','mmol/L',test:'Random'),_Metric('blood_glucose','OGTT 1h','mmol/L',test:'OGTT 1h'),_Metric('blood_glucose','OGTT 2h','mmol/L',test:'OGTT 2h')];
class _Point{const _Point(this.date,this.value,this.index);final DateTime date;final double value;final int index;}
List<_Point> _points(List<Map<String,dynamic>> rows,_Metric m){final result=<_Point>[];for(var i=0;i<rows.length;i++){final r=rows[i],v=r[m.key];final d=DateTime.tryParse('${r['visit_at']}');if(v is num&&d!=null&&(m.test==null||m.test==r['glucose_type']))result.add(_Point(d,v.toDouble(),i));}return result;}
void _curve(Canvas canvas,Offset a,Offset b,Color color){final mid=(a.dx+b.dx)/2;final path=Path()..moveTo(a.dx,a.dy)..cubicTo(mid,a.dy,mid,b.dy,b.dx,b.dy);canvas.drawPath(path,Paint()..color=color..style=PaintingStyle.stroke..strokeWidth=2.3..strokeCap=StrokeCap.round);}
class _InteractiveTrend extends StatefulWidget{
 const _InteractiveTrend({super.key,required this.points,required this.second,required this.unit});final List<_Point> points,second;final String unit;
 @override State<_InteractiveTrend> createState()=>_InteractiveTrendState();
}
class _InteractiveTrendState extends State<_InteractiveTrend>{
 int selected=-1;
 @override Widget build(BuildContext context){final pts=widget.points;final i=selected.clamp(0,pts.length-1).toInt();final index=selected<0?pts.length-1:i;final p=pts[index];final matching=widget.second.where((q)=>q.date==p.date);final value=p.value.toStringAsFixed(p.value==p.value.roundToDouble()?0:1);final other=matching.isEmpty?'':'/${matching.first.value.toStringAsFixed(0)}';return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Container(padding:const EdgeInsets.all(10),decoration:BoxDecoration(color:_pale,borderRadius:BorderRadius.circular(10)),child:Row(children:[Expanded(child:Text(_date(p.date),style:const TextStyle(color:_navy,fontSize:12))),Text('$value$other ${widget.unit}',style:const TextStyle(color:_pink,fontWeight:FontWeight.w700))])),const SizedBox(height:8),LayoutBuilder(builder:(context,c){void pick(double dx){final width=c.maxWidth-58;if(width<=0)return;final span=math.max(1,pts.last.date.difference(pts.first.date).inSeconds);double x(_Point q)=>pts.length==1?46+width/2:46+width*q.date.difference(pts.first.date).inSeconds/span;var nearest=0;for(var j=1;j<pts.length;j++){if((x(pts[j])-dx).abs()<(x(pts[nearest])-dx).abs())nearest=j;}setState(()=>selected=nearest);}return GestureDetector(behavior:HitTestBehavior.opaque,onTapDown:(d)=>pick(d.localPosition.dx),onLongPressStart:(d)=>pick(d.localPosition.dx),onLongPressMoveUpdate:(d)=>pick(d.localPosition.dx),onHorizontalDragStart:(d)=>pick(d.localPosition.dx),onHorizontalDragUpdate:(d)=>pick(d.localPosition.dx),child:SizedBox(height:200,width:double.infinity,child:CustomPaint(painter:_TrendPainter(pts,second:widget.second,selected:index))));}),const Text('Tap, hold or slide to explore readings',style:TextStyle(fontSize:11,color:Colors.grey))]);}
}
class _TrendPainter extends CustomPainter{
 _TrendPainter(this.points,{this.second=const [],this.selected=-1});final List<_Point> points,second;final int selected;
 @override void paint(Canvas canvas,Size size){if(points.isEmpty)return;final combined=[...points,...second];final lo=combined.map((p)=>p.value).reduce(math.min),hi=combined.map((p)=>p.value).reduce(math.max);final pad=math.max((hi-lo)*.15,math.max(hi.abs()*.03,0.1));final min=math.max(0.0,lo-pad),max=math.max(0.1,hi+pad);final x0=46.0,x1=size.width-12,y0=34.0,y1=size.height-25;final span=math.max(1,points.last.date.difference(points.first.date).inSeconds);double x(_Point p)=>points.length==1?(x0+x1)/2:x0+(x1-x0)*p.date.difference(points.first.date).inSeconds/span;double y(double v)=>y1-(y1-y0)*(v-min)/(max-min);final grid=Paint()..color=const Color(0xFFE4DDE8)..strokeWidth=1;final pen=Paint()..color=_pink..strokeWidth=2.2;for(var i=0;i<=3;i++){final v=min+(max-min)*i/3;canvas.drawLine(Offset(x0,y(v)),Offset(x1,y(v)),grid);final t=TextPainter(text:TextSpan(text:v.toStringAsFixed(1),style:const TextStyle(color:_navy,fontSize:10)),textDirection:TextDirection.ltr)..layout();t.paint(canvas,Offset(0,y(v)-5));}for(var i=0;i<points.length;i++){final p=points[i];if(i>0)_curve(canvas,Offset(x(points[i-1]),y(points[i-1].value)),Offset(x(p),y(p.value)),pen.color);canvas.drawCircle(Offset(x(p),y(p.value)),4,pen);}final purple=Paint()..color=const Color(0xFF8E70C5)..strokeWidth=2.2;for(var i=0;i<second.length;i++){final p=second[i];if(i>0)_curve(canvas,Offset(x(second[i-1]),y(second[i-1].value)),Offset(x(p),y(p.value)),purple.color);canvas.drawCircle(Offset(x(p),y(p.value)),4,purple);}if(selected>=0&&selected<points.length){final p=points[selected];final xx=x(p);canvas.drawLine(Offset(xx,y0),Offset(xx,y1),Paint()..color=const Color(0xFFD7D0DF)..strokeWidth=1);canvas.drawCircle(Offset(xx,y(p.value)),7,Paint()..color=Colors.white);canvas.drawCircle(Offset(xx,y(p.value)),5,pen);for(final q in second.where((q)=>q.date==p.date)){canvas.drawCircle(Offset(xx,y(q.value)),7,Paint()..color=Colors.white);canvas.drawCircle(Offset(xx,y(q.value)),5,purple);}
 final match=second.where((q)=>q.date==p.date);
 final label=match.isEmpty?_number(p.value):'${_number(p.value)}/${_number(match.first.value)}';
 final tp=TextPainter(text:TextSpan(text:label,style:const TextStyle(color:Colors.white,fontSize:11,fontWeight:FontWeight.w700)),textDirection:TextDirection.ltr)..layout();
 final bw=tp.width+16,bh=tp.height+10;
 final bx=(xx-bw/2).clamp(0.0,math.max(0.0,size.width-bw)).toDouble();
 final by=math.max(1.0,y(p.value)-bh-9);
 canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(bx,by,bw,bh),const Radius.circular(7)),Paint()..color=_pink);
 tp.paint(canvas,Offset(bx+8,by+5));
 }final first=TextPainter(text:TextSpan(text:_date(points.first.date),style:const TextStyle(color:_navy,fontSize:10)),textDirection:TextDirection.ltr)..layout();first.paint(canvas,Offset(x0,y1+5));if(points.length>1){final last=TextPainter(text:TextSpan(text:_date(points.last.date),style:const TextStyle(color:_navy,fontSize:10)),textDirection:TextDirection.ltr)..layout();last.paint(canvas,Offset(x1-last.width,y1+5));}}
 @override bool shouldRepaint(covariant _TrendPainter old)=>true;
}
// Preview exactly the same bytes that will be exported. A unique filename
// prevents the external viewer from reopening a previous report by name.
class _PinkPdfPreview extends StatefulWidget {
 const _PinkPdfPreview({required this.bytes,required this.filename});
 final Uint8List bytes;
 final String filename;
 @override State<_PinkPdfPreview> createState()=>_PinkPdfPreviewState();
}
class _PinkPdfPreviewState extends State<_PinkPdfPreview> {
 bool sharing=false;
 Future<void> _share() async {
  if(sharing)return;
  setState(()=>sharing=true);
  try {
   await Printing.sharePdf(bytes:widget.bytes,filename:widget.filename);
  } catch(e) {
   if(mounted)await _error(context,'Unable to export report. Please try again.');
  } finally {
   if(mounted)setState(()=>sharing=false);
  }
 }
 @override Widget build(BuildContext context)=>Scaffold(
  backgroundColor:Colors.white,
  appBar:_bar('Antenatal Report'),
  body:SafeArea(child:Column(children:[
   Expanded(child:PdfPreview(
    build:(_)=>widget.bytes,
    initialPageFormat:PdfPageFormat.a4,
    canChangePageFormat:false,
    canChangeOrientation:false,
    canDebug:false,
    allowPrinting:false,
    allowSharing:false,
   )),
   Padding(padding:const EdgeInsets.fromLTRB(16,12,16,12),child:SizedBox(width:double.infinity,child:AppStyles.primaryActionButton(label:'Download / Share PDF',onPressed:sharing?null:_share,isLoading:sharing))),
  ])),
 );
}

// Both charts connect successive recorded readings with cubic curves.
// Missing values are omitted; no additional measurements are fabricated.
// PDF uses equally spaced visit positions so all dates and values remain legible.
// Each panel has at most six measured visits; missing measurements are not invented.
String _svg(List<_Point> p,{List<_Point> second=const [],required String unit}){
 final all=[...p,...second];
 final low=all.map((e)=>e.value).reduce(math.min),high=all.map((e)=>e.value).reduce(math.max);
 final pad=math.max((high-low)*.18,math.max(high.abs()*.04,.1));
 final lo=math.max(0.0,low-pad),hi=math.max(0.1,high+pad);
 const x0=67.0,x1=453.0,y0=23.0,y1=139.0;
 double x(_Point a)=>p.length==1?(x0+x1)/2:x0+(x1-x0)*p.indexWhere((q)=>q.index==a.index)/(p.length-1);
 double y(double v)=>y1-(y1-y0)*(v-lo)/(hi-lo);
 final s=StringBuffer('<svg xmlns="http://www.w3.org/2000/svg" width="490" height="190" viewBox="0 0 490 190">');
 for(var i=0;i<=3;i++){
  final v=lo+(hi-lo)*i/3;
  s.write('<line x1="48" x2="475" y1="${y(v)}" y2="${y(v)}" stroke="#E4DDE8"/><text x="3" y="${y(v)+4}" font-size="9" fill="#17214A">${v.toStringAsFixed(1)}</text>');
 }
 void series(List<_Point> pts,String color,bool lower){
  for(var i=0;i<pts.length;i++){
   final a=pts[i];
   if(i>0){final b=pts[i-1],mid=(x(a)+x(b))/2;s.write('<path d="M ${x(b)} ${y(b.value)} C $mid ${y(b.value)}, $mid ${y(a.value)}, ${x(a)} ${y(a.value)}" fill="none" stroke="$color" stroke-width="2.5" stroke-linecap="round"/>');}
   s.write('<circle cx="${x(a)}" cy="${y(a.value)}" r="3.5" fill="$color"/>');
  }
  for(final a in pts){
   final label=_number(a.value), yy=y(a.value)+(lower?13:-9);
   final w=label.length*6.0+8;
   s.write('<rect x="${x(a)-w/2}" y="${yy-9}" width="$w" height="12" rx="3" fill="#FFFFFF"/><text x="${x(a)}" y="$yy" text-anchor="middle" font-size="10" font-weight="bold" fill="$color">$label</text>');
  }
 }
 series(p,'#D91C78',false);series(second,'#8E70C5',true);
 for(final a in p){
  final date=_date(a.date);
  s.write('<text x="${x(a)}" y="156" text-anchor="middle" font-size="9" fill="#17214A">${date.substring(5)}</text><text x="${x(a)}" y="168" text-anchor="middle" font-size="8" fill="#786477">${date.substring(0,4)}</text>');
 }
 s.write('<text x="245" y="184" text-anchor="middle" font-size="10" fill="#786477">Check-up sequence ($unit)</text></svg>');
 return s.toString();
}
String _number(double v)=>v.toStringAsFixed(v==v.roundToDouble()?0:1);
Future<Uint8List> _buildPdf(Map<String,dynamic> data,List<HealthRecord> records,bool scanFailed)async{
 final doc=pw.Document();
 final visits=PinkBookService.rows(data['visits'])..sort((a,b)=>'${a['visit_at']}'.compareTo('${b['visit_at']}'));
 final appointments=PinkBookService.rows(data['appointments']);
 final symptoms=PinkBookService.rows(data['symptoms']);
 final profile=Map<String,dynamic>.from(data['profile'] as Map? ?? {});
 final pink=PdfColor.fromHex('#D91C78'),navy=PdfColor.fromHex('#17214A'),pale=PdfColor.fromHex('#FDF0F7'),muted=PdfColor.fromHex('#786477'),border=PdfColor.fromHex('#EAD6E2'),purple=PdfColor.fromHex('#8E70C5');
 pw.TextStyle style({double size=10,bool bold=false,PdfColor? color})=>pw.TextStyle(fontSize:size,color:color??navy,fontWeight:bold?pw.FontWeight.bold:pw.FontWeight.normal);
 pw.Widget title(String t)=>pw.Padding(padding:const pw.EdgeInsets.only(top:14,bottom:7),child:pw.Text(t,style:style(size:16,bold:true)));
 pw.Widget line(String k,dynamic v)=>pw.Container(padding:const pw.EdgeInsets.symmetric(vertical:5),
 decoration:pw.BoxDecoration(border:pw.Border(bottom:pw.BorderSide(color:border,width:.4))),
 child:pw.Row(crossAxisAlignment:pw.CrossAxisAlignment.start,children:[pw.Expanded(flex:4,child:pw.Text(_pdfText(k),style:style(color:muted))),pw.SizedBox(width:12),pw.Expanded(flex:6,child:pw.Text(_pdfText(v),
 textAlign:pw.TextAlign.right,style:style(bold:true)))]));
 pw.Widget paragraph(String k,dynamic v)=>pw.Padding(padding:const pw.EdgeInsets.only(bottom:8),
 child:pw.Column(crossAxisAlignment:pw.CrossAxisAlignment.start,children:[pw.Text(k,style:style(bold:true)),pw.SizedBox(height:4),pw.Text(_pdfText(v),style:style())]));
 pw.Widget card(List<pw.Widget> children,{bool tinted=false})=>pw.Container(margin:const pw.EdgeInsets.only(bottom:10),
 padding:const pw.EdgeInsets.all(12),decoration:pw.BoxDecoration(color:tinted?pale:PdfColors.white,border:pw.Border.all(color:border),
 borderRadius:pw.BorderRadius.circular(10)),child:pw.Column(crossAxisAlignment:pw.CrossAxisAlignment.stretch,children:children));
 final primary=[const _Metric('fetal_heart_rate', "Baby's Heart Rate (Fetal Heart Rate)", 'bpm'),
 const _Metric('fetal_weight_g', 'Est. Baby Weight (Estimated Fetal Weight)', 'g'),const _Metric('systolic_bp','Blood Pressure','mmHg'),_metrics[2],_metrics[5],_metrics[6]];
 final extra=_metrics.skip(7);
 final latest=visits.isEmpty?null:visits.last;
 String reading(Map<String,dynamic> v,_Metric m)=>v[m.key]==null?'Not measured':m.key=='systolic_bp'?'${v[m.key]}/${v['diastolic_bp']??'-'} ${m.unit}':'${v[m.key]} ${m.unit}';
 List<pw.Widget> trendPanels(_Metric m){
  final pts=_points(visits,m),bp=m.key=='systolic_bp';
  final second=bp?_points(visits,const _Metric('diastolic_bp','Diastolic','mmHg')):<_Point>[];
  if(pts.isEmpty)return [card([pw.Text(m.label,style:style(bold:true)),pw.SizedBox(height:5),pw.Text('No measurements available.',style:style(color:muted))])];
  final last=pts.last;
  return [for(var start=0;start<pts.length;start+=6) card([
   pw.Text(m.label,style:style(size:13,bold:true)),pw.SizedBox(height:5),
   pw.Text('Latest recorded value',style:style(color:muted)),
   pw.Text(reading(visits[last.index],m),style:style(size:20,bold:true,color:pink)),
   pw.Text(_date(last.date),style:style(color:muted)),pw.SizedBox(height:8),
   if(pts.length>6)pw.Text('Readings ${start+1}-${math.min(start+6,pts.length)} of ${pts.length}',style:style(color:muted)),
   pw.SvgImage(svg:_svg(pts.sublist(start,math.min(start+6,pts.length)),second:second.where((q)=>pts.sublist(start,math.min(start+6,pts.length)).any((p)=>p.index==q.index)).toList(),unit:m.unit),height:190),
   pw.SizedBox(height:4),
   if(bp)pw.Row(mainAxisAlignment:pw.MainAxisAlignment.center,children:[pw.Text('Systolic',style:style(bold:true,color:pink)),pw.SizedBox(width:20),pw.Text('Diastolic',style:style(bold:true,color:purple))]),
   pw.SizedBox(height:6),pw.Text('${pts.length} recorded measurements | All visits',style:style(color:muted))
  ])];
 }
 // Each panel has bounded height. The horizontal Row is non-spanning,
 // so MultiPage must place the complete chart card together.
 final panels=[for(final m in primary)...trendPanels(m),for(final m in extra)if(_points(visits,m).isNotEmpty)...trendPanels(m)];
 pw.Widget wholePanel(pw.Widget panel)=>pw.Row(children:[pw.Expanded(child:panel)]);
 PdfColor severity(dynamic v){switch('$v'.toLowerCase().trim()){case 'severe':return PdfColor.fromHex('#C62828');case 'moderate':return PdfColor.fromHex('#EF7900');case 'mild':return PdfColor.fromHex('#008F91');default:return muted;}}
 final counts=['mild','moderate','severe'].map((k)=>symptoms.where((s)=>'${s['severity']}'.toLowerCase().trim()==k).length).toList();
 final maxCount=math.max(1,counts.reduce(math.max));
 pw.Widget symptomBars()=>card([pw.Text('Symptoms by severity',style:style(size:13,bold:true)),pw.SizedBox(height:10),for(var i=0;i<3;i++)pw.Padding(padding:const pw.EdgeInsets.only(bottom:8),child:pw.Row(children:[pw.SizedBox(width:65,child:pw.Text(['Mild','Moderate','Severe'][i],style:style())),pw.Container(width:300*counts[i]/maxCount,height:12,decoration:pw.BoxDecoration(color:severity(['mild','moderate','severe'][i]),borderRadius:pw.BorderRadius.circular(3))),pw.SizedBox(width:8),pw.Text('${counts[i]}',style:style(bold:true))]))]);
 final completed=appointments.where((a)=>a['status']=='completed').toList()..sort((a,b)=>'${b['visit_at']}'.compareTo('${a['visit_at']}'));
 String consultationDate(dynamic raw){
  final d=DateTime.tryParse(_date(raw));
  if(d==null)return 'Date not recorded';
  return '${d.day} ${const ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'][d.month-1]} ${d.year}';
 }
 String followUpLabel(dynamic raw){
  switch('$raw'){
   case 'continued_monitoring':return 'Continued monitoring';
   case 'physical_clinic_visit':return 'Physical clinic visit';
   default:return _pdfText(raw);
  }
 }
 bool hasText(dynamic raw)=>raw!=null&&raw.toString().trim().isNotEmpty;
 // Bound each card's text size so a long clinical note is not clipped.
 // Split only at safe character boundaries, retaining every original character.
 List<String> noteParts(String text){
  final parts=<String>[];
  var remaining=text;
  while(remaining.length>600||'\n'.allMatches(remaining).length>10){
   var end=math.min(600,remaining.length);
   var breaks=0;
   for(var i=0;i<end;i++){
    if(remaining[i]=='\n'&&++breaks>10){end=i;break;}
   }
   if(end<remaining.length){
    final space=remaining.lastIndexOf(' ',end-1);
    if(space>end~/2)end=space+1;
   }
   parts.add(remaining.substring(0,end));
   remaining=remaining.substring(end);
  }
  if(remaining.isNotEmpty)parts.add(remaining);
  return parts;
 }
 final completedById={for(final a in completed) a['appointment_id'].toString():a};
 final visitIds=visits.map((v)=>v['appointment_id'].toString()).toSet();
 final otherCompleted=completed.where((a)=>!visitIds.contains(a['appointment_id'].toString())).toList();
 const trendKeys={'maternal_weight','systolic_bp','diastolic_bp','fetal_heart_rate','fundal_height','fetal_weight_g','haemoglobin'};
 List<pw.Widget> consultationCards(Map<String,dynamic> a,int number,{Map<String,dynamic>? visit}){
  final fields=<MapEntry<String,String>>[
   if(visit!=null&&hasText(visit['hospital_name']))MapEntry('Hospital',_pdfText(visit['hospital_name'])),
   if(visit!=null)for(final f in _visitFields)if(!trendKeys.contains(f.key)&&hasText(visit[f.key]))MapEntry(f.title,_pdfText(visit[f.key])),
   if(hasText(a['consultation_notes']))MapEntry('Consultation Notes',_pdfText(a['consultation_notes'])),
   if(hasText(a['medical_advice']))MapEntry('Medical Advice',_pdfText(a['medical_advice'])),
   if(hasText(a['follow_up_type']))MapEntry('Follow-up',followUpLabel(a['follow_up_type'])),
   if(hasText(a['follow_up_details']))MapEntry('Follow-up Details',_pdfText(a['follow_up_details'])),
  ];
  if(fields.isEmpty)fields.add(const MapEntry('Additional clinical details','No additional examination or consultation notes recorded.'));
  final date=visit?['visit_at']??a['visit_at'];
  final doctor=visit?['doctor_name']??a['doctor_name'];
  final groups=<List<MapEntry<String,String>>>[];
  var group=<MapEntry<String,String>>[];
  var chars=0,lines=0;
  for(final f in fields){
   final parts=noteParts(f.value);
   for(var i=0;i<parts.length;i++){
    final text=parts[i],newlines='\n'.allMatches(text).length;
    if(group.isNotEmpty&&(chars+text.length>750||lines+newlines>12||i>0)){
     groups.add(group);group=<MapEntry<String,String>>[];chars=0;lines=0;
    }
    group.add(MapEntry(i==0?f.key:'${f.key} (continued)',text));
    chars+=text.length;lines+=newlines;
   }
  }
  if(group.isNotEmpty)groups.add(group);
  return [for(var part=0;part<groups.length;part++)wholePanel(card([
   pw.Container(padding:const pw.EdgeInsets.all(10),decoration:pw.BoxDecoration(color:pale,borderRadius:pw.BorderRadius.circular(7)),child:pw.Column(crossAxisAlignment:pw.CrossAxisAlignment.start,children:[
    pw.Row(crossAxisAlignment:pw.CrossAxisAlignment.center,children:[
     pw.Container(width:68,padding:const pw.EdgeInsets.all(7),decoration:pw.BoxDecoration(color:PdfColors.white,borderRadius:pw.BorderRadius.circular(6)),child:pw.Column(children:[pw.Text(consultationDate(date).split(' ').first,style:style(size:23,bold:true,color:pink)),pw.Text(consultationDate(date).split(' ').skip(1).join(' ').toUpperCase(),style:style(size:9,bold:true,color:pink))])),
     pw.SizedBox(width:12),pw.Expanded(child:pw.Column(crossAxisAlignment:pw.CrossAxisAlignment.start,children:[pw.Text(visit==null?'Physical Consultation':'Antenatal Check-up',style:style(size:13,bold:true)),pw.SizedBox(height:4),pw.Text(_pdfText(doctor),style:style(size:10,bold:true)),if(visit!=null)pw.Text('${_week(visit['visit_at'],visit['edd_at_visit'])} pregnant',style:style(size:9,color:pink)),if(a['status']=='completed')pw.Text('Completed',style:style(size:9,color:muted))])),
     pw.Text('Visit ${number.toString().padLeft(2,'0')}${groups.length>1?' | ${part+1}/${groups.length}':''}',style:style(size:9,bold:true,color:pink)),
    ]),
   ])),
   pw.SizedBox(height:12),
   for(var j=0;j<groups[part].length;j++)...[
    if(j>0)pw.Container(margin:const pw.EdgeInsets.only(bottom:8),height:.5,color:border),
    if(groups[part][j].key.startsWith('Consultation Notes')||groups[part][j].key.startsWith('Medical Advice')) pw.Column(crossAxisAlignment:pw.CrossAxisAlignment.start,children:[pw.Text(groups[part][j].key,style:style(bold:true)),pw.SizedBox(height:5),for(final point in _noteItems(groups[part][j].value))pw.Padding(padding:const pw.EdgeInsets.only(bottom:4),child:pw.Row(crossAxisAlignment:pw.CrossAxisAlignment.start,children:[pw.Text('-',style:style(color:pink,bold:true)),pw.SizedBox(width:7),pw.Expanded(child:pw.Text(_pdfText(point),style:style()))]))]) else paragraph(groups[part][j].key,groups[part][j].value),
   ],
  ]))];
 }
 doc.addPage(pw.MultiPage(pageFormat:PdfPageFormat.a4,maxPages:500,margin:const pw.EdgeInsets.all(32),
 header:(c)=>pw.Container(padding:const pw.EdgeInsets.only(bottom:8),decoration:pw.BoxDecoration(border:pw.Border(bottom:pw.BorderSide(color:border))),child:pw.Row(mainAxisAlignment:pw.MainAxisAlignment.spaceBetween,children:[pw.Text('MomEase',style:style(size:15,bold:true,color:pink)),pw.Text('Private medical information',style:style(size:9,color:muted))])),
 footer:(c)=>pw.Text('Page ${c.pageNumber} of ${c.pagesCount}',style:style(size:9,color:muted)),
 build:(c)=>[
 title('Digital Antenatal Report'),
 pw.Text('Pregnancy health overview and clinical history',style:style(color:muted)),pw.SizedBox(height:10),
 card([pw.Text(_pdfText(data['patient_name']),style:style(size:21,bold:true)),pw.SizedBox(height:5),pw.Text('EDD: ${_pdfText(profile['confirmed_edd']??data['existing_edd'])}',style:style(size:12,color:pink)),pw.Text(profile['confirmed_edd']==null?'EDD not yet confirmed by doctor':'Doctor-confirmed EDD',style:style(color:muted)),pw.SizedBox(height:7),pw.Text('Generated (MYT): ${DateTime.now().toUtc().add(const Duration(hours:8)).toIso8601String().substring(0,16)}',style:style(size:9,color:muted))],tinted:true),
 title('Medical Profile'),for(final f in _profileFields)line(f.title,profile[f.key]),
 title('Latest Check-up'),if(latest==null)pw.Text('No antenatal records yet.',style:style(color:muted))else ...[pw.Text(_date(latest['visit_at']),style:style(color:muted)),pw.SizedBox(height:6),for(var i=0;i<primary.length;i+=2)pw.Row(crossAxisAlignment:pw.CrossAxisAlignment.start,children:[for(var j=i;j<i+2;j++)... [if(j>i)pw.SizedBox(width:8),pw.Expanded(child:card([pw.Text(primary[j].label,style:style(color:muted)),pw.SizedBox(height:5),pw.Text(reading(latest,primary[j]),style:style(size:15,bold:true))],tinted:true))]])],
 for(var i=0;i<panels.length;i++)...[
  if(i%2==0)...[pw.NewPage(),title('Clinical Trends'),pw.Text('All visits. Lines connect recorded readings only.',style:style(color:muted)),pw.SizedBox(height:8)],
  wholePanel(panels[i]),
 ],
 pw.NewPage(),
 title('Clinical Visit History'),pw.Text('${visits.length} antenatal visits | Latest first',style:style(color:muted)),pw.SizedBox(height:10),
 if(visits.isEmpty)pw.Text('No antenatal records yet.',style:style(color:muted)),
 for(var i=visits.length-1;i>=0;i--)...consultationCards(completedById[visits[i]['appointment_id'].toString()]??<String,dynamic>{},i+1,visit:visits[i]),
 if(otherCompleted.isNotEmpty)...[pw.NewPage(),title('Other Consultations'),pw.Text('${otherCompleted.length} completed consultations without an antenatal record | Latest first',style:style(color:muted)),pw.SizedBox(height:10),for(var i=0;i<otherCompleted.length;i++)...consultationCards(otherCompleted[i],otherCompleted.length-i)],
 pw.NewPage(),
 title('Recently Reported Symptoms'),pw.Text('Patient-reported | Last 30 days (up to 200)',style:style(color:muted)),pw.SizedBox(height:6),if(symptoms.isEmpty)pw.Text('No recent symptoms recorded.',style:style(color:muted))else ...[symptomBars(),for(final s in symptoms)pw.Padding(padding:const pw.EdgeInsets.symmetric(vertical:4),child:pw.Row(children:[pw.Expanded(child:pw.Text('${_pdfText(s['name'])} | ${_date(s['start_at'])}',style:style())),pw.Text(_pdfText(s['severity']),style:style(bold:true,color:severity(s['severity'])))]))],
 title('Health Records'),if(!scanFailed&&records.isEmpty)pw.Text('No health records available.',style:style(color:muted)),if(scanFailed)pw.Text('Some files could not be loaded.',style:style(color:muted)),for(final r in records)wholePanel(card([pw.Text(_pdfText(r.title),style:style(bold:true)),line('Record type',r.recordType),line('Check-up date',_date(r.checkupDate)),line('Uploaded by',r.doctorUploaded?(r.uploaderName??'Doctor'):'Self-uploaded'),line('File',r.fileName),if(r.notes!=null&&r.notes!.trim().isNotEmpty)paragraph('Notes',r.notes)])),pw.Text('Original files are available separately in the app; not embedded in this report.',style:style(color:muted)),
 pw.SizedBox(height:10),pw.Text('Supplementary record only; not a substitute for official Buku Pink or clinical assessment.',style:style(color:muted))]));
 return doc.save();
}
