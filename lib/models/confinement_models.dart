class ConfinementPackage {
 final String id,centreId,name,description,availability,status,services;
 final double price;final int duration,capacity;final DateTime from,until;
 ConfinementPackage({required this.id,required this.centreId,required this.name,required this.description,required this.availability,required this.status,required this.services,required this.price,required this.duration,required this.capacity,required this.from,required this.until});
 factory ConfinementPackage.fromJson(Map<String,dynamic> j)=>ConfinementPackage(
  id:j['confinement_package_id'].toString(),centreId:j['centre_id'].toString(),name:j['package_name'].toString(),description:j['description'].toString(),availability:j['availability'].toString(),status:j['status'].toString(),services:(j['included_services']??'').toString(),price:(j['price'] as num).toDouble(),duration:(j['duration_days'] as num).toInt(),capacity:(j['capacity'] as num).toInt(),from:DateTime.parse(j['available_from'].toString()),until:DateTime.parse(j['available_until'].toString()));
}
class ConfinementBooking {
 final String id,packageName,customerName,status,paymentStatus;final String? cancelledReason;
 final double price;final DateTime start,end,created;
 ConfinementBooking({required this.id,required this.packageName,required this.customerName,required this.status,required this.paymentStatus,required this.price,required this.start,required this.end,required this.created,this.cancelledReason});
 factory ConfinementBooking.fromJson(Map<String,dynamic> j)=>ConfinementBooking(id:j['booking_id'].toString(),packageName:j['package_name'].toString(),customerName:(j['customer_name']??'Customer').toString(),status:j['booking_status'].toString(),paymentStatus:j['payment_status'].toString(),price:(j['price'] as num).toDouble(),start:DateTime.parse(j['start_date'].toString()),end:DateTime.parse(j['end_date'].toString()),created:DateTime.parse(j['created_at'].toString()),cancelledReason:j['cancelled_reason']?.toString());
}
