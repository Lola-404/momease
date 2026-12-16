import 'package:material_ui/material_ui.dart';
import '../../utils/app_styles.dart';
class ConfUI {
 static const navy=AppStyles.navy,pink=AppStyles.pink,purple=AppStyles.purple,muted=AppStyles.grey;
 static const bg=Color(0xFFFDFBFD);
 static InputDecoration field(String label,{String? hint})=>InputDecoration(labelText:label,hintText:hint,labelStyle:AppStyles.inputLabel,hintStyle:AppStyles.inputHint,filled:true,fillColor:Colors.white,contentPadding:const EdgeInsets.symmetric(horizontal:15,vertical:15),enabledBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(14),borderSide:const BorderSide(color:Color(0xFFEAE4EB))),focusedBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(14),borderSide:const BorderSide(color:AppStyles.pink,width:1.5)),errorBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(14),borderSide:const BorderSide(color:AppStyles.error)));
 static Widget card({required Widget child,EdgeInsets? padding})=>Container(padding:padding??const EdgeInsets.all(17),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(18),border:Border.all(color:const Color(0xFFF1EBF0)),boxShadow:[BoxShadow(color:Colors.black.withValues(alpha:0.035),blurRadius:10,offset:const Offset(0,3))]),child:child);
 static Widget pill(String s,{Color color=pink})=>Container(padding:const EdgeInsets.symmetric(horizontal:10,vertical:5),decoration:BoxDecoration(color:color.withValues(alpha:0.11),borderRadius:BorderRadius.circular(20)),child:Text(s,style:TextStyle(color:color,fontSize:11,fontWeight:FontWeight.w700)));
 static Widget stayDuration(Object? start, Object? end) {
   final a = start is DateTime ? start : DateTime.tryParse(start?.toString() ?? '');
   final b = end is DateTime ? end : DateTime.tryParse(end?.toString() ?? '');
   if (a == null || b == null) return const SizedBox.shrink();
   final days = DateTime.utc(b.year,b.month,b.day).difference(DateTime.utc(a.year,a.month,a.day)).inDays + 1;
   if (days <= 0) return const SizedBox.shrink();
   return Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Row(children: [
     const Icon(Icons.schedule_rounded, color: pink, size: 17), const SizedBox(width: 7),
     Expanded(child: Text('$days ${days == 1 ? "Day" : "Days"} Stay', style: const TextStyle(color: pink, fontWeight: FontWeight.w600, fontSize: 13))),
   ]));
 }
 static Widget paymentSummary(String formattedAmount, Object? paymentStatus, {Object? bookingStatus}) {
   final status = paymentStatus?.toString() ?? '';
   final simulated = status.startsWith('simulated_');
   final base = simulated ? status.substring('simulated_'.length) : status;
   final processing = bookingStatus == 'processing_payment';
   final label = processing ? 'Processing' : switch (base) {
     'paid' => 'Paid',
     'unpaid' => 'Unpaid',
     'failed' => 'Payment failed',
     'refunded' => 'Refunded',
     'partially_refunded' => 'Partially refunded',
     _ => 'Not recorded',
   };
   final color = processing ? const Color(0xFF7560B5) : switch(base) {
     'paid' || 'refunded' => const Color(0xFF008B73),
     'failed' => const Color(0xFFC44561),
     'unpaid' => const Color(0xFF99701F),
     'partially_refunded' => const Color(0xFF397DB5),
     _ => muted,
   };
   final paypal = ['paid','refunded','partially_refunded'].contains(base);
   return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
     const Text('Total amount', style: TextStyle(color: muted,fontSize: 12)),
     Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
       Expanded(child: Text(formattedAmount, style: const TextStyle(color: pink,fontSize: 22,fontWeight: FontWeight.w800))),
       const SizedBox(width: 8), Flexible(child: Align(alignment: Alignment.centerRight,child: pill(label,color:color))),
     ]),
     if (paypal) ...[
       const SizedBox(height: 10),
       Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
         const Expanded(child: Text('Payment method',style: TextStyle(color:muted,fontSize:12))),
         Text.rich(
           const TextSpan(
             style: TextStyle(fontWeight: FontWeight.w800, fontStyle: FontStyle.italic, fontSize: 17, letterSpacing: -0.2),
             children: [
               TextSpan(text:'Pay',style:TextStyle(color:Color(0xFF003087))),
               TextSpan(text:'Pal',style:TextStyle(color:Color(0xFF009CDE))),
             ],
           ),
         ),
       ]),
     ],
   ]);
 }
 static Widget button(String name,VoidCallback? fn,{IconData? icon})=>SizedBox(height:AppStyles.primaryButtonHeight,child:DecoratedBox(decoration:AppStyles.primaryButtonDecoration(),child:ElevatedButton.icon(onPressed:fn,style:AppStyles.primaryButtonStyle(),icon:Icon(icon??Icons.check_circle_outline,color:Colors.white,size:19),label:Text(name,style:AppStyles.primaryButtonText))));
 static Widget page({required String title,required Widget child,List<Widget>? actions})=>Scaffold(backgroundColor:bg,appBar:AppBar(leading:Builder(builder:(context)=>IconButton(icon:const Icon(Icons.arrow_back_ios_new_rounded),onPressed:()=>Navigator.maybePop(context))),title:Text(title,style:AppStyles.sectionTitle.copyWith(fontSize:19)),centerTitle:true,backgroundColor:Colors.white,surfaceTintColor:Colors.white,foregroundColor:navy,elevation:0,actions:actions),body:SafeArea(child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:720),child:child))));
 static String date(DateTime d)=>'${d.day.toString().padLeft(2,'0')}/${d.month.toString().padLeft(2,'0')}/${d.year}';
 static void error(BuildContext c,Object e){if(c.mounted)ScaffoldMessenger.of(c).showSnackBar(SnackBar(content:Text('Action failed: $e'),backgroundColor:Colors.red.shade700));}
 static void success(BuildContext c,String s){if(c.mounted)ScaffoldMessenger.of(c).showSnackBar(SnackBar(content:Text(s),backgroundColor:Colors.green.shade700));}
}
