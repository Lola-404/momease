import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// A small red dot when at least one incoming family chat message is unread.
/// Supabase RLS must allow the signed-in user to SELECT their chat messages.
class ChatUnreadDot extends StatelessWidget {
  const ChatUnreadDot({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;
    if (uid == null) return child;
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: client.from('family_chat_messages')
          .stream(primaryKey: ['message_id']),
      builder: (context, snapshot) {
        final unread = snapshot.data?.any((row) =>
            row['sender_user_id'] != uid && row['read_at'] == null) ?? false;
        return Stack(clipBehavior: Clip.none, children: [
          child,
          if (unread)
            const Positioned(
              right: -5, top: -4,
              child: DecoratedBox(
                decoration: BoxDecoration(color: Color(0xFFE53935), shape: BoxShape.circle),
                child: SizedBox(width: 9, height: 9),
              ),
            ),
        ]);
      },
    );
  }
}
