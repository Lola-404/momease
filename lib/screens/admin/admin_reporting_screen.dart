import 'dart:math' as math;
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
// Native Material is required by the third-party PdfPreview widget.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as native show DefaultMaterialLocalizations, Material;
import 'package:file_picker/file_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../controllers/admin_reporting_controller.dart';
import '../../utils/app_styles.dart';
import '../../widgets/confirmation_dialog.dart';
import '../../widgets/error_dialog.dart';
import '../../widgets/success_dialog.dart';

const _navy=Color(0xFF17214A), _pink=Color(0xFFD91C78), _purple=Color(0xFF7542B9), _muted=Color(0xFF626879);
const _months=['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
const _services=['physical','tele','confinement'];
const _names=['Physical Consultation','Online Consultation','All Confinement Centres'];
const _pastelPink=Color(0xFFFFD4E5), _mint=Color(0xFFD4FFEA), _lilac=Color(0xFFEECBFF), _yellow=Color(0xFFFEFFA3), _lavender=Color(0xFFDBDCFF);
const _palette=[_pastelPink,_mint,_lilac,_yellow,_lavender];
const _colors=[_pastelPink,_lilac,_lavender];
Color _chartInk(Color c)=>Color.lerp(c,_navy,0.65)!;
Widget _percentLabel(String value,Color background,Color ink)=>Container(
 padding:const EdgeInsets.symmetric(horizontal:9,vertical:4),
 decoration:BoxDecoration(color:background,borderRadius:BorderRadius.circular(20)),
 child:Text(value,textAlign:TextAlign.center,style:TextStyle(color:ink,fontSize:12,fontWeight:FontWeight.w700)),
);
const _periods={1:'This month',3:'Last 3 months',6:'Last 6 months',12:'Last 12 months'};
String _date(DateTime d)=>'${d.day} ${_months[d.month-1]} ${d.year}';
String _month(DateTime d)=>'${_months[d.month-1]} ${d.year}';
String _number(int n)=>n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'),(_)=>',');
String _pct(int n,int d)=>d==0?'N/A':'${(100*n/d).toStringAsFixed(1)}%';
String _label(Object? value)=>(value?.toString()??'unknown').split('_').map((s)=>s.isEmpty?s:'${s[0].toUpperCase()}${s.substring(1)}').join(' ');
String _stamp(AdminReport r){
 final d=r.generated.toUtc().add(const Duration(hours:8));
 final hh=d.hour.toString().padLeft(2,'0');
 final mm=d.minute.toString().padLeft(2,'0');
 return '${d.day} ${_months[d.month-1]} ${d.year}, $hh:$mm';
}
const _teal=Color(0xFF168575);
const _insightPink=Color(0xFFC22980), _insightGreen=Color(0xFF168575), _insightPurple=Color(0xFF6854B5);
const _fullMonths=['January','February','March','April','May','June','July','August','September','October','November','December'];
class _Datum {
 final String label; final int count; final Color color;
 const _Datum(this.label,this.count,this.color);
}
List<_Datum> _bookingData(AdminReport r,{String? service})=>[
 _Datum('Confirmed',r.statusCount(service:service,status:'confirmed'),_pastelPink),
 _Datum('Completed',r.statusCount(service:service,status:'completed'),_mint),
 _Datum('Cancelled',r.statusCount(service:service,status:'cancelled'),_lilac),
];
List<_Datum> _roleData(AdminReport r)=>[for(final e in r.roles.entries)_Datum(e.key=='confinement_provider'?'Centre provider':_label(e.key),e.value,_palette[r.roles.keys.toList().indexOf(e.key)%_palette.length])];
class _Insight {
 final String title,detail; final IconData icon; final Color color;
 const _Insight(this.title,this.detail,this.icon,this.color);
 Color get accent => color==_pastelPink ? _insightPink : color==_mint ? _insightGreen : _insightPurple;
 String get result => detail.split('\n').first;
 String get metric => detail.contains('\n') ? detail.split('\n').last.split(' · ').first : '';
 String get percentage => detail.contains(' · ') ? detail.split(' · ').last : '';
}
List<_Insight> _insights(AdminReport r){
 final counts=[for(int i=1;i<=3;i++)r.total(i)];
 final highest=counts.reduce(math.max);
 final leaders=[for(int i=0;i<3;i++)if(counts[i]==highest)_names[i]];
 final months=_monthly(r,-1,_pastelPink);
 final peak=months.map((m)=>m.count).reduce(math.max);
 final peakNames=[for(int i=0;i<months.length;i++)if(months[i].count==peak)'${_fullMonths[r.months[i].month.month-1]} ${r.months[i].month.year}'].join(' / ');
 final top=r.partners.isEmpty?0:r.partners.first.count;
 final partners=r.partners.where((p)=>p.count==top).map((p)=>p.name).join(' / ');
 return [
  _Insight('Most popular service',r.bookings==0?'No bookings yet.':'${leaders.join(' / ')}\n$highest bookings · ${_pct(highest,r.bookings)}${leaders.length>1?' each':''}',Icons.trending_up_rounded,_pastelPink),
  _Insight('Busiest month',peak==0?'No booking activity yet.':'$peakNames\n$peak valid bookings${months.where((m)=>m.count==peak).length>1?' each':''}',Icons.calendar_today_outlined,_mint),
  _Insight('Top partner by bookings',top==0?'No valid partner bookings yet.':'$partners\n$top bookings · ${_pct(top,r.eligiblePartners)}${r.partners.where((p)=>p.count==top).length>1?' each':''}',Icons.home_work_outlined,_lavender),
 ];
}
List<_Datum> _monthly(AdminReport r,int index,Color color)=>[for(final m in r.months)_Datum(_month(m.month),index<0?m.counts[1]+m.counts[2]+m.counts[3]:m.counts[index],color)];

class AdminReportingScreen extends StatefulWidget {
 const AdminReportingScreen({super.key});
 @override State<AdminReportingScreen> createState()=>_AdminReportingScreenState();
}
class _AdminReportingScreenState extends State<AdminReportingScreen>{
 final _controller=AdminReportingController();
 late Future<AdminReport> _future;
 int _period=3, _tab=0, _partner=-1;
 bool _exporting=false;
 @override void initState(){super.initState();_future=_controller.load(months:_period);}
 Future<void> _reload() async {if(!mounted)return; final f=_controller.load(months:_period);setState((){_future=f;_partner=-1;});try{await f;}catch(_){} }
 void _choose(int value){if(_exporting||value==_period)return;setState((){_period=value;_partner=-1;_future=_controller.load(months:value);});}
 Future<void> _export(AdminReport r) async {
   if(_exporting)return;setState(()=>_exporting=true);
   try{
    final ok=await MomEaseConfirmationDialog.show(context,title:'Export PDF?',message:'Create a printable management report?',confirmText:'Export');
    if(!ok||!mounted)return;
    final bytes=await _buildAdminPdf(r);
    if(!mounted)return;
    final filename='MomEase_Management_Report_${DateTime.now().toUtc().millisecondsSinceEpoch}.pdf';
    await Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>_AdminReportPreview(bytes:bytes,filename:filename)));
   }catch(e){debugPrint('[AdminReporting] export_failed ${e.runtimeType}');if(mounted)await MomEaseErrorDialog.show(context,message:'Unable to export the report. Please try again.');}
   finally{if(mounted)setState(()=>_exporting=false);}
 }
 Widget _text(String s,{double size=13,Color color=_navy,bool bold=false})=>Text(s,style:TextStyle(fontSize:size,color:color,fontWeight:bold?FontWeight.w700:FontWeight.w400));
 Widget _panel(Widget child,{Color color=Colors.white})=>Container(width:double.infinity,padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:color,borderRadius:BorderRadius.circular(16),border:Border.all(color:const Color(0xFFEAE5EB))),child:child);
 Widget _heading(String s)=>Padding(padding:const EdgeInsets.only(top:18,bottom:9),child:_text(s,size:17,bold:true));
 Widget _kpi(String label,String value,Color color)=>_panel(ConstrainedBox(constraints:BoxConstraints(minHeight:MediaQuery.textScalerOf(context).scale(65)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[ConstrainedBox(constraints:BoxConstraints(minHeight:MediaQuery.textScalerOf(context).scale(30)),child:_text(label,color:_muted,size:12)),const SizedBox(height:7),_text(value,size:24,bold:true,color:color)])),color:color.withValues(alpha:.07));
 Widget _pair(Widget a,Widget b)=>LayoutBuilder(builder:(context,c)=>c.maxWidth<270?Column(children:[a,const SizedBox(height:8),b]):IntrinsicHeight(child:Row(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Expanded(child:a),const SizedBox(width:8),Expanded(child:b)])));
 Widget _chart(String title,List<_Datum> data,{bool donut=false,bool line=false,String unit='records',String? note,String? scope,AdminReport? registrationReport})=>_panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(crossAxisAlignment:CrossAxisAlignment.center,children:[Expanded(child:_text(title,size:15,bold:true)),if(scope!=null)const SizedBox(width:6),if(scope!=null)Flexible(child:Container(padding:const EdgeInsets.symmetric(horizontal:8,vertical:4),decoration:BoxDecoration(color:const Color(0xFFFCEAF3),borderRadius:BorderRadius.circular(20)),child:_text(scope,size:10,color:_pink,bold:true)))]),const SizedBox(height:10),_InteractiveReportChart(data:data,donut:donut,line:line,unit:unit,registrationReport:registrationReport),if(note!=null)...[const SizedBox(height:8),_text(note,size:11,color:_muted)]]));
 Widget _trend(AdminReport r,int index,String label,Color color)=>_chart(label,_monthly(r,index,color),line:true,unit:index==0?'registrations':'bookings',registrationReport:index==0?r:null);
 Widget _insightCard(_Insight item)=>_panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
  Row(crossAxisAlignment:CrossAxisAlignment.center,children:[
   Container(width:40,height:40,decoration:BoxDecoration(color:item.color,borderRadius:BorderRadius.circular(12)),child:Icon(item.icon,color:item.accent,size:22)),
   const SizedBox(width:12),
   Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    _text(item.title,size:12,color:_muted),const SizedBox(height:5),
    _text(item.result,size:17,bold:true,color:item.accent),
   ])),
  ]),
  if(item.metric.isNotEmpty)...[
   const SizedBox(height:10),const Divider(height:1,color:Color(0xFFF0EDF4)),const SizedBox(height:10),
   Row(crossAxisAlignment:CrossAxisAlignment.center,children:[
    Expanded(child:_metricText(item.metric)),
    if(item.percentage.isNotEmpty)...[const SizedBox(width:8),Flexible(child:Align(alignment:Alignment.centerRight,child:_percentLabel(item.percentage,item.color,item.accent)))],
   ]),
  ],
 ]));
 Widget _metricText(String metric){
  final split=metric.indexOf(' ');
  final number=split<0?metric:metric.substring(0,split);
  final label=split<0?'':metric.substring(split+1);
  return Wrap(crossAxisAlignment:WrapCrossAlignment.center,spacing:6,runSpacing:2,children:[
   _text(number,size:26,bold:true,color:_navy),
   if(label.isNotEmpty)_text(label,size:13,bold:true,color:_navy),
  ]);
 }
 Widget _overviewKpis(AdminReport r)=>LayoutBuilder(builder:(context,c){
  final scale=MediaQuery.textScalerOf(context);
  final columns=c.maxWidth<270||scale.scale(12)>22?1:2;
  final width=(c.maxWidth-(columns-1)*8)/columns;
  final height=40+scale.scale(12)*3+scale.scale(24)*1.5;
  Widget card(String label,int value,Color color)=>_panel(Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[_text(label,color:_muted,size:12),FittedBox(fit:BoxFit.scaleDown,alignment:Alignment.centerLeft,child:_text(_number(value),size:24,bold:true,color:color))]),color:color.withValues(alpha:.07));
  final cards=[card('Total Accounts',r.totalUsers,_pink),card('New Users',r.total(0),_purple)];
  return Wrap(spacing:8,runSpacing:8,children:[for(final card in cards)SizedBox(width:width,height:height,child:card)]);
 });
 Widget _overview(AdminReport r)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
  _heading('Overview'),_overviewKpis(r),const SizedBox(height:14),
  _chart('Consultation Status',_bookingData(r),donut:true,scope:'Physical + Online'),const SizedBox(height:10),
  _panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[_text('Monthly Service Bookings',size:15,bold:true),const SizedBox(height:10),_GroupedMonthlyChart(report:r)])),
  _heading('Quick Insights'),for(final item in _insights(r))...[_insightCard(item),const SizedBox(height:8)],
 ]);
 Widget _users(AdminReport r)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[_heading('User Growth'),_pair(_kpi('Total Accounts',_number(r.totalUsers),_pink),_kpi('New Users',_number(r.total(0)),_purple)),const SizedBox(height:10),_trend(r,0,'Monthly Registrations',_lilac),const SizedBox(height:10),_chart('Current User Distribution',_roleData(r),donut:true)]);
 Widget _bookings(AdminReport r)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[_heading('Consultation Performance'),for(int i=0;i<2;i++)...[
  _kpi('${_names[i]} appointments',_number(r.statusCount(service:_services[i])),i==0?_pink:_purple),const SizedBox(height:8),
  _chart('${_names[i]} Status',_bookingData(r,service:_services[i]),donut:true,note:'Confirmed = booked. Completed = finished.'),const SizedBox(height:8),
  _trend(r,i+1,'Monthly ${_names[i]} Bookings',_colors[i]),const SizedBox(height:10),
 ]]);
 Widget _partners(AdminReport r)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
  _heading('Partner Performance'),_pair(_kpi('Active partners',_number(r.partners.where((p)=>p.status=='active').length),_purple),_kpi('Valid bookings',_number(r.eligiblePartners),_teal)),
  _heading('Top Confinement Centres'),_text('Ranked by valid bookings across all centres.',size:11,color:_muted),
  if(r.simulatedPartners>0)_text('${r.simulatedPartners} simulated bookings included.',size:11,color:_muted),
  if(r.partners.isEmpty)_panel(_text('No listed centres.')),
  for(int i=0;i<r.partners.length;i++)...[
   const SizedBox(height:8),InkWell(onTap:()=>setState(()=>_partner=_partner==i?-1:i),child:_panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Row(children:[Expanded(child:_text('${1+r.partners.where((p)=>p.count>r.partners[i].count).length}. ${r.partners[i].name}',bold:true)),_text(_number(r.partners[i].count),bold:true),const SizedBox(width:5),Icon(_partner==i?Icons.keyboard_arrow_up:Icons.keyboard_arrow_down,color:_pink)]),
    const SizedBox(height:7),LinearProgressIndicator(value:r.eligiblePartners==0?0:r.partners[i].count/r.eligiblePartners,backgroundColor:const Color(0xFFF0EDF4),color:_palette[i%_palette.length]),
    const SizedBox(height:5),Row(children:[Expanded(child:_text('Share of valid bookings',size:11,color:_muted)),const SizedBox(width:6),Flexible(child:Align(alignment:Alignment.centerRight,child:_percentLabel(_pct(r.partners[i].count,r.eligiblePartners),_palette[i%_palette.length],_chartInk(_palette[i%_palette.length]))))]),
   ]),color:_partner==i?const Color(0xFFFFF0F6):Colors.white)),
   if(_partner==i)...[const SizedBox(height:8),_PartnerDetails(key:ValueKey('${r.partners[i].name}-${r.generated.toIso8601String()}'),partner:r.partners[i],report:r)],
  ],
  _heading('Partner Insight'),_partnerInsight(r),
 ]);
 Widget _partnerInsight(AdminReport r) {
  final top=r.partners.isEmpty?0:r.partners.first.count;
  if(top==0)return _panel(_text('No valid partner bookings yet.'));
  final leaders=r.partners.where((p)=>p.count==top).toList();
  return _panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   Row(children:[Container(width:40,height:40,decoration:BoxDecoration(color:_lavender,borderRadius:BorderRadius.circular(12)),child:const Icon(Icons.emoji_events_outlined,color:_insightPurple,size:22)),const SizedBox(width:10),Expanded(child:_text(leaders.length>1?'Joint most booked centres':'Most Booked Centre',color:_muted,size:12))]),
   const SizedBox(height:10),
   for(final p in leaders)...[
    _text(p.name,size:20,bold:true,color:_insightPurple),const SizedBox(height:10),
    const Divider(height:1,color:Color(0xFFF0EDF4)),const SizedBox(height:10),Row(crossAxisAlignment:CrossAxisAlignment.center,children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[_text(_number(p.count),size:28,bold:true,color:_navy),_text('Valid bookings',size:13,bold:true,color:_navy)])),const SizedBox(width:8),Flexible(child:Column(crossAxisAlignment:CrossAxisAlignment.end,children:[_percentLabel(_pct(p.count,r.eligiblePartners),_lavender,_insightPurple),const SizedBox(height:4),_text('Booking share',size:11,color:_muted)]))]),const SizedBox(height:8),
   ],
  ]));
 }
 Widget _periodSelector() {
  return Padding(
   padding: const EdgeInsets.fromLTRB(16,8,16,5),
   child: Center(child: ConstrainedBox(
    constraints: const BoxConstraints(maxWidth:640),
    child: _panel(Row(children:[
     const Icon(Icons.calendar_today_outlined,color:_pink),
     const SizedBox(width:10),
     Expanded(child: Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      _text('Reporting period',bold:true),
      DropdownButtonHideUnderline(child: DropdownButton<int>(
       isExpanded:true,value:_period,menuMaxHeight:280,
       borderRadius:BorderRadius.circular(12),dropdownColor:Colors.white,
       onChanged:_exporting?null:(v){if(v!=null)_choose(v);},
       items:_periods.entries.map((e)=>DropdownMenuItem<int>(value:e.key,child:Text(e.value,style:TextStyle(color:e.key==_period?_pink:_navy,fontSize:14)))).toList(),
      )),
     ])),
    ])),
   )),
  );
 }
 Widget _tabs() => Row(children:[
  for(int i=0;i<4;i++) Expanded(child:Padding(
   padding:const EdgeInsets.symmetric(horizontal:2),
   child:InkWell(borderRadius:BorderRadius.circular(30),onTap:()=>setState(()=>_tab=i),
    child:Container(
     padding:const EdgeInsets.symmetric(vertical:12,horizontal:3),
     decoration:BoxDecoration(color:_tab==i?const Color(0xFFF5D5E8):const Color(0xFFF5F3F6),borderRadius:BorderRadius.circular(30)),
     child:Text(['Overview','Users','Consultations','Partners'][i],textAlign:TextAlign.center,style:TextStyle(color:_tab==i?_pink:_muted,fontWeight:FontWeight.w700,fontSize:10)),
    ),
   ),
  )),
 ]);
 Widget _reportBody(AdminReport r) => RefreshIndicator(
  onRefresh:_reload,color:_pink,
  child:ListView(physics:const AlwaysScrollableScrollPhysics(),padding:const EdgeInsets.fromLTRB(16,6,16,24),children:[
   Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:640),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    _text('${_date(r.start)} - ${_date(r.end)}',bold:true),
    _text('System-wide | Bookings by creation date | Through ${_date(r.end)}',color:_muted,size:11),
    const SizedBox(height:10),
    AppStyles.primaryActionButton(label:'Export PDF Report',onPressed:_exporting?null:()=>_export(r),isLoading:_exporting),
    const SizedBox(height:12),_tabs(),
    if(_tab==0)_overview(r) else if(_tab==1)_users(r) else if(_tab==2)_bookings(r) else _partners(r),
    const SizedBox(height:14),_text('Updated ${_stamp(r)} MYT',size:11,color:_muted),
   ]))),
  ]),
 );
 @override Widget build(BuildContext context) => Scaffold(
  backgroundColor:Colors.white,
  appBar:AppBar(backgroundColor:Colors.white,surfaceTintColor:Colors.transparent,centerTitle:true,
   leading:IconButton(tooltip:'Back',onPressed:()=>Navigator.maybePop(context),icon:const Icon(Icons.arrow_back_ios_new_rounded,color:_navy,size:22)),
   title:const Text('System Report',style:TextStyle(color:_navy,fontSize:19,fontWeight:FontWeight.w800)),
  ),
  body:SafeArea(child:Column(children:[
   _periodSelector(),
   Expanded(child:FutureBuilder<AdminReport>(future:_future,builder:(context,s){
    if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator(color:_pink));
    if(s.hasError||!s.hasData){return Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[
     const Icon(Icons.error_outline,color:_pink,size:36),const SizedBox(height:12),
     _text('Unable to load system statistics.',bold:true),_text('Check connection and reporting permissions.',color:_muted),TextButton(onPressed:_reload,child:const Text('Retry')),
    ])));}
    return _reportBody(s.data!);
   })),
  ])),
 );
}

class _PartnerDetails extends StatefulWidget {
 final ReportPartner partner;
 final AdminReport report;
 const _PartnerDetails({super.key,required this.partner,required this.report});
 @override State<_PartnerDetails> createState()=>_PartnerDetailsState();
}
class _PartnerDetailsState extends State<_PartnerDetails> {
 int selected=-1;
 Widget panel(List<Widget> children)=>Container(width:double.infinity,padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(16),border:Border.all(color:const Color(0xFFEAE5EB))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:children));
 Widget heading(String label)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(label,style:const TextStyle(color:_navy,fontSize:15,fontWeight:FontWeight.w700)),const SizedBox(height:5),Text(widget.partner.name,style:const TextStyle(color:_pink,fontSize:12,fontWeight:FontWeight.w600)),const SizedBox(height:12)]);
 @override Widget build(BuildContext context){
  final p=widget.partner,r=widget.report;
  final values=selected<0?p.monthly:p.packages[selected].monthly;
  return Column(children:[
   panel([heading('Bookings by Package'),if(p.packages.isEmpty)const Text('No packages listed.'),for(int i=0;i<p.packages.length;i++)Padding(padding:const EdgeInsets.only(bottom:8),child:InkWell(borderRadius:BorderRadius.circular(10),onTap:()=>setState(()=>selected=selected==i?-1:i),child:Container(padding:const EdgeInsets.all(10),decoration:BoxDecoration(color:selected==i?_palette[i%_palette.length].withValues(alpha:.6):const Color(0xFFF8F6F9),borderRadius:BorderRadius.circular(10)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(children:[Expanded(child:Text(p.packages[i].name,style:const TextStyle(color:_navy,fontWeight:FontWeight.w600))),const SizedBox(width:8),Flexible(child:_percentLabel(_pct(p.packages[i].count,p.count),_palette[i%_palette.length],_chartInk(_palette[i%_palette.length])))]),const SizedBox(height:8),LinearProgressIndicator(value:p.count==0?0:p.packages[i].count/p.count,color:_palette[i%_palette.length],backgroundColor:const Color(0xFFEAE5EB)),const SizedBox(height:5),Text('${_number(p.packages[i].count)} bookings',style:const TextStyle(color:_muted,fontSize:12))])))),const Text('Tap a package to filter monthly bookings.',style:TextStyle(color:_muted,fontSize:11))]),
   const SizedBox(height:8),
   panel([heading('Monthly Bookings'),DropdownButtonHideUnderline(child:DropdownButton<int>(isExpanded:true,value:selected,menuMaxHeight:280,borderRadius:BorderRadius.circular(12),dropdownColor:Colors.white,items:[const DropdownMenuItem<int>(value:-1,child:Text('All Packages')),for(int i=0;i<p.packages.length;i++)DropdownMenuItem<int>(value:i,child:Text(p.packages[i].name,maxLines:2,overflow:TextOverflow.ellipsis))],onChanged:(v){if(v!=null&&v>=-1&&v<p.packages.length){setState(()=>selected=v);}})),const SizedBox(height:8),_InteractiveReportChart(key:ValueKey(selected),data:[for(int j=0;j<r.months.length;j++)_Datum(_month(r.months[j].month),values[j],_pastelPink)],unit:'bookings',monthlyBars:true),const Divider(),Row(children:[const Expanded(child:Text('Total bookings',style:TextStyle(color:_muted))),Text(_number(values.fold<int>(0,(a,b)=>a+b)),style:const TextStyle(color:_navy,fontWeight:FontWeight.w800,fontSize:18))]),const SizedBox(height:5),Text('By booking month · Through ${_date(r.end)}',style:const TextStyle(color:_muted,fontSize:11))]),
  ]);
 }
}
class _GroupedMonthlyChart extends StatefulWidget {
 final AdminReport report;
 const _GroupedMonthlyChart({required this.report});
 @override State<_GroupedMonthlyChart> createState()=>_GroupedMonthlyChartState();
}
class _GroupedMonthlyChartState extends State<_GroupedMonthlyChart> {
 final List<bool> visible=[true,true,true];
 int selected=-1;
 @override void didUpdateWidget(covariant _GroupedMonthlyChart oldWidget){
  super.didUpdateWidget(oldWidget);
  if(oldWidget.report!=widget.report){selected=-1;}
 }
 @override Widget build(BuildContext context){
  final r=widget.report;
  return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   Wrap(spacing:6,runSpacing:6,children:[for(int i=0;i<3;i++) InkWell(
    onTap:()=>setState(()=>visible[i]=!visible[i]),borderRadius:BorderRadius.circular(9),
    child:Container(padding:const EdgeInsets.all(8),decoration:BoxDecoration(color:visible[i]?_colors[i]:const Color(0xFFF3F1F4),borderRadius:BorderRadius.circular(9)),child:Text(['Physical','Online','Confinement'][i],style:TextStyle(color:visible[i]?_navy:_muted,fontSize:11,fontWeight:FontWeight.w600))),
   )]),
   const SizedBox(height:8),
   LayoutBuilder(builder:(context,c){
    final width=math.max(c.maxWidth,32.0+r.months.length*58.0);
    return SingleChildScrollView(scrollDirection:Axis.horizontal,child:GestureDetector(behavior:HitTestBehavior.opaque,onTapUp:(e){
     final x=e.localPosition.dx-32;
     if(x<0||x>=width-42)return;
     final i=(x/(width-42)*r.months.length).floor();
     setState(()=>selected=selected==i?-1:i);
    },child:SizedBox(width:width,height:195,child:CustomPaint(painter:_GroupedMonthlyPainter(r,List<bool>.of(visible),selected)))));
   }),
   if(selected>=0&&selected<r.months.length)Container(width:double.infinity,padding:const EdgeInsets.all(10),decoration:BoxDecoration(color:const Color(0xFFF8F6F9),borderRadius:BorderRadius.circular(10)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text(_month(r.months[selected].month),style:const TextStyle(color:_navy,fontWeight:FontWeight.w700)),
    for(int j=0;j<3;j++) Padding(padding:const EdgeInsets.only(top:5),child:Row(children:[Expanded(child:Text(_names[j],style:const TextStyle(fontSize:12,color:_muted))),Text(_number(r.months[selected].counts[j+1]),style:const TextStyle(color:_navy,fontWeight:FontWeight.w700))])),
   ])),
   const SizedBox(height:6),
   Text('Through ${_date(r.end)}',style:const TextStyle(color:_muted,fontSize:11)),
   const Text('Tap to select or clear.',style:TextStyle(color:_muted,fontSize:11)),
  ]);
 }
}
class _GroupedMonthlyPainter extends CustomPainter {
 final AdminReport report; final List<bool> visible; final int selected;
 _GroupedMonthlyPainter(this.report,this.visible,this.selected);
 void text(Canvas c,String value,double x,double y,{bool center=true}){
  final t=TextPainter(text:TextSpan(text:value,style:const TextStyle(fontSize:10,color:_navy)),textDirection:TextDirection.ltr)..layout();
  t.paint(c,Offset(x-(center?t.width/2:0),y));
 }
 @override void paint(Canvas c,Size size){
  final months=report.months;
  final width=size.width-42, height=size.height-45;
  if(width<=0||months.isEmpty)return;
  final maxValue=months.expand((m)=>m.counts.skip(1)).fold<int>(0,math.max);
  final step=math.max(1,(maxValue/4).ceil()), ceiling=step*4;
  final spacing=width/months.length;
  for(int i=0;i<=4;i++){
   final y=15+height*(1-i/4);
   c.drawLine(Offset(32,y),Offset(size.width-10,y),Paint()..color=const Color(0xFFEAE5EB));
   text(c,'${i*step}',0,y-6,center:false);
  }
  for(int i=0;i<months.length;i++){
   final center=32+spacing*(i+.5);
   final bar=math.min(18.0,spacing*.22);
   for(int j=0;j<3;j++){
    if(!visible[j])continue;
    final n=months[i].counts[j+1], x=center+(j-1)*(bar+2), y=15+height*(1-n/ceiling);
    final color=_colors[j].withValues(alpha:selected<0||selected==i?1:.35);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(x-bar/2,y,x+bar/2,15+height),const Radius.circular(3)),Paint()..color=color);
    if(n>0&&(months.length<=6||selected==i))text(c,'$n',x,y-13);
   }
   text(c,_months[months[i].month.month-1],center,18+height);
  }
 }
 @override bool shouldRepaint(covariant _GroupedMonthlyPainter oldDelegate)=>true;
}

class _InteractiveReportChart extends StatefulWidget {
 final List<_Datum> data; final bool donut,line,monthlyBars; final String unit;
 final AdminReport? registrationReport;
 const _InteractiveReportChart({super.key,required this.data,this.donut=false,this.line=false,this.monthlyBars=false,this.unit='records',this.registrationReport});
 @override State<_InteractiveReportChart> createState()=>_InteractiveReportChartState();
}
class _InteractiveReportChartState extends State<_InteractiveReportChart> {
 int selected=-1;
 int get total=>widget.data.fold(0,(a,b)=>a+b.count);
 @override void didUpdateWidget(covariant _InteractiveReportChart old){super.didUpdateWidget(old);if(old.registrationReport!=widget.registrationReport||old.data.length!=widget.data.length||List.generate(widget.data.length,(i)=>old.data[i].label!=widget.data[i].label||old.data[i].count!=widget.data[i].count).any((x)=>x))selected=-1;}
 void pick(int i)=>setState(()=>selected=selected==i?-1:i);
 void hit(Offset p,Size size){
  if(widget.data.isEmpty)return;
  if(widget.donut){
   final d=p-Offset(size.width/2,size.height/2);final radius=math.min(size.width,size.height)*.35;
   if(d.distance<radius*.65){setState(()=>selected=-1);return;}
   if(d.distance>radius*1.35||total==0)return;
   final angle=(math.atan2(d.dy,d.dx)+math.pi/2+2*math.pi)%(2*math.pi);
   double end=0;for(int i=0;i<widget.data.length;i++){end+=widget.data[i].count/total*2*math.pi;if(angle<end){pick(i);return;}}
  }else{final w=size.width-42;if(w<=0)return;final i=((p.dx-32)/w*widget.data.length).floor().clamp(0,widget.data.length-1).toInt();pick(i);}
 }
 Widget _registrationBreakdown(AdminReport report,int index){
  final month=report.months[index], total=report.months[index].counts[0];
  final roles=report.registrationRoles;
  return Container(width:double.infinity,margin:const EdgeInsets.only(top:8),padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:const Color(0xFFF8F5FA),borderRadius:BorderRadius.circular(12)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   Row(children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('${_fullMonths[month.month.month-1]} ${month.month.year}',style:const TextStyle(color:_insightPurple,fontWeight:FontWeight.w700,fontSize:15)),const Text('New registrations',style:TextStyle(color:_muted,fontSize:12))])),Text(_number(total),style:const TextStyle(color:_navy,fontSize:26,fontWeight:FontWeight.w800))]),
   const Divider(),const Text('Registration Breakdown by Role',style:TextStyle(color:_navy,fontWeight:FontWeight.w700,fontSize:13)),const SizedBox(height:8),
   for(int i=0;i<roles.length;i++) Padding(padding:const EdgeInsets.symmetric(vertical:4),child:Row(children:[
    Container(width:10,height:10,decoration:BoxDecoration(color:_palette[i%_palette.length],borderRadius:BorderRadius.circular(3))),const SizedBox(width:8),
    Expanded(child:Text(_label(roles[i]),style:const TextStyle(color:_navy,fontSize:12))),const SizedBox(width:5),
    Text(_number(month.userRoles[roles[i]]??0),style:const TextStyle(color:_navy,fontWeight:FontWeight.w700,fontSize:14)),const SizedBox(width:8),
    Flexible(child:Align(alignment:Alignment.centerRight,child:_percentLabel(_pct(month.userRoles[roles[i]]??0,total),_palette[i%_palette.length],_chartInk(_palette[i%_palette.length])))),
   ])),
   const SizedBox(height:4),const Text('Grouped by current account role.',style:TextStyle(color:_muted,fontSize:11)),
  ]));
 }
 @override Widget build(BuildContext context){
  if(widget.data.isEmpty)return const Text('No records in this period.',style:TextStyle(color:_muted));
  final d=selected>=0&&selected<widget.data.length?widget.data[selected]:null;
  Widget legendItem(int i)=>Padding(
   padding:const EdgeInsets.only(bottom:6),
   child:InkWell(
    borderRadius:BorderRadius.circular(10),
    onTap:()=>pick(i),
    child:AnimatedContainer(
     duration:const Duration(milliseconds:180),
     padding:const EdgeInsets.symmetric(horizontal:8,vertical:8),
     constraints:const BoxConstraints(minHeight:44),
     decoration:BoxDecoration(
      color:selected==i?widget.data[i].color.withValues(alpha:.55):const Color(0xFFF8F6F9),
      borderRadius:BorderRadius.circular(10),
      border:Border.all(color:selected==i?_chartInk(widget.data[i].color).withValues(alpha:.28):const Color(0xFFEAE5EB)),
     ),
     child:Row(children:[
      Container(width:10,height:10,decoration:BoxDecoration(color:widget.data[i].color,borderRadius:BorderRadius.circular(3))),
      const SizedBox(width:8),
      Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(widget.data[i].label,style:TextStyle(color:_navy,fontSize:11.5,fontWeight:selected==i?FontWeight.w700:FontWeight.w500)),Text(_number(widget.data[i].count),style:const TextStyle(color:_muted,fontSize:11))])),
      const SizedBox(width:5),Flexible(child:_percentLabel(_pct(widget.data[i].count,total),widget.data[i].color,_chartInk(widget.data[i].color))),
     ]),
    ),
   ),
  );
  return Column(children:[
   if(widget.donut)
    LayoutBuilder(builder:(context,c){
     final chartSize=math.min(140.0, c.maxWidth*.40);
     final chartVisualSize=Size(chartSize,chartSize);
     return Row(crossAxisAlignment:CrossAxisAlignment.center,children:[
      GestureDetector(
       behavior:HitTestBehavior.opaque,
       onTapUp:(event)=>hit(event.localPosition,chartVisualSize),
       child:SizedBox(
        width:chartSize,
        height:chartSize,
        child:Stack(alignment:Alignment.center,children:[
         Positioned.fill(child:CustomPaint(painter:_ReportPainter(widget.data,selected,donut:true,line:false))),
         IgnorePointer(child:SizedBox(width:chartSize*.56,child:Column(mainAxisSize:MainAxisSize.min,children:[
          Text(_number(d?.count??total),textAlign:TextAlign.center,style:TextStyle(fontSize:chartSize*.19,fontWeight:FontWeight.w800,color:_navy)),
          Text(d==null?'Total':d.label,textAlign:TextAlign.center,maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:11,color:_muted)),
          if(d!=null)Text(_pct(d.count,total),style:TextStyle(color:_chartInk(d.color),fontWeight:FontWeight.w700,fontSize:11)),
         ]))),
        ]),
       ),
      ),
      const SizedBox(width:10),
      Expanded(child:Column(children:[for(int i=0;i<widget.data.length;i++) legendItem(i)])),
     ]);
    })
   else ...[
    LayoutBuilder(builder:(context,c){final height=200.0;final width=widget.monthlyBars?math.max(c.maxWidth,42.0+widget.data.length*45.0):c.maxWidth;final size=Size(width,height);return SingleChildScrollView(scrollDirection:Axis.horizontal,child:GestureDetector(behavior:HitTestBehavior.opaque,onTapUp:(event)=>hit(event.localPosition,size),child:SizedBox(height:height,width:width,child:CustomPaint(painter:_ReportPainter(widget.data,selected,donut:false,line:widget.line)))));}),
    if(widget.registrationReport!=null&&d!=null) _registrationBreakdown(widget.registrationReport!,selected)
    else if((widget.line||widget.monthlyBars)&&d!=null)Padding(padding:const EdgeInsets.only(top:6),child:Text('${d.label} • ${_number(d.count)} ${widget.unit}',style:TextStyle(color:_chartInk(d.color),fontWeight:FontWeight.w700))),
    if(!widget.line&&!widget.monthlyBars)for(int i=0;i<widget.data.length;i++) legendItem(i),
   ],
   const SizedBox(height:2),
   Align(alignment:Alignment.centerLeft,child:Text(widget.registrationReport!=null?'Tap a month to view or clear role breakdown.':'Tap to select or clear.',style:TextStyle(color:_muted,fontSize:11))),
  ]);
 }
}
class _ReportPainter extends CustomPainter {
 final List<_Datum> data;final int selected;final bool donut,line;
 _ReportPainter(this.data,this.selected,{required this.donut,required this.line});
 void label(Canvas c,String text,Offset p,{Color color=_muted,double font=10,bool center=true}){final t=TextPainter(text:TextSpan(text:text,style:TextStyle(color:color,fontSize:font)),textDirection:TextDirection.ltr)..layout();t.paint(c,Offset(p.dx-(center?t.width/2:0),p.dy));}
 @override void paint(Canvas c,Size size){
  if(data.isEmpty)return;final total=data.fold<int>(0,(a,b)=>a+b.count);
  if(donut){final radius=math.min(size.width,size.height)*.35;final rect=Rect.fromCircle(center:Offset(size.width/2,size.height/2),radius:radius);final paint=Paint()..style=PaintingStyle.stroke..strokeWidth=radius*.38; c.drawArc(rect,0,2*math.pi,false,paint..color=const Color(0xFFF0EDF2));if(total==0)return;double start=-math.pi/2;for(int i=0;i<data.length;i++){final sweep=data[i].count/total*2*math.pi;c.drawArc(rect,start,sweep,false,paint..color=data[i].color.withValues(alpha:selected<0||selected==i?1:.22)..strokeWidth=radius*(selected == i ? 0.48 : 0.38));start+=sweep;}return;}
  final width=size.width-42,height=size.height-42;if(width<=0||height<=0)return;
  final maxValue=data.map((d)=>d.count).reduce(math.max);final step=math.max(1,(maxValue/4).ceil());final ceiling=step*4;final spacing=width/data.length;
  for(int i=0;i<=4;i++){final y=12+height*(1-i/4);c.drawLine(Offset(32,y),Offset(size.width-10,y),Paint()..color=const Color(0xFFEAE5EB));label(c,'${step*i}',Offset(1,y-6),center:false,font:9);}
  Offset point(int i)=>Offset(32+spacing*(i+.5),12+height*(1-data[i].count/ceiling));
  if(line){final path=Path();for(int i=0;i<data.length;i++){final p=point(i);if(i==0){path.moveTo(p.dx,p.dy);}else{path.lineTo(p.dx,p.dy);}}if(data.length>1){final area=Path.from(path)..lineTo(point(data.length-1).dx,12+height)..lineTo(point(0).dx,12+height)..close();c.drawPath(area,Paint()..color=data.first.color.withValues(alpha:.50));}c.drawPath(path,Paint()..color=_chartInk(data.first.color)..style=PaintingStyle.stroke..strokeWidth=2.5);}
  for(int i=0;i<data.length;i++){final p=point(i);final color=data[i].color.withValues(alpha:selected<0||selected==i?1:.3);if(line){c.drawCircle(p,selected==i?5:3,Paint()..color=_chartInk(color));}else{final bw=math.min(42.0,spacing*.64);c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(p.dx-bw/2,p.dy,p.dx+bw/2,12+height),const Radius.circular(4)),Paint()..color=color);}if(selected==i||data.length<=6)label(c,'${data[i].count}',Offset(p.dx,p.dy-13),color:_navy,font:10);final stride=math.max(1,(data.length/(width/48)).ceil());if(i%stride==0||(i==data.length-1&&i%stride>1))label(c,line?data[i].label.split(' ').first:(data[i].label.length>12?'${data[i].label.substring(0,10)}…':data[i].label),Offset(p.dx,15+height),font:9);}
 }
 @override bool shouldRepaint(covariant _ReportPainter old)=>true;
}

Future<Uint8List> _buildAdminPdf(AdminReport r) async {
 final doc=pw.Document();
 final navy=PdfColor.fromInt(0xFF17214A),pink=PdfColor.fromInt(0xFFD91C78),muted=PdfColor.fromInt(0xFF626879),border=PdfColor.fromInt(0xFFD8D5DF);
 final pale=PdfColor.fromInt(0xFFF5F1F7);
 pw.TextStyle style({double size=10,bool bold=false,PdfColor? color})=>pw.TextStyle(fontSize:size,fontWeight:bold?pw.FontWeight.bold:pw.FontWeight.normal,color:color??navy);
 pw.Widget percentLabel(String value,Color background,Color ink)=>pw.Container(
  padding:const pw.EdgeInsets.symmetric(horizontal:8,vertical:3),
  decoration:pw.BoxDecoration(color:PdfColor.fromInt(background.toARGB32()),borderRadius:pw.BorderRadius.circular(12)),
  child:pw.Text(value,style:style(size:10,bold:true,color:PdfColor.fromInt(ink.toARGB32()))));
 pw.Widget title(String s)=>pw.Padding(padding:const pw.EdgeInsets.only(top:12,bottom:6),child:pw.Text(s,style:style(size:14,bold:true)));
 pw.Widget note(String s)=>pw.Padding(padding:const pw.EdgeInsets.only(top:6),child:pw.Text(s,style:style(size:9,color:muted)));
 pw.Widget kpi(String k,String v,Color color,Color ink)=>pw.Container(height:64,padding:const pw.EdgeInsets.all(9),decoration:pw.BoxDecoration(color:PdfColor.fromInt(color.toARGB32()),borderRadius:pw.BorderRadius.circular(7)),child:pw.Column(crossAxisAlignment:pw.CrossAxisAlignment.start,mainAxisAlignment:pw.MainAxisAlignment.center,children:[pw.Text(k,style:style(color:muted)),pw.SizedBox(height:3),pw.Text(v,style:style(size:22,bold:true,color:PdfColor.fromInt(ink.toARGB32())))]));
 pw.Widget pair(pw.Widget a,pw.Widget b)=>pw.Row(children:[pw.Expanded(child:a),pw.SizedBox(width:8),pw.Expanded(child:b)]);
 pw.Widget insight(_Insight s)=>pw.Container(
  margin:const pw.EdgeInsets.only(bottom:5),padding:const pw.EdgeInsets.all(7),
  decoration:pw.BoxDecoration(border:pw.Border.all(color:border),borderRadius:pw.BorderRadius.circular(6)),
  child:pw.Row(crossAxisAlignment:pw.CrossAxisAlignment.center,children:[
   pw.Container(width:5,height:28,color:PdfColor.fromInt(s.color.toARGB32())),pw.SizedBox(width:8),
   pw.Expanded(child:pw.Column(crossAxisAlignment:pw.CrossAxisAlignment.start,children:[pw.Text(s.title,style:style(size:9,color:muted)),pw.Text(s.result,style:style(size:12,bold:true,color:PdfColor.fromInt(s.accent.toARGB32())))])),
   if(s.metric.isNotEmpty)...[pw.SizedBox(width:6),pw.Text(s.metric,style:style(size:12,bold:true))],
   if(s.percentage.isNotEmpty)...[pw.SizedBox(width:6),percentLabel(s.percentage,s.color,s.accent)],
  ]));
 pw.Widget cell(String value,{bool header=false,bool first=false,bool total=false})=>pw.Padding(
  padding:const pw.EdgeInsets.symmetric(horizontal:6,vertical:3),
  child:pw.Text(value,textAlign:first?pw.TextAlign.left:pw.TextAlign.right,style:style(size:9,bold:header||total)));
 // Real bordered tables, with a repeated header if a continuation page is needed.
 pw.Widget table(List<String> headers,List<List<String>> rows,{bool totals=false,Map<int,pw.TableColumnWidth>? widths})=>pw.Table(
  border:pw.TableBorder.all(color:border,width:.55),columnWidths:widths??{0:const pw.FlexColumnWidth(1.5)},
  children:[
   pw.TableRow(repeat:true,decoration:pw.BoxDecoration(color:pale),children:[for(int i=0;i<headers.length;i++)cell(headers[i],header:true,first:i==0)]),
   for(int j=0;j<rows.length;j++)pw.TableRow(decoration:pw.BoxDecoration(color:totals&&j==rows.length-1?pale:j.isOdd?PdfColor.fromInt(0xFFFAF9FB):PdfColors.white),children:[for(int i=0;i<rows[j].length;i++)cell(rows[j][i],first:i==0,total:totals&&j==rows.length-1)]),
  ]);
 pw.Widget monthTable(List<String> names,List<List<int>> values)=>table(
  ['Month',...names],
  [for(int i=0;i<r.months.length;i++)[_month(r.months[i].month),for(final v in values)_number(v[i])],
   ['Total',for(final v in values)_number(v.fold<int>(0,(a,b)=>a+b))]],totals:true);
 // Monthly grouped bars with a shared scale; exact values are printed in the table.
 pw.Widget monthlyChart(List<String> names,List<List<int>> values,List<Color> colors){
  final maxValue=math.max(1,values.expand((x)=>x).fold<int>(0,math.max));
  final svg=StringBuffer('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 500 124">');
  final step=440/r.months.length;
  final bw=math.min(24.0,step*.78/values.length);
  for(int i=0;i<=4;i++){
   final y=96-i*20;
   svg.write('<line x1="36" y1="$y" x2="486" y2="$y" stroke="#e8e5eb" stroke-width="0.7"/>');
  }
  svg.write('<text x="29" y="99" text-anchor="end" font-size="8" fill="#626879">0</text><text x="29" y="19" text-anchor="end" font-size="8" fill="#626879">$maxValue</text>');
  for(int i=0;i<r.months.length;i++){
   final centre=40+step*(i+.5);
   for(int j=0;j<values.length;j++){
    final h=80*values[j][i]/maxValue;
    final x=centre+(j-values.length/2)*bw;
    final color='#${(colors[j].toARGB32()&0xffffff).toRadixString(16).padLeft(6,'0')}';
    if(h>0)svg.write('<rect x="$x" y="${96-h}" width="${bw*.85}" height="$h" rx="1.5" fill="$color"/>');
   }
   svg.write('<text x="$centre" y="110" text-anchor="middle" font-size="8" fill="#626879">${_months[r.months[i].month.month-1]}</text>');
  }
  svg.write('</svg>');
  return pw.Container(padding:const pw.EdgeInsets.all(6),decoration:pw.BoxDecoration(border:pw.Border.all(color:border),borderRadius:pw.BorderRadius.circular(6)),child:pw.Column(children:[
   pw.Wrap(spacing:12,runSpacing:4,children:[for(int j=0;j<names.length;j++)pw.Row(mainAxisSize:pw.MainAxisSize.min,children:[pw.Container(width:9,height:9,color:PdfColor.fromInt(colors[j].toARGB32())),pw.SizedBox(width:4),pw.Text(names[j],style:style(size:9))])]),
   pw.SvgImage(svg:svg.toString(),width:500,height:92),
  ]));
 }
 pw.Widget distribution(String name,List<_Datum> values,{bool donut=false, double donutSize=100, int? denominator}){
  final total=denominator??values.fold<int>(0,(a,b)=>a+b.count);
  String hex(Color color)=>'#${(color.toARGB32()&0xffffff).toRadixString(16).padLeft(6,'0')}';
  final svg=StringBuffer('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 160 160">');
  if(donut){svg.write('<circle cx="80" cy="80" r="55" fill="none" stroke="#eeeeee" stroke-width="23"/>');double angle=-math.pi/2;for(final v in values){if(v.count==0||total==0)continue;final sweep=2*math.pi*v.count/total;if(v.count==total){svg.write('<circle cx="80" cy="80" r="55" fill="none" stroke="${hex(v.color)}" stroke-width="23"/>');}else{final end=angle+sweep;svg.write('<path d="M ${80+55*math.cos(angle)} ${80+55*math.sin(angle)} A 55 55 0 ${sweep>math.pi?1:0} 1 ${80+55*math.cos(end)} ${80+55*math.sin(end)}" fill="none" stroke="${hex(v.color)}" stroke-width="23"/>');}angle+=sweep;}svg.write('<text x="80" y="85" text-anchor="middle" font-size="18" fill="#17214a">$total</text>');}svg.write('</svg>');
  final legend=pw.Column(crossAxisAlignment:pw.CrossAxisAlignment.start,children:[for(final v in values)pw.Padding(padding:const pw.EdgeInsets.symmetric(vertical:2),child:pw.Column(crossAxisAlignment:pw.CrossAxisAlignment.start,children:[pw.Row(children:[pw.Container(width:8,height:8,color:PdfColor.fromInt(v.color.toARGB32())),pw.SizedBox(width:6),pw.Expanded(child:pw.Text(v.label,style:style(size:9))),pw.Text(_number(v.count),style:style(size:11,bold:true)),pw.SizedBox(width:6),percentLabel(_pct(v.count,total),v.color,_chartInk(v.color))]),if(!donut)...[pw.SizedBox(height:4),pw.Stack(children:[pw.Container(height:8,width:300,color:PdfColor.fromInt(0xFFF0EDF2)),pw.Container(height:8,width:total==0?0:300*v.count/total,color:PdfColor.fromInt(v.color.toARGB32()))])]]))]);
  return pw.Container(padding:const pw.EdgeInsets.all(7),decoration:pw.BoxDecoration(border:pw.Border.all(color:border),borderRadius:pw.BorderRadius.circular(6)),child:pw.Column(crossAxisAlignment:pw.CrossAxisAlignment.start,children:[pw.Text(name,style:style(size:12,bold:true)),pw.SizedBox(height:6),if(donut)pw.Row(children:[pw.SvgImage(svg:svg.toString(),width:donutSize,height:donutSize),pw.SizedBox(width:12),pw.Expanded(child:legend)])else legend]));
 }

 // Each logical section starts on a fresh A4 page. MultiPage is retained only
 // as a safeguard for exceptionally long names or unusually large data sets.
 // Tables can repeat their header instead of leaving unlabelled data fragments.
 void section(String heading,List<pw.Widget> content){
  doc.addPage(pw.MultiPage(
   pageFormat:PdfPageFormat.a4,margin:const pw.EdgeInsets.all(32),maxPages:100,
   header:(c)=>pw.Container(padding:const pw.EdgeInsets.only(bottom:7),decoration:pw.BoxDecoration(border:pw.Border(bottom:pw.BorderSide(color:border))),child:pw.Column(crossAxisAlignment:pw.CrossAxisAlignment.start,children:[
    pw.Row(mainAxisAlignment:pw.MainAxisAlignment.spaceBetween,children:[pw.Text('MomEase',style:style(size:16,bold:true,color:pink)),pw.Text('Management report | Internal use',style:style(size:9,color:muted))]),
    pw.SizedBox(height:4),pw.Text('${_date(r.start)} - ${_date(r.end)}  |  System-wide',style:style(size:9,color:muted)),
   ])),
   footer:(c)=>pw.Container(padding:const pw.EdgeInsets.only(top:7),decoration:pw.BoxDecoration(border:pw.Border(top:pw.BorderSide(color:border))),child:pw.Row(mainAxisAlignment:pw.MainAxisAlignment.spaceBetween,children:[pw.Text('Aggregate system data only',style:style(size:9,color:muted)),pw.Text('Page ${c.pageNumber} of ${c.pagesCount}',style:style(size:9,color:muted))])),
   build:(c)=>[pw.SizedBox(height:12),pw.Text(heading,style:style(size:21,bold:true)),pw.SizedBox(height:8),...content],
  ));
 }
 final insights=_insights(r);
 final serviceNames=['Physical','Online','Confinement'];
 final serviceValues=[for(int i=1;i<=3;i++)r.series(i)];
 section('01 / Executive Overview',[
  pw.Text('System Analytics & Management Report',style:style(size:11,color:muted)),
  pw.SizedBox(height:7),
  pair(kpi('Total Accounts',_number(r.totalUsers),_pastelPink,_insightPink),kpi('New Users',_number(r.total(0)),_lilac,_insightPurple)),
  title('Quick Insights'),for(final s in insights)insight(s),
  title('Monthly Service Bookings'),monthlyChart(serviceNames,serviceValues,_colors),pw.SizedBox(height:6),
  monthTable(serviceNames,serviceValues),
  note('Bookings by creation month and current status. Valid: confirmed/completed consultations and paid confirmed/checked-in/completed stays. Updated ${_stamp(r)} MYT.'),
 ]);
 section('02 / User Statistics',[
  pair(kpi('Total Accounts',_number(r.totalUsers),_pastelPink,_insightPink),kpi('New Users',_number(r.total(0)),_lilac,_insightPurple)),
  title('User Distribution'),distribution('Current accounts by role',_roleData(r),donut:true),
  title('Monthly Registrations'),monthlyChart(['New registrations'],[r.series(0)],[_lilac]),pw.SizedBox(height:6),
  title('Monthly Registrations by Role'),
  monthTable([...r.registrationRoles.map(_label),'Total'],[...r.registrationRoles.map(r.registrationSeries),r.series(0)]),
  note('Registrations by account creation month and current account role.'),
 ]);
 section('03 / Consultation Performance',[
  distribution('Consultation Status - Physical + Online',_bookingData(r),donut:true,donutSize:74),pw.SizedBox(height:6),
  title('Status by Consultation Type'),
  table(['Status','Physical','Online'],[
   for(final status in ['confirmed','completed','cancelled'])[_label(status),
    for(final service in ['physical','tele']) '${_number(r.statusCount(service:service,status:status))} (${_pct(r.statusCount(service:service,status:status),_bookingData(r,service:service).fold<int>(0,(a,b)=>a+b.count))})'],
   ['Total',for(final service in ['physical','tele'])_number(_bookingData(r,service:service).fold<int>(0,(a,b)=>a+b.count))]
  ],totals:true),
  title('Monthly Consultation Bookings'),
  monthlyChart(['Physical','Online'],[r.series(1),r.series(2)],[_pastelPink,_lilac]),pw.SizedBox(height:6),
  monthTable(['Physical','Online'],[r.series(1),r.series(2)]),
  note('Confirmed: booked, not completed. Completed: consultation finished. Cancelled: appointment cancelled.'),
 ]);
 // Bound ranking rows per page, keeping each page labelled even with many centres.
 for(int start=0;start<math.max(1,r.partners.length);start+=12){
  final end=math.min(start+12,r.partners.length);
  section(start==0?'04 / Partner Performance':'04 / Partner Performance (continued)',[
   pair(kpi('Active partners',_number(r.partners.where((p)=>p.status=='active').length),_lavender,_insightPurple),kpi('Valid bookings',_number(r.eligiblePartners),_mint,_insightGreen)),
   title('Most Booked Centre'),insight(insights.last),
   title('Confinement Centre Ranking'),
   if(r.partners.isEmpty)pw.Text('No centres listed.',style:style(color:muted))else
    table(['Centre','Rank','Bookings','Share'],[
     for(final p in r.partners.sublist(start,end))[p.name,'${1+r.partners.where((x)=>x.count>p.count).length}',_number(p.count),_pct(p.count,r.eligiblePartners)],
     if(end==r.partners.length)['All centres','-',_number(r.eligiblePartners),_pct(r.eligiblePartners,r.eligiblePartners)]
    ],totals:end==r.partners.length,widths:{0:const pw.FlexColumnWidth(3),1:const pw.FlexColumnWidth(.7),2:const pw.FlexColumnWidth(1),3:const pw.FlexColumnWidth(1)}),
   note('${r.simulatedPartners} simulated bookings included. Valid stays: paid or simulated-paid, confirmed, checked in or completed.'),
  ]);
 }
 for(int partnerIndex=0;partnerIndex<r.partners.length;partnerIndex++){
  final p=r.partners[partnerIndex];
  // Up to three packages per page: full names, all months and totals stay together.
  for(int start=0;start<math.max(1,p.packages.length);start+=3){
   final end=math.min(start+3,p.packages.length);
   final packages=p.packages.sublist(start,end);
   final packageColors=[for(int j=start;j<end;j++)_palette[j%_palette.length]];
   section('${(5+partnerIndex).toString().padLeft(2,'0')} / ${p.name}${start>0?' (continued)':''}',[
    pair(kpi('Valid bookings',_number(p.count),_pastelPink,_navy),kpi('Booking share',_pct(p.count,r.eligiblePartners),_lavender,_insightPurple)),
    title('Bookings by Package'),
    if(packages.isEmpty)pw.Text('No packages listed.',style:style(color:muted))else
     distribution('Package booking share within this centre',[for(int j=0;j<packages.length;j++)_Datum(packages[j].name,packages[j].count,packageColors[j])],denominator:p.count),
    title('Monthly Bookings'),
    monthlyChart(['All Packages'],[p.monthly],[_pastelPink]),pw.SizedBox(height:6),
    monthTable(['All Packages',...packages.map((pkg)=>pkg.name)],[p.monthly,...packages.map((pkg)=>pkg.monthly)]),
    note('All Packages includes every package at this centre. ${p.simulated} simulated bookings included. Data through ${_date(r.end)}.'),
   ]);
  }
 }
 return doc.save();
}
class _AdminReportPreview extends StatefulWidget {
 final Uint8List bytes;final String filename;
 const _AdminReportPreview({required this.bytes,required this.filename});
 @override State<_AdminReportPreview> createState()=>_AdminReportPreviewState();
}
class _AdminReportPreviewState extends State<_AdminReportPreview> {
 bool _saving=false;
 Future<void> _save() async {
  if(_saving)return;
  setState(()=>_saving=true);
  try {
   final path=await FilePicker.saveFile(dialogTitle:'Save management report',fileName:widget.filename,bytes:widget.bytes);
   if(path!=null&&mounted)await MomEaseSuccessDialog.show(context,title:'Report saved!',message:'Your PDF report has been saved.');
  } catch(e) {
   debugPrint('[AdminReporting] save_failed ${e.runtimeType}');
   if(mounted)await MomEaseErrorDialog.show(context,message:'Unable to save the PDF. Please try again.');
  } finally {if(mounted)setState(()=>_saving=false);}
 }
 @override Widget build(BuildContext context)=>Scaffold(backgroundColor:Colors.white,appBar:AppBar(centerTitle:true,leading:IconButton(icon:const Icon(Icons.arrow_back_ios_new_rounded),onPressed:()=>Navigator.maybePop(context)),title:const Text('Management Report',style:TextStyle(fontSize:18,fontWeight:FontWeight.w800)),foregroundColor:_navy,backgroundColor:Colors.white),body:SafeArea(child:Column(children:[Expanded(child:Localizations.override(
   context:context,
   delegates:const [native.DefaultMaterialLocalizations.delegate],
   child:native.Material(child:PdfPreview(build:(_)=>widget.bytes,pdfFileName:widget.filename,initialPageFormat:PdfPageFormat.a4,canChangePageFormat:false,canChangeOrientation:false,canDebug:false,allowPrinting:true,allowSharing:true)),
  )),Padding(padding:const EdgeInsets.all(16),child:AppStyles.primaryActionButton(label:'Download PDF',onPressed:_saving?null:_save,isLoading:_saving))])));
}
