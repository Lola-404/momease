import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';
import 'provider_package_details_screen.dart';
import '../../controllers/confinement_logger.dart';
import 'package:material_ui/material_ui.dart';
import '../../controllers/confinement_controller.dart';
import '../../models/confinement_models.dart';
import 'confinement_ui.dart';
class PackageFormScreen extends StatefulWidget {
 final ConfinementPackage? package;
 const PackageFormScreen({super.key,this.package});
 @override State<PackageFormScreen> createState()=>_PackageFormScreenState();
}
class _PackageFormScreenState extends State<PackageFormScreen>{
 final form=GlobalKey<FormState>(),name=TextEditingController(),description=TextEditingController(),price=TextEditingController(),duration=TextEditingController(),capacity=TextEditingController(),services=TextEditingController();
 DateTime from=DateTime.now(),until=DateTime.now().add(const Duration(days:365));
 String availability='available'; String? status='active';bool saving=false;
 Uint8List? photoBytes; String? photoName; bool pickingPhoto=false;
 @override void initState(){super.initState();final p=widget.package;if(p!=null){name.text=p.name;description.text=p.description;price.text=p.price.toStringAsFixed(2);duration.text=p.duration.toString();capacity.text=p.capacity.toString();services.text=p.services;from=p.from;until=p.until;availability=p.availability;status=p.status=='archived'?null:p.status;}else{duration.text='28';capacity.text='1';}}
 @override void dispose(){for(final c in [name,description,price,duration,capacity,services]){c.dispose();}super.dispose();}
 String? textValid(String? value,int min,int max){final s=value?.trim()??'';if(s.length<min||s.length>max)return 'Enter $min–$max characters';return null;}
 Future<void> selectDate(bool start) async{final current=start?from:until;final picked=await showDatePicker(context:context,firstDate:DateTime(2020),lastDate:DateTime(2100),initialDate:current);if(picked!=null)setState((){if(start){from=picked;if(until.isBefore(from))until=from;}else{until=picked;}});}
 Future<void> pickPhoto() async {
  if(saving || pickingPhoto) return;
  setState(()=>pickingPhoto=true);
  try {
   final picked=await ImagePicker().pickImage(source:ImageSource.gallery,imageQuality:85,maxWidth:1800);
   if(picked==null || !mounted) return;
   final bytes=await picked.readAsBytes();
   final filename=picked.name.toLowerCase();
   if(bytes.isEmpty || bytes.length>5*1024*1024 || !RegExp(r'\.(jpg|jpeg|png|webp)$').hasMatch(filename)) {
    if(mounted) ConfUI.error(context,'Choose a JPG, PNG or WEBP photo up to 5 MB.'); return;
   }
   if(mounted) setState((){photoBytes=bytes;photoName=filename;});
  } catch(e,stack){ConfinementLogger.error('PACKAGE.PHOTO',e,stack);if(mounted) ConfUI.error(context,'Unable to select photo.');}
  finally{if(mounted)setState(()=>pickingPhoto=false);}
 }
 Future<void> save()async{
  if(saving||pickingPhoto||!form.currentState!.validate()){ConfinementLogger.info('PACKAGE.FORM','Save skipped: busy or invalid fields');return;}
  if(until.isBefore(from)){ConfUI.error(context,'End date must not precede start date');return;}
  ConfinementLogger.info('PACKAGE.FORM',widget.package==null?'Submitting new package':'Submitting edited package');setState(()=>saving=true);
  try{await ConfinementController().savePackage(id:widget.package?.id,name:name.text.trim(),description:description.text.trim(),price:double.parse(price.text),duration:int.parse(duration.text),capacity:int.parse(capacity.text),from:from,until:until,services:services.text.trim(),availability:availability,status:status!,photoBytes:photoBytes,photoName:photoName);
   ConfinementLogger.success('PACKAGE.FORM','Package saved');if(mounted){ConfUI.success(context,'Package saved successfully');Navigator.pop(context,true);}
  }catch(e,stack){ConfinementLogger.error('PACKAGE.FORM',e,stack);ConfUI.error(context,e);}finally{if(mounted)setState(()=>saving=false);}
 }
 @override Widget build(BuildContext context)=>ConfUI.page(title:widget.package==null?'Add Package':'Edit Package',child:Form(key:form,child:ListView(padding:const EdgeInsets.fromLTRB(20,24,20,32),children:[
  Text('Package Details',style:TextStyle(fontWeight:FontWeight.w800,fontSize:20,color:ConfUI.navy)),const SizedBox(height:7),const Text('Provide accurate details for customers.',style:TextStyle(color:ConfUI.muted,fontSize:12)),const SizedBox(height:22),
  if(photoBytes!=null) ClipRRect(borderRadius:BorderRadius.circular(14),child:AspectRatio(aspectRatio:16/9,child:Image.memory(photoBytes!,fit:BoxFit.cover))) else PackageCoverPhoto(url:widget.package?.coverUrl??''),
  const SizedBox(height:10),
  OutlinedButton.icon(onPressed:saving||pickingPhoto?null:pickPhoto,icon:const Icon(Icons.photo_library_outlined),label:Text(pickingPhoto?'Selecting...': 'Choose package photo')),
  if(photoBytes!=null) TextButton(onPressed:saving?null:()=>setState((){photoBytes=null;photoName=null;}),child:const Text('Discard selected photo')),
  const SizedBox(height:16),
  TextFormField(controller:name,maxLength:100,decoration:ConfUI.field('Package Name *'),validator:(v)=>textValid(v,3,100)),const SizedBox(height:12),
  TextFormField(controller:description,maxLines:4,maxLength:2500,decoration:ConfUI.field('Description *'),validator:(v)=>textValid(v,10,2500)),const SizedBox(height:12),
  LayoutBuilder(builder:(context,c)=>c.maxWidth<355?Column(children:[_price(),const SizedBox(height:12),_duration()]):Row(children:[Expanded(child:_price()),const SizedBox(width:12),Expanded(child:_duration())])),const SizedBox(height:14),
  TextFormField(controller:capacity,keyboardType:TextInputType.number,decoration:ConfUI.field('Capacity (simultaneous bookings) *'),validator:(v){final n=int.tryParse(v??'');return n==null||n<1||n>10000?'Enter a number between 1 and 10000':null;}),const SizedBox(height:14),
  TextFormField(controller:services,maxLines:3,maxLength:3000,decoration:ConfUI.field('Included Services (optional)',hint:'Nurse care, meals, private room...')),const SizedBox(height:12),
  Text('Available Booking Dates',style:TextStyle(fontWeight:FontWeight.w800,fontSize:16,color:ConfUI.navy)),const SizedBox(height:12),
  Row(children:[Expanded(child:OutlinedButton.icon(onPressed:()=>selectDate(true),icon:const Icon(Icons.event),label:Text('From ${ConfUI.date(from)}'))),const SizedBox(width:8),Expanded(child:OutlinedButton.icon(onPressed:()=>selectDate(false),icon:const Icon(Icons.event),label:Text('To ${ConfUI.date(until)}')))]),const SizedBox(height:15),
  DropdownButtonFormField<String>(initialValue:availability,decoration:ConfUI.field('Availability'),items:const [DropdownMenuItem(value:'available',child:Text('Available')),DropdownMenuItem(value:'unavailable',child:Text('Unavailable'))],onChanged:(v)=>setState(()=>availability=v!)),const SizedBox(height:13),
  DropdownButtonFormField<String>(initialValue:status,decoration:ConfUI.field('Package Status'),items:const [DropdownMenuItem(value:'active',child:Text('Active')),DropdownMenuItem(value:'inactive',child:Text('Inactive'))],validator:(v)=>v==null?'Select Active or Inactive':null,onChanged:(v)=>setState(()=>status=v)),const SizedBox(height:22),
  ConfUI.button(saving?'Saving...':'Save Package',saving||pickingPhoto?null:save,icon:Icons.save_outlined),
 ])));
 Widget _price()=>TextFormField(controller:price,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:ConfUI.field('Price (RM) *'),validator:(v){final n=double.tryParse(v??'');return n==null||!n.isFinite||n<=0||n>1000000||!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(v?.trim()??'')?'Enter a valid price with up to 2 decimal places':null;});
 Widget _duration()=>TextFormField(controller:duration,keyboardType:TextInputType.number,decoration:ConfUI.field('Duration (days) *'),validator:(v){final n=int.tryParse(v??'');return n==null||n<1||n>120?'Enter 1–120 days':null;});
}
