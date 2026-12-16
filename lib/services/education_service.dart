import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/education_model.dart';
class EducationService {
 final SupabaseClient db=Supabase.instance.client;
 Future<List<EducationResource>> load() async {
  final data=await db.from('educational_resources').select().eq('status','published').order('created_at',ascending:false);
  return (data as List).map((x)=>EducationResource.fromJson(x)).toList();
 }
}
