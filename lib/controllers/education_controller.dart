import '../models/education_model.dart';
import '../services/education_service.dart';
class EducationController {
 final EducationService service=EducationService();
 Future<List<EducationResource>> load()=>service.load();
 List<EducationResource> filter(List<EducationResource> items,String query,String category){
  final q=query.trim().toLowerCase();
  return items.where((e)=>(category=='All'||e.category==category) && (q.isEmpty||'${e.title} ${e.category} ${e.content}'.toLowerCase().contains(q))).toList();
 }
}
