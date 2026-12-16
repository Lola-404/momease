import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:gal/gal.dart';

/// Shared light-themed photo viewer for chat bubbles and shared media.
class ChatPhotoViewer extends StatefulWidget {
  const ChatPhotoViewer({super.key, required this.url});
  final String url;

  @override
  State<ChatPhotoViewer> createState() => _ChatPhotoViewerState();
}

class _ChatPhotoViewerState extends State<ChatPhotoViewer> {
  static const navy = Color(0xFF17214A);
  static const pink = Color(0xFFD678A5);
  bool saving = false;

  Future<void> saveToGallery() async {
    if (saving) return;
    setState(() => saving = true);
    final client = HttpClient();
    File? temp;
    try {
      final request = await client.getUrl(Uri.parse(widget.url));
      final response = await request.close();
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('Photo download failed: ${response.statusCode}');
      }
      temp = File('${Directory.systemTemp.path}/momease_photo_${DateTime.now().microsecondsSinceEpoch}.jpg');
      final sink = temp.openWrite();
      try {
        await sink.addStream(response);
      } finally {
        await sink.close();
      }
      await Gal.putImage(temp.path, album: 'MomEase');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Photo saved to your gallery.'),
        backgroundColor: pink,
      ));
    } catch (error) {
      debugPrint('Chat photo save failed: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Could not save photo. Check photo permissions and try again.'),
        ));
      }
    } finally {
      client.close(force: true);
      if (temp != null) {
        try { if (await temp.exists()) await temp.delete(); } catch (_) {}
      }
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFFFFBFE),
    appBar: AppBar(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      centerTitle: true,
      leading: IconButton(
        onPressed: () => Navigator.pop(context),
        icon: const Icon(Icons.arrow_back_ios_new_rounded, color: navy, size: 20),
      ),
      title: const Text('Photo', style: TextStyle(
        color: navy, fontSize: 17, fontWeight: FontWeight.w600,
      )),
      actions: [
        IconButton(
          tooltip: 'Save photo to gallery',
          onPressed: saving ? null : saveToGallery,
          icon: saving
              ? const SizedBox(width: 20, height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: pink))
              : const Icon(Icons.download_rounded, color: pink, size: 26),
        ),
        const SizedBox(width: 6),
      ],
    ),
    body: Center(
      child: InteractiveViewer(
        minScale: 0.7,
        maxScale: 5,
        child: Image.network(
          widget.url,
          fit: BoxFit.contain,
          loadingBuilder: (context, child, progress) => progress == null
              ? child
              : const Center(child: CircularProgressIndicator(color: pink)),
          errorBuilder: (context, error, stack) => const Center(
            child: Text('Photo unavailable', style: TextStyle(color: navy)),
          ),
        ),
      ),
    ),
  );
}
