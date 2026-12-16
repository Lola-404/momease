import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../controllers/ai_chat_controller.dart';
import '../../widgets/snackbar.dart';

class AiChatScreen extends StatefulWidget {
  const AiChatScreen({super.key});
  @override
  State<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends State<AiChatScreen> {
  static const navy = Color(0xFF17214A);
  static const pink = Color(0xFFD91C78);
  final _controller = AiChatController();
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _userId = Supabase.instance.client.auth.currentUser?.id;

  void _bottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted && _scroll.hasClients) {
      _scroll.animateTo(_scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
    }
  });

  Future<void> _send([String? suggestion]) async {
    if (_controller.busy) return;
    if (_userId == null || Supabase.instance.client.auth.currentUser?.id != _userId) {
      MomEaseSnackBar.showError(context, message: 'Sign in again to continue.');
      return;
    }
    final text = (suggestion ?? _input.text).trim();
    if (text.isEmpty || text.length > 1500) {
      MomEaseSnackBar.showError(context, message: 'Enter a message of 1–1500 characters.');
      return;
    }
    _input.clear();
    final future = _controller.send(text);
    _bottom();
    final ok = await future;
    if (!mounted) return;
    if (!ok) {
      _input.text = text;
      MomEaseSnackBar.showError(context, message: _controller.error ?? 'Unable to send message.');
    }
    _bottom();
  }

  @override
  void dispose() {
    _controller.dispose();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    appBar: AppBar(backgroundColor: Colors.white, surfaceTintColor: Colors.white,
      elevation: 0, centerTitle: true,
      leading: IconButton(onPressed: () => Navigator.of(context).pop(),
        icon: const Icon(Icons.arrow_back_ios_new_rounded, color: navy, size: 20)),
      title: const Text('Chat with AI', style: TextStyle(color: navy, fontSize: 18, fontWeight: FontWeight.w800)),
      actions: [AnimatedBuilder(animation: _controller, builder: (_, _) => IconButton(
        tooltip: 'New conversation', onPressed: _controller.busy ? null : () {
          _controller.clear(); _input.clear();
        }, icon: const Icon(Icons.refresh_rounded, color: pink)))],
    ),
    body: SafeArea(child: AnimatedBuilder(animation: _controller, builder: (_, _) {
      final messages = _controller.messages;
      return Column(children: [
        Container(width: double.infinity, margin: const EdgeInsets.all(12),
          padding: const EdgeInsets.all(12), decoration: BoxDecoration(
            color: const Color(0xFFFFEDF6), borderRadius: BorderRadius.circular(12)),
          child: const Text('Powered by Gemini • Not medical advice. Messages are sent to Google and may be retained. Do not share identifying or medical records. Sending a message means you agree. For emergencies, seek immediate medical care.',
            style: TextStyle(color: navy, fontSize: 12))),
          Expanded(child: messages.isEmpty ? ListView(padding: const EdgeInsets.all(20), children: [
            const Icon(Icons.smart_toy_outlined, color: pink, size: 48),
            const SizedBox(height: 12),
            const Text('How can I help you today?', textAlign: TextAlign.center, style: TextStyle(color: navy, fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            for (final question in ['What foods should I avoid during pregnancy?', 'How can I prepare for a prenatal appointment?', 'How can a caregiver support a pregnant woman?'])
              Padding(padding: const EdgeInsets.only(bottom: 8), child: OutlinedButton(onPressed: _controller.busy ? null : () => _send(question), style: OutlinedButton.styleFrom(foregroundColor: pink, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12)), child: Text(question, textAlign: TextAlign.center))),
          ]) : ListView.builder(controller: _scroll, padding: const EdgeInsets.all(14),
            itemCount: messages.length + (_controller.busy ? 1 : 0), itemBuilder: (_, i) {
              if (i == messages.length) return const Padding(padding: EdgeInsets.all(12), child: Text('Gemini is thinking…', style: TextStyle(color: pink)));
              final message = messages[i];
              final mine = message['role'] == 'user';
              return Align(alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(12),
                  constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .82),
                  decoration: BoxDecoration(color: mine ? const Color(0xFFF9E5EF) : const Color(0xFFF1EDF8), borderRadius: BorderRadius.circular(14)),
                  child: SelectableText(message['text'] ?? '', style: const TextStyle(color: navy, fontSize: 14))));
            })),
          Padding(padding: const EdgeInsets.fromLTRB(12, 4, 12, 8), child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            Expanded(child: TextField(controller: _input, enabled: !_controller.busy, maxLength: 1500, minLines: 1, maxLines: 4,
              decoration: InputDecoration(hintText: 'Ask Gemini…', border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)), counterText: ''))),
            IconButton(tooltip: 'Send', onPressed: _controller.busy ? null : () => _send(), icon: const Icon(Icons.send_rounded, color: pink)),
          ])),
      ]);
    })),
  );
}
