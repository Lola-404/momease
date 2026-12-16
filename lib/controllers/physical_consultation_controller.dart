import '../services/physical_consultation_service.dart';
import '../services/teleconsultation/teleconsultation_service.dart';

class PhysicalConsultationController {
  PhysicalConsultationController({PhysicalConsultationService? service}) : api=service??PhysicalConsultationService();
  final PhysicalConsultationService api;
  List<Map<String,dynamic>> doctors=[],slots=[],appointments=[],onlineSlots=[];
  Map<String,dynamic> profile={};
  Future<void> load({required bool doctor,bool caregiver=false}) async {
    if(caregiver){appointments=await api.appointments();return;}
    final result=await Future.wait([api.slots(),api.appointments(),if(!doctor) api.doctors() else TeleconsultationService().slots()]);
    slots=result[0];appointments=result[1];doctors=doctor?[]:result[2];
    if(doctor) onlineSlots=result[2];
    if(!doctor) profile=await api.ownProfile();
  }
  Future<List<Map<String,dynamic>>> adminSchedule(DateTime day)=>api.adminSchedule(day);
  Future<Map<String,dynamic>> adminAddDay(DateTime day,List<int> doctors)=>api.adminAddDay(day,doctors);
  Future<int> removeDay(DateTime day,{int? doctorId})=>api.removeDay(day,doctorId:doctorId);
  Future<List<Map<String,dynamic>>> adminBranches()=>api.adminBranches();
  Future<List<Map<String,dynamic>>> adminBooked(DateTime day,int id)=>api.adminBooked(day,id);
  Future<void> cancel(int id)=>api.cancel(id);
  Future<int> removeSelected(List<int> ids)=>api.removeSelected(ids);
  Future<int> book(int id,String reason)=>api.book(id,reason);
  Future<void> addSlot(DateTime day,int hour,int minute)=>api.addSlot(day,hour,minute);
  Future<void> addSlots(DateTime day,List<int> minutes)=>api.addSlots(day,minutes);
  Future<void> removeSlot(int id)=>api.removeSlot(id);
  Future<void> complete(int id,String notes,String advice,String type,String details)=>api.complete(id,notes,advice,type,details);
  Future<List<Map<String,dynamic>>> teleAppointments()=>TeleconsultationService().bookings();
  // Both confirmed and completed visits for the dashboard.
  Future<List<Map<String,dynamic>>> combinedAppointments() async {
    final result=await Future.wait([api.appointments(),TeleconsultationService().bookings()]);
    final rows=[for(final r in result[0]) {...r,'appointment_type':'Physical Consultation'},for(final r in result[1]) {...r,'appointment_type':'Teleconsultation'}];
    return rows.where((r)=>r['status']=='confirmed'||r['status']=='completed').toList()..sort((a,b)=>DateTime.parse(a['start_at'].toString()).compareTo(DateTime.parse(b['start_at'].toString())));
  }
}
