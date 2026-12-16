import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Health Insights: mood is one final value per Malaysia calendar day;
/// symptoms count entries by their start_at Malaysia calendar day.
class HealthInsightsScreen extends StatefulWidget {
  const HealthInsightsScreen({super.key});
  @override
  State<HealthInsightsScreen> createState() => _HealthInsightsScreenState();
}

class _HealthInsightsScreenState extends State<HealthInsightsScreen> {
  static const pink = Color(0xFFEC1681);
  static const navy = Color(0xFF17203B);
  static const muted = Color(0xFF7C8197);
  static const green = Color(0xFF05AF65);
  static const amber = Color(0xFFF6B517);
  static const blue = Color(0xFF367BFF);
  int _days = 7;
  bool _loading = true;
  String? _error;
  List<Map<String,dynamic>> _moods = [];
  List<Map<String,dynamic>> _symptoms = [];

  DateTime _malaysia(DateTime date) => date.toUtc().add(const Duration(hours: 8));
  DateTime _dateOnly(DateTime d) => DateTime.utc(d.year,d.month,d.day);
  String _key(DateTime d) => '${d.year.toString().padLeft(4,'0')}-${d.month.toString().padLeft(2,'0')}-${d.day.toString().padLeft(2,'0')}';
  DateTime _today() => _dateOnly(_malaysia(DateTime.now()));
  List<DateTime> get _dates => List.generate(_days,(i)=>_today().subtract(Duration(days:_days-i-1)));
  static const _months=['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
  String _label(DateTime d) => '${d.day} ${_months[d.month-1]}';

  @override void initState(){super.initState();_load();}
  Future<void> _load() async {
    final user=Supabase.instance.client.auth.currentUser;
    if(user==null){setState((){_loading=false;_error='Please log in again.';});return;}
    setState((){_loading=true;_error=null;});
    try{
      final start=_dates.first;
      final startUtc=start.subtract(const Duration(hours:8)).toIso8601String();
      final results=await Future.wait([
        Supabase.instance.client.from('pregnancy_mood_records')
          .select('mood,mood_date,updated_at').eq('user_id',user.id)
          .gte('mood_date',_key(start)).lte('mood_date',_key(_today()))
          .order('updated_at',ascending:false),
        Supabase.instance.client.from('momease_symptom_entries')
          .select('id,start_at,momease_symptom_types(name)')
          .eq('user_id',user.id).gte('start_at',startUtc)
          .order('start_at',ascending:false),
      ]);
      if(!mounted)return;
      setState((){
        _moods=(results[0] as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList();
        _symptoms=(results[1] as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList();
        _loading=false;
      });
      debugPrint('[HealthInsights] Loaded trend data for $_days days.');
    }catch(e){
      debugPrint('[HealthInsights] Fetch failed: ${e.runtimeType}');
      if(mounted)setState((){_loading=false;_error='Unable to load health insights. Please retry.';});
    }
  }
  Map<String,String> get _moodByDay {
    final map=<String,String>{};
    for(final row in _moods){
      final day=row['mood_date']?.toString()??'';
      map.putIfAbsent(day,()=>row['mood']?.toString()??'');
    }
    return map;
  }
  Map<String,int> get _symptomCounts {
    final counts=<String,int>{};
    final valid=_dates.map(_key).toSet();
    for(final entry in _symptoms){
      final date=DateTime.tryParse(entry['start_at']?.toString()??'');
      if(date==null)continue;
      final key=_key(_dateOnly(_malaysia(date)));
      if(valid.contains(key))counts[key]=(counts[key]??0)+1;
    }
    return counts;
  }
  Map<String,int> get _symptomTypes {
    final counts=<String,int>{};
    final valid=_dates.map(_key).toSet();
    for(final entry in _symptoms){
      final date=DateTime.tryParse(entry['start_at']?.toString()??'');
      if(date==null||!valid.contains(_key(_dateOnly(_malaysia(date)))))continue;
      final rel=entry['momease_symptom_types'];
      final name=rel is Map ? (rel['name']?.toString()??'Other') : 'Other';
      counts[name]=(counts[name]??0)+1;
    }
    return counts;
  }
  Widget _card({required String title,required String subtitle,required Widget child,Widget? trailing})=>Container(
    margin:const EdgeInsets.only(bottom:15),
    padding:const EdgeInsets.fromLTRB(15,17,15,17),
    decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(16),
      border:Border.all(color:const Color(0xFFF2F1F5)),
      boxShadow:const [BoxShadow(color:Color(0x09000000),blurRadius:12,offset:Offset(0,4))]),
    child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[Expanded(child:Text(title,style:const TextStyle(color:navy,fontWeight:FontWeight.w800,fontSize:15))),?trailing]),
      const SizedBox(height:5),
      Text(subtitle,style:const TextStyle(color:muted,fontSize:10)),
      const SizedBox(height:17),child,
    ]),
  );
  Widget _period()=>Container(
    height:31,padding:const EdgeInsets.symmetric(horizontal:8),
    decoration:BoxDecoration(borderRadius:BorderRadius.circular(7),border:Border.all(color:const Color(0xFFECECF0))),
    child:DropdownButtonHideUnderline(child:DropdownButton<int>(
      value:_days,isDense:true,icon:const Icon(Icons.keyboard_arrow_down,color:pink,size:18),
      style:const TextStyle(color:navy,fontWeight:FontWeight.w600,fontSize:10),
      items:const [7,14,30].map((n)=>DropdownMenuItem(value:n,child:Text('$n Days'))).toList(),
      onChanged:(value){if(value!=null&&value!=_days){setState(()=>_days=value);_load();}},
    )),
  );
  @override Widget build(BuildContext context)=>Scaffold(
    backgroundColor:const Color(0xFFFDFCFD),
    appBar:AppBar(backgroundColor:Colors.white,surfaceTintColor:Colors.white,centerTitle:true,
      leading:IconButton(icon:const Icon(Icons.arrow_back_ios_new_rounded,color:pink,size:20),onPressed:()=>Navigator.maybePop(context)),
      title:const Text('Health Insights',style:TextStyle(color:navy,fontWeight:FontWeight.w800,fontSize:18))),
    body:RefreshIndicator(onRefresh:_load,color:pink,child:_loading
      ?const Center(child:CircularProgressIndicator(color:pink))
      :_error!=null
        ?ListView(children:[const SizedBox(height:140),Center(child:Text('Unable to load health insights.')),Center(child:TextButton(onPressed:_load,child:const Text('Retry')))])
        :ListView(padding:const EdgeInsets.fromLTRB(14,4,14,28),children:[
          const Center(child:Text('An overview of your mood and symptoms.',style:TextStyle(color:muted,fontSize:11))),
          const SizedBox(height:17),
          _card(title:'Mood Trend',subtitle:'Your mood over the past $_days days',trailing:_period(),child:_moodCard()),
          _card(title:'Symptom Trend',subtitle:'Number of symptoms recorded over the past $_days days',trailing:_period(),child:_symptomCard()),
          _card(title:'Symptom Pattern',subtitle:'Most common symptoms in the past $_days days',
            trailing:TextButton(onPressed:_showAllSymptoms,child:const Text('View All ›',style:TextStyle(color:pink,fontSize:11,fontWeight:FontWeight.w700))),
            child:_patternCard()),
        ]),
    ),
  );
  Widget _moodCard(){
    final byDay=_moodByDay;
    final vals=_dates.map((d)=>switch(byDay[_key(d)]){'good'=>2.0,'neutral'=>1.0,'low'=>0.0,_=>null}).toList();
    final counts=[2.0,1.0,0.0].map((v)=>vals.where((x)=>x==v).length).toList();
    return Column(children:[
      SizedBox(height:159,child:Row(children:[
        SizedBox(width:76,child:Column(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
          _moodAxis('😊','Good'),_moodAxis('😐','Neutral'),_moodAxis('😢','Low'),
        ])),
        Expanded(child:CustomPaint(painter:_TrendPainter(values:vals,minY:0,maxY:2,line:green,
          perPointColors:vals.map((v)=>v==2?green:v==1?amber:blue).toList()),child:const SizedBox.expand())),
      ])),
      const SizedBox(height:7),_dateLabels(),
      const SizedBox(height:22),
      Row(children:[
        _summary('😊','Good',counts[0],green),_summary('😐','Neutral',counts[1],amber),_summary('😢','Low',counts[2],blue),
      ]),
    ]);
  }
  Widget _moodAxis(String emoji,String name)=>Row(
    mainAxisSize:MainAxisSize.min,
    children:[
      Text(emoji,style:const TextStyle(fontSize:14)),
      const SizedBox(width:3),
      Flexible(child:Text(name,maxLines:1,overflow:TextOverflow.ellipsis,
        style:const TextStyle(fontSize:9,color:muted))),
    ],
  );
  Widget _summary(String emoji,String name,int days,Color color)=>Expanded(child:Row(mainAxisAlignment:MainAxisAlignment.center,children:[
    Text(emoji,style:const TextStyle(fontSize:18)),const SizedBox(width:5),
    Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(name,style:const TextStyle(fontSize:10,color:navy)),
      Text('$days ${days==1?'day':'days'}',style:const TextStyle(fontSize:10,color:navy,fontWeight:FontWeight.w700)),
    ]),
  ]));
  Widget _dateLabels()=>Row(children:[
    const SizedBox(width:76),
    Expanded(child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,
      children:[for(final d in _dates) if(_days==7||d==_dates.first||d==_dates.last||_dates.indexOf(d)%(_days==14?3:6)==0)
        Text(_label(d),style:const TextStyle(fontSize:8,color:muted))])),
  ]);
  Widget _symptomCard(){
    final counts=_symptomCounts;
    final values=_dates.map((d)=>(counts[_key(d)]??0).toDouble()).toList();
    final maxY=math.max(4.0,values.fold(0.0,math.max)+1);
    final total=values.fold(0.0,(a,b)=>a+b);
    final average=total/_days;
    return Column(children:[
      SizedBox(height:160,child:Row(children:[
        SizedBox(width:23,child:Column(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
          for(var i=4;i>=0;i--)Text('${(maxY*i/4).round()}',style:const TextStyle(fontSize:9,color:muted)),
        ])),
        Expanded(child:CustomPaint(painter:_TrendPainter(values:values.map<double?>((e)=>e).toList(),
          minY:0,maxY:maxY,line:pink,fill:true),child:const SizedBox.expand())),
      ])),
      const SizedBox(height:7),_dateLabels(),
      const SizedBox(height:19),
      Container(width:double.infinity,padding:const EdgeInsets.all(10),
        decoration:BoxDecoration(color:const Color(0xFFFFF0F6),borderRadius:BorderRadius.circular(7)),
        child:Text('◉   You recorded an average of ${average.toStringAsFixed(1)} symptoms per day.',
          style:const TextStyle(color:navy,fontSize:10))),
    ]);
  }
  List<MapEntry<String,int>> get _sortedTypes {
    final list=_symptomTypes.entries.toList()..sort((a,b){final c=b.value.compareTo(a.value);return c!=0?c:a.key.compareTo(b.key);});
    return list;
  }
  Color _typeColor(int i)=>[const Color(0xFFFF78AE),const Color(0xFFC17CF6),const Color(0xFF70CFA6),const Color(0xFFFFC247),const Color(0xFF849FF6)][i%5];
  IconData _typeIcon(String name){
    final n=name.toLowerCase();
    if(n.contains('head'))return Icons.psychology_outlined;
    if(n.contains('back'))return Icons.accessibility_new_outlined;
    if(n.contains('nausea'))return Icons.sick_outlined;
    if(n.contains('fatigue'))return Icons.water_drop_outlined;
    if(n.contains('sleep')||n.contains('insomnia'))return Icons.nights_stay_outlined;
    return Icons.health_and_safety_outlined;
  }
  Widget _patternCard(){
    final sorted=_sortedTypes;
    if(sorted.isEmpty)return const Padding(padding:EdgeInsets.all(18),child:Center(child:Text('No symptoms recorded in this period.',style:TextStyle(color:muted,fontSize:11))));
    final total=sorted.fold<int>(0,(sum,e)=>sum+e.value);
    return Column(children:[
      for(var i=0;i<math.min(5,sorted.length);i++)...[
        Row(children:[
          CircleAvatar(radius:14,backgroundColor:_typeColor(i).withValues(alpha:.15),child:Icon(_typeIcon(sorted[i].key),color:_typeColor(i),size:17)),
          const SizedBox(width:9),
          SizedBox(width:75,child:Text(sorted[i].key,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:navy,fontSize:10))),
          Expanded(child:ClipRRect(borderRadius:BorderRadius.circular(8),child:LinearProgressIndicator(
            value:sorted[i].value/total,minHeight:5,color:_typeColor(i),backgroundColor:const Color(0xFFF3F1F5)))),
          const SizedBox(width:8),
          SizedBox(width:49,child:Text('${sorted[i].value} times',textAlign:TextAlign.right,style:const TextStyle(color:muted,fontSize:9))),
          const SizedBox(width:7),
          SizedBox(width:31,child:Text('${(100*sorted[i].value/total).round()}%',textAlign:TextAlign.right,
            style:TextStyle(color:_typeColor(i),fontSize:10,fontWeight:FontWeight.w700))),
        ]),
        const SizedBox(height:15),
      ],
      Container(width:double.infinity,padding:const EdgeInsets.all(10),
        decoration:BoxDecoration(color:const Color(0xFFFFF0F6),borderRadius:BorderRadius.circular(7)),
        child:Text('${sorted.first.key} is your most common symptom.',style:const TextStyle(color:navy,fontSize:10))),
    ]);
  }
  void _showAllSymptoms(){
    final sorted=_sortedTypes;
    final total=sorted.fold<int>(0,(sum,e)=>sum+e.value);
    showModalBottomSheet<void>(context:context,isScrollControlled:true,showDragHandle:true,
      backgroundColor:Colors.white,builder:(ctx)=>SafeArea(child:Padding(
        padding:const EdgeInsets.fromLTRB(20,8,20,24),
        child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Text('All Symptom Patterns',style:TextStyle(fontSize:18,fontWeight:FontWeight.w800,color:navy)),
          const SizedBox(height:15),
          Flexible(child:ListView(shrinkWrap:true,children:[
            if(sorted.isEmpty)const Text('No symptoms recorded.'),
            for(var i=0;i<sorted.length;i++)ListTile(
              leading:Icon(_typeIcon(sorted[i].key),color:_typeColor(i)),
              title:Text(sorted[i].key),subtitle:Text('${sorted[i].value} ${sorted[i].value==1?'time':'times'}'),
              trailing:Text('${total==0?0:(sorted[i].value*100/total).round()}%')),
          ])),
        ]),
      )));
  }
}

class _TrendPainter extends CustomPainter {
  _TrendPainter({required this.values,required this.minY,required this.maxY,required this.line,this.fill=false,this.perPointColors});
  final List<double?> values;
  final double minY,maxY;
  final Color line;
  final bool fill;
  final List<Color?>? perPointColors;
  @override void paint(Canvas canvas,Size size){
    const left=6.0,right=6.0,top=12.0,bottom=12.0;
    final w=math.max(1.0,size.width-left-right);
    final h=math.max(1.0,size.height-top-bottom);
    for(var i=0;i<5;i++){
      final y=top+h*i/4;
      canvas.drawLine(Offset(left,y),Offset(size.width-right,y),
        Paint()..color=const Color(0xFFEDECF1)..strokeWidth=.8);
    }
    if(values.isEmpty)return;
    Offset point(int i,double v)=>Offset(left+(values.length==1?w/2:w*i/(values.length-1)),
      top+h*(1-(v-minY)/(maxY-minY)));
    final path=Path();
    var active=false;
    final segments=<List<Offset>>[];
    var current=<Offset>[];
    for(var i=0;i<values.length;i++){
      final v=values[i];
      if(v==null){
        if(current.isNotEmpty)segments.add(current);
        current=<Offset>[];active=false;continue;
      }
      final pt=point(i,v);
      if(!active){path.moveTo(pt.dx,pt.dy);active=true;}else{path.lineTo(pt.dx,pt.dy);}
      current.add(pt);
    }
    if(current.isNotEmpty)segments.add(current);
    for(final seg in segments){
      if(fill&&seg.length>1){
        final p=Path()..moveTo(seg.first.dx,top+h);
        for(final pt in seg) {
          p.lineTo(pt.dx,pt.dy);
        }
        p.lineTo(seg.last.dx,top+h);p.close();
        canvas.drawPath(p,Paint()..shader=LinearGradient(
          begin:Alignment.topCenter,end:Alignment.bottomCenter,
          colors:[line.withValues(alpha:.20),line.withValues(alpha:0)]).createShader(Rect.fromLTWH(0,top,size.width,h)));
      }
      for(var i=1;i<seg.length;i++){
        canvas.drawLine(seg[i-1],seg[i],Paint()..color=line..strokeWidth=1.5);
      }
    }
    for(var i=0;i<values.length;i++){
      if(values[i]==null)continue;
      canvas.drawCircle(point(i,values[i]!),3.5,Paint()..color=(perPointColors!=null?perPointColors![i]:null)??line);
    }
  }
  @override bool shouldRepaint(covariant _TrendPainter old)=>true;
}
