import 'package:flutter/foundation.dart';
import '../services/ai_chat_service.dart';

class AiChatController extends ChangeNotifier {
  final _service = AiChatService();
  final List<Map<String, String>> _messages = [];
  List<Map<String, String>> get messages => List.unmodifiable(_messages);
  bool busy = false;
  bool _disposed = false;
  String? error;

  Future<bool> send(String raw) async {
    final text = raw.trim();
    if (_disposed || busy || text.isEmpty || text.length > 1500) return false;
    busy = true;
    error = null;
    _messages.add({'role': 'user', 'text': text});
    notifyListeners();
    try {
      // Keep at most five completed turns plus the current question.
      final start = _messages.length > 11 ? _messages.length - 11 : 0;
      final reply = await _service.ask(_messages.sublist(start));
      if (_disposed) return false;
      _messages.add({'role': 'model', 'text': reply});
      return true;
    } catch (e) {
      if (_disposed) return false;
      _messages.removeLast();
      error = e is AiChatException ? e.message : 'Unable to reach AI. Please try again.';
      debugPrint('[AiChat] request_failed type=${e.runtimeType}');
      return false;
    } finally {
      if (!_disposed) {
        busy = false;
        notifyListeners();
      }
    }
  }

  void clear() {
    if (busy || _disposed) return;
    _messages.clear();
    error = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _messages.clear();
    super.dispose();
  }
}
