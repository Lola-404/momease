class CommunityPost {
  final String id, authorId, content, title;
  final bool anonymous;
  final List<String> images;
  final DateTime createdAt;
  DateTime? updatedAt;
  final String? videoPath;
  int views=0;
  String authorName='Mama'; String? avatar;
  int likes=0, comments=0; bool liked=false;
  CommunityPost.fromJson(Map<String,dynamic> j)
    : id=j['post_id'].toString(), authorId=j['created_by_user_id'].toString(),
      content=j['content']??'', title=j['title']??'', anonymous=j['is_anonymous']??false,
      images=(j['image_paths'] as List? ?? []).map((e)=>e.toString()).toList(),
      videoPath=j['video_path']?.toString(),
      createdAt=DateTime.tryParse(j['created_at']??'')??DateTime.now() {
      updatedAt=DateTime.tryParse(j['updated_at']?.toString()??'');
    }
}
class CommunityComment {
 final String id,authorId,text; final DateTime createdAt;
 String authorName='Mama';
 CommunityComment.fromJson(Map<String,dynamic> j)
 : id=j['comment_id'].toString(),authorId=j['user_id'].toString(),text=j['comment']??'',
 createdAt=DateTime.tryParse(j['created_at']??'')??DateTime.now();
}
class CentreMention {final int id;final String name;CentreMention(this.id,this.name);}
