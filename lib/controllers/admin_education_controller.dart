import 'dart:typed_data';
import '../services/admin_education_service.dart';
import '../models/education_model.dart';

class AdminEducationController {
  final AdminEducationService _service = AdminEducationService();
  static const categories = ['Nutrition','Baby Growth','Wellness','Symptoms','Mental Health','General'];
  Future<List<EducationResource>> load() => _service.load();
  static String? normalizeVimeo(String input) {
    final uri = Uri.tryParse(input.trim());
    if (uri == null || uri.scheme != 'https' || uri.userInfo.isNotEmpty || uri.hasPort) return null;
    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    String? id, hash;
    if (uri.host == 'player.vimeo.com' && segments.length == 2 && segments.first == 'video') {
      id = segments.last;
    } else if ((uri.host == 'vimeo.com' || uri.host == 'www.vimeo.com') && (segments.length == 1 || segments.length == 2)) {
      id = segments.first;
      if (segments.length == 2) hash = segments.last;
    }
    if (id == null || !RegExp(r'^[0-9]+$').hasMatch(id)) return null;
    hash ??= uri.queryParameters['h'];
    if (hash != null && !RegExp(r'^[a-zA-Z0-9]+$').hasMatch(hash)) return null;
    return Uri.https('player.vimeo.com','/video/$id',hash == null ? null : {'h':hash}).toString();
  }
  static bool validCover(Uint8List bytes, String ext) {
    if (bytes.length < 12 || bytes.length > 5242880) return false;
    if (ext == 'jpg' || ext == 'jpeg') return bytes[0]==255 && bytes[1]==216 && bytes[2]==255;
    if (ext == 'png') return bytes[0]==137 && bytes[1]==80 && bytes[2]==78 && bytes[3]==71 && bytes[4]==13 && bytes[5]==10 && bytes[6]==26 && bytes[7]==10;
    if (ext == 'webp') return String.fromCharCodes(bytes.sublist(0,4))=='RIFF' && String.fromCharCodes(bytes.sublist(8,12))=='WEBP';
    return false;
  }
  Future<void> save({String? id, required String title, required String category, required String type, required String content, required String video, required String cover, required String duration, required String status, Uint8List? bytes, String? extension}) async {
    final minutes = int.tryParse(duration.trim());
    final url = type == 'video' ? normalizeVimeo(video) : null;
    if (title.trim().length < 3 || title.trim().length > 180 || !categories.contains(category) || !['article','video'].contains(type) || !['draft','published'].contains(status) || (type=='article' && content.trim().isEmpty) || (type=='video' && url==null) || (duration.trim().isNotEmpty && (minutes==null || minutes<0 || minutes>600))) throw ArgumentError('Invalid resource');
    if (bytes != null) {
      if (extension == null || !validCover(bytes,extension)) throw ArgumentError('Invalid cover');
      cover = await _service.uploadCover(bytes,extension);
    }
    final coverUri = Uri.tryParse(cover);
    if (coverUri == null || coverUri.scheme != 'https' || coverUri.host.isEmpty) throw ArgumentError('Cover required');
    await _service.save(id, {'title':title.trim(),'category':category,'resource_type':type,'content':content.trim(),'video_url':url,'cover_url':cover,'duration_minutes':minutes,'status':status});
  }
  Future<void> archive(EducationResource r) => _service.changeStatus(r.id,r.status,'archived');
  Future<void> restore(EducationResource r) => _service.changeStatus(r.id,'archived','draft');
}
