import '../models/community_model.dart';
import '../services/community_service.dart';
class CommunityController {
 final CommunityService service=CommunityService();
 Future<List<CommunityPost>> load()=>service.posts();
 List<CommunityPost> filter(List<CommunityPost> items,String query,String sort){
  final q=query.trim().toLowerCase();
  final cutoff=DateTime.now().subtract(const Duration(days:30));
  final out=items.where((p)=>(p.content.toLowerCase().contains(q)||p.title.toLowerCase().contains(q)) && (sort=='Latest'||!p.createdAt.isBefore(cutoff))).toList();
  if(sort=='Most Liked'){out.sort((a,b)=>b.likes.compareTo(a.likes));}
  else if(sort=='Most Discussed'){out.sort((a,b)=>b.comments.compareTo(a.comments));}
  else{out.sort((a,b)=>b.createdAt.compareTo(a.createdAt));}
  return out;
 }
}
