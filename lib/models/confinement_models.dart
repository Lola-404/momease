String _cleanPackageName(dynamic value) => value.toString().replaceAll(RegExp(r'\s*\(d[e]mo\)\s*',caseSensitive:false),' ').trim();
class ConfinementPackage {
 final String id,centreId,name,description,availability,status,services;
 final String coverUrl,shortDescription; final List<String> highlights;
 final double price;final int duration,capacity;final DateTime from,until;
 ConfinementPackage({required this.id,required this.centreId,required this.name,required this.description,required this.availability,required this.status,required this.services,required this.price,required this.duration,required this.capacity,required this.from,required this.until,this.coverUrl='',this.shortDescription='',this.highlights=const []});
 factory ConfinementPackage.fromJson(Map<String,dynamic> j)=>ConfinementPackage(
  coverUrl:(j['cover_url']??'').toString(),shortDescription:(j['short_description']??'').toString(),highlights:((j['highlights'] as List?)??[]).whereType<String>().toList(),id:j['confinement_package_id'].toString(),centreId:j['centre_id'].toString(),name:_cleanPackageName(j['package_name']),description:j['description'].toString(),availability:j['availability'].toString(),status:j['status'].toString(),services:(j['included_services']??'').toString(),price:(j['price'] as num).toDouble(),duration:(j['duration_days'] as num).toInt(),capacity:(j['capacity'] as num).toInt(),from:DateTime.parse(j['available_from'].toString()),until:DateTime.parse(j['available_until'].toString()));
}
class ConfinementBooking {
 final String id,packageName,customerName,status,paymentStatus;final String? cancelledReason;
 final double price;final DateTime start,end,created;
 ConfinementBooking({required this.id,required this.packageName,required this.customerName,required this.status,required this.paymentStatus,required this.price,required this.start,required this.end,required this.created,this.cancelledReason});
 factory ConfinementBooking.fromJson(Map<String,dynamic> j)=>ConfinementBooking(id:j['booking_id'].toString(),packageName:_cleanPackageName(j['package_name']),customerName:(j['customer_name']??'Customer').toString(),status:j['booking_status'].toString(),paymentStatus:j['payment_status'].toString(),price:(j['price'] as num).toDouble(),start:DateTime.parse(j['start_date'].toString()),end:DateTime.parse(j['end_date'].toString()),created:DateTime.parse(j['created_at'].toString()),cancelledReason:j['cancelled_reason']?.toString());
}
