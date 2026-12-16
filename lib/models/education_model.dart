class EducationResource {
  final String id, title, category, type, content, videoUrl, coverUrl, status;
  final int? duration;
  final DateTime createdAt;
  EducationResource.fromJson(Map<String,dynamic> j)
      : id=j['resource_id'].toString(), title=j['title']??'', category=j['category']??'General',
        type=j['resource_type']??'article', content=j['content']??'', videoUrl=j['video_url']??'',
        coverUrl=j['cover_url']??'', status=j['status']??'', duration=j['duration_minutes'] as int?,
        createdAt=DateTime.tryParse(j['created_at']??'')??DateTime.now();
}
