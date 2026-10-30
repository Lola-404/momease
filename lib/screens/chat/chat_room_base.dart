import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Shared, real Supabase chat for a verified mother–caregiver pair.
/// Run momease_family_chat.sql before using this widget.
class ChatRoomBase extends StatefulWidget {
  const ChatRoomBase({super.key, required this.forPregnantWoman});
  final bool forPregnantWoman;

  @override
  State<ChatRoomBase> createState() => _ChatRoomBaseState();
}

class _ChatRoomBaseState extends State<ChatRoomBase> {
  static const navy = Color(0xFF17214A);
  static const pink = Color(0xFFD91C78);
  static const muted = Color(0xFF8C8194);
  final _supabase = Supabase.instance.client;
  final _input = TextEditingController();
  final _scroll = ScrollController();
  int? _linkId;
  bool _loading = true;
  bool _sending = false;
  bool _showThread = false;
  String? _error;
  String _partnerName = 'MomEase Member';
  String? _partnerAvatarUrl;

  String get _partner => _partnerName;

  @override
  void initState() {
    super.initState();
    _loadRoom();
  }

  Future<void> _loadRoom() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final result = await _supabase.rpc('my_family_chat_link_id');
      final linkId = result is int ? result : int.tryParse('$result');
      String displayName = 'MomEase Member';
      String? avatarUrl;
      if (linkId != null) {
        // This RPC returns only the other member in the active, verified link.
        final dynamic profileResponse =
        await _supabase.rpc('my_family_chat_partner');
        if (profileResponse is List && profileResponse.isNotEmpty) {
          final profile = Map<String, dynamic>.from(profileResponse.first as Map);
          final name = profile['full_name']?.toString().trim() ?? '';
          if (name.isNotEmpty) displayName = name;
          final url = profile['avatar_url']?.toString().trim() ?? '';
          if (url.isNotEmpty) avatarUrl = url;
        }
      }
      if (!mounted) return;
      setState(() {
        _linkId = linkId;
        _partnerName = displayName;
        _partnerAvatarUrl = avatarUrl;
        _loading = false;
      });
      debugPrint('[ChatRoom] Room and partner profile loaded.');
    } catch (error) {
      debugPrint('[ChatRoom] Room/profile lookup failed: ${error.runtimeType}');
      if (!mounted) return;
      setState(() {
        _error = 'Unable to load your chat. Please retry.';
        _loading = false;
      });
    }
  }

  Future<void> _sendMessage() async {
    final text = _input.text.trim();
    final userId = _supabase.auth.currentUser?.id;
    if (text.isEmpty || _sending || _linkId == null || userId == null) return;
    setState(() => _sending = true);
    try {
      await _supabase.from('family_chat_messages').insert({
        'caregiver_link_id': _linkId,
        'sender_user_id': userId,
        'message_text': text,
      });
      if (!mounted) return;
      _input.clear();
      _scrollToEnd();
      debugPrint('[ChatRoom] Message saved.');
    } catch (error) {
      debugPrint('[ChatRoom] Message send failed: ${error.runtimeType}');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Message not sent. Please try again.')),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.animateTo(_scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 180), curve: Curves.easeOut);
    });
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  String _time(BuildContext context, dynamic raw) {
    final time = DateTime.tryParse(raw?.toString() ?? '')?.toLocal();
    return time == null ? '' : TimeOfDay.fromDateTime(time).format(context);
  }

  String _preview(List<Map<String, dynamic>> messages) {
    if (messages.isEmpty) return 'Start your first conversation';
    return (messages.last['message_text'] ?? '').toString();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFFBFE),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        centerTitle: true,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: pink, size: 20),
          onPressed: () {
            if (_showThread) {
              setState(() => _showThread = false);
            } else {
              Navigator.of(context).maybePop();
            }
          },
        ),
        title: Text(_showThread ? 'Chat with $_partner' : 'Messages',
            style: const TextStyle(color: navy, fontSize: 18, fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator(color: pink))
            : _error != null
            ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_error!, textAlign: TextAlign.center),
          TextButton(onPressed: _loadRoom, child: const Text('Retry')),
        ]))
            : _linkId == null
            ? const Center(child: Padding(
          padding: EdgeInsets.all(30),
          child: Text('Chat becomes available after email verification and an active caregiver link.',
              textAlign: TextAlign.center, style: TextStyle(color: muted)),
        ))
            : StreamBuilder<List<Map<String, dynamic>>>(
          stream: _supabase.from('family_chat_messages')
              .stream(primaryKey: ['message_id'])
              .eq('caregiver_link_id', _linkId!)
              .order('created_at', ascending: true),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Center(child: Padding(padding: EdgeInsets.all(24),
                  child: Text('Unable to load messages. Check your connection or database permissions.')));
            }
            if (!snapshot.hasData) return const Center(child: CircularProgressIndicator(color: pink));
            final messages = snapshot.data!;
            return _showThread ? _buildThread(messages) : _buildInbox(messages);
          },
        ),
      ),
    );
  }

  Widget _avatar({double size = 48}) {
    final url = _partnerAvatarUrl;
    final trimmed = _partnerName.trim();
    final initial = trimmed.isNotEmpty ? trimmed[0].toUpperCase() : '?';
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: [Color(0xFFFFDCEB), Color(0xFFE8DAFF)],
        ),
      ),
      child: Text(initial,
          style: TextStyle(color: pink, fontWeight: FontWeight.w800,
              fontSize: size * .42)),
    );
    if (url == null || !(Uri.tryParse(url)?.hasScheme ?? false)) {
      return fallback;
    }
    return ClipOval(
      child: Image.network(
        url,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => fallback,
      ),
    );
  }

  Widget _buildInbox(List<Map<String, dynamic>> messages) {
    final lastTime = messages.isNotEmpty ? _time(context, messages.last['created_at']) : '';
    return ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 20), children: [
      Material(color: const Color(0xFFF9F5FC), borderRadius: BorderRadius.circular(17),
        child: InkWell(borderRadius: BorderRadius.circular(17),
          onTap: () { setState(() => _showThread = true); _scrollToEnd(); },
          child: Padding(padding: const EdgeInsets.all(14), child: Row(children: [
            _avatar(size: 55),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_partner, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: navy, fontSize: 15, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(_preview(messages), maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: muted, fontSize: 12)),
            ])),
            if (lastTime.isNotEmpty) Text(lastTime, style: const TextStyle(color: muted, fontSize: 10)),
            const SizedBox(width: 5),
            const Icon(Icons.chevron_right_rounded, color: pink),
          ])),
        ),
      ),
    ]);
  }

  Widget _buildThread(List<Map<String, dynamic>> messages) {
    _scrollToEnd();
    return Column(children: [
      Container(
        margin: const EdgeInsets.fromLTRB(16, 6, 16, 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(17),
            border: Border.all(color: const Color(0xFFF4EAF3)),
            boxShadow: const [BoxShadow(color: Color(0x0AE4A6D1), blurRadius: 12)]),
        child: Row(children: [
          _avatar(), const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_partner, style: const TextStyle(color: navy, fontWeight: FontWeight.w800, fontSize: 13.5)),
            const SizedBox(height: 4),
            const Text('Private • MomEase Chat', style: TextStyle(color: muted, fontSize: 10)),
          ])),
          const Icon(Icons.lock_outline_rounded, color: pink, size: 17),
        ]),
      ),
      Expanded(child: messages.isEmpty
          ? const Center(child: Text('No messages yet. Say hello! ♥', style: TextStyle(color: muted)))
          : ListView.builder(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
        itemCount: messages.length,
        itemBuilder: (context, index) {
          final message = messages[index];
          final mine = message['sender_user_id'] == _supabase.auth.currentUser?.id;
          final text = (message['message_text'] ?? '').toString();
          final clock = _time(context, message['created_at']);
          return Padding(padding: const EdgeInsets.only(bottom: 13),
            child: Row(crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
              children: [
                if (!mine) ...[_avatar(size: 29), const SizedBox(width: 8)],
                Flexible(child: Container(
                  constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .74),
                  padding: const EdgeInsets.fromLTRB(13, 11, 13, 9),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: mine
                        ? const [Color(0xFFFCE5F0), Color(0xFFF6DAEC)]
                        : const [Color(0xFFF2E9F9), Color(0xFFECE0F5)]),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Align(alignment: Alignment.centerLeft,
                        child: Text(text, style: const TextStyle(color: navy, fontSize: 13.2, height: 1.35))),
                    const SizedBox(height: 7),
                    Text(clock, style: const TextStyle(fontSize: 9.5, color: muted)),
                  ]),
                )),
              ],
            ),
          );
        },
      )),
      Container(
        padding: const EdgeInsets.fromLTRB(14, 9, 14, 11),
        decoration: const BoxDecoration(color: Colors.white,
            border: Border(top: BorderSide(color: Color(0xFFF5EAF2)))),
        child: Row(children: [
          Expanded(child: TextField(
            controller: _input, maxLines: 4, minLines: 1, maxLength: 2000,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              hintText: 'Type a message...', hintStyle: const TextStyle(color: muted, fontSize: 12),
              counterText: '', filled: true, fillColor: const Color(0xFFFBF5FA),
              contentPadding: const EdgeInsets.symmetric(horizontal: 17, vertical: 12),
              enabledBorder: OutlineInputBorder(borderSide: const BorderSide(color: Color(0xFFF4E9F4)),
                  borderRadius: BorderRadius.circular(28)),
              focusedBorder: OutlineInputBorder(borderSide: const BorderSide(color: pink),
                  borderRadius: BorderRadius.circular(28)),
            ),
          )),
          const SizedBox(width: 8),
          Container(decoration: const BoxDecoration(color: Color(0xFFFCE2EE), shape: BoxShape.circle),
              child: IconButton(
                tooltip: 'Send message',
                onPressed: _sending ? null : _sendMessage,
                icon: _sending
                    ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: pink))
                    : const Icon(Icons.send_rounded, color: pink, size: 21),
              )),
        ]),
      ),
    ]);
  }
}
