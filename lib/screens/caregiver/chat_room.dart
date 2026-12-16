import 'package:material_ui/material_ui.dart';
import '../chat/chat_room_base.dart';

/// Husband / Family Member: Messages list and private conversation with mother.
class ChatRoom extends StatelessWidget {
  const ChatRoom({super.key});

  @override
  Widget build(BuildContext context) {
    return const ChatRoomBase(forPregnantWoman: false);
  }
}
