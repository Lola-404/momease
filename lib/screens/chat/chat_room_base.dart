import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

import '../../widgets/snackbar.dart';
import '../../widgets/confirmation_dialog.dart';
import 'chat_details_page.dart';
import 'ai_chat_screen.dart';
import 'chat_photo_viewer.dart';
import '../../models/education_model.dart';
import '../pregnant_woman/education_detail_screen.dart';

class ChatRoomBase extends StatefulWidget {
  const ChatRoomBase({super.key, required this.forPregnantWoman});
  final bool forPregnantWoman;

  @override
  State<ChatRoomBase> createState() => _ChatRoomBaseState();
}

class _ChatPartner {
  const _ChatPartner(this.id, this.name, [this.avatar]);
  final int id;
  final String name;
  final String? avatar;
}

class _ChatRoomBaseState extends State<ChatRoomBase> {
  static const navy = Color(0xFF17214A);
  static const pink = Color(0xFFD678A5);
  static const myBubble = Color(0xFFF9E5EF);
  static const theirBubble = Color(0xFFEEE5F8);
  static const muted = Color(0xFF8C8194);
  static const bucket = 'family-chat-media';
  static const backgrounds = <Color>[
    Color(0xFFFFFBFE),
    Color(0xFFFFF0F6),
    Color(0xFFF4EEFF),
    Color(0xFFF1FAF8),
    Color(0xFFFFF8E9),
  ];

  final db = Supabase.instance.client;
  final input = TextEditingController();
  final scroll = ScrollController();
  bool showJumpToLatest = false;
  int? scrollRoomId;
  int previousMessageCount = 0;
  bool initialScrollPending = false;
  final recorder = AudioRecorder();
  final player = AudioPlayer();
  final draftPlayer = AudioPlayer();
  final picker = ImagePicker();
  final Map<String, ({String url, DateTime expires})> urlCache = {};
  final Map<int, Stream<List<Map<String, dynamic>>>> streams = {};

  StreamSubscription<void>? completeSub;
  StreamSubscription<Duration>? positionSub;
  StreamSubscription<Duration>? durationSub;
  Timer? recordingTimer;
  Timer? presenceTimer;
  bool partnerOnline = false;
  final Map<int, String> nicknames = {};
  Map<String, dynamic>? replyingTo;
  int? highlightedMessageId;
  int? pendingJumpId;
  final Map<int, GlobalKey> messageKeys = {};
  List<Map<String, dynamic>> visibleRows = [];
  Timer? highlightTimer;
  int? lastReadMessageId;
  bool readRequestInFlight = false;
  final Set<int> deletingMessageIds = <int>{};
  final Set<int> locallyDeletedMessageIds = <int>{};

  final Map<int, DateTime> roomLastActivity = {};
  List<_ChatPartner> partners = [];
  _ChatPartner? selected;
  bool loading = true;
  bool sending = false;
  bool recording = false;
  bool startingRecording = false;
  bool cancelRecording = false;
  bool lockedRecording = false;
  bool finishingRecording = false;
  bool pausedRecording = false;
  bool draftPlaying = false;
  double voiceSwipeDx = 0;
  double voiceSwipeDy = 0;
  int? voicePointerId;
  Offset? voicePointerOrigin;
  bool voiceLongPressActive = false;
  String? voiceDraftPath;
  int voiceDraftSeconds = 0;
  int elapsedBeforePause = 0;
  DateTime? resumedAt;
  bool playing = false;
  String? loadError;
  String? playingPath;
  DateTime? recordStart;
  int recordingSeconds = 0;
  int backgroundIndex = 0;
  Duration audioPosition = Duration.zero;
  Duration audioDuration = Duration.zero;

  @override
  void initState() {
    super.initState();
    loadRooms();
    draftPlayer.onPlayerComplete.listen((_) {
      if (mounted) setState(() => draftPlaying = false);
    });
    scroll.addListener(onChatScroll);
    completeSub = player.onPlayerComplete.listen((_) {
      if (mounted) {
        setState(() {
          playing = false;
          playingPath = null;
          audioPosition = Duration.zero;
        });
      }
    });
    positionSub = player.onPositionChanged.listen((value) {
      if (mounted) setState(() => audioPosition = value);
    });
    durationSub = player.onDurationChanged.listen((value) {
      if (mounted) setState(() => audioDuration = value);
    });
  }

  int? parseId(dynamic value) => int.tryParse('${value ?? ''}');
  Map<String, dynamic>? firstRow(dynamic value) {
    if (value is Map) return Map<String, dynamic>.from(value);
    if (value is List && value.isNotEmpty && value.first is Map) {
      return Map<String, dynamic>.from(value.first as Map);
    }
    return null;
  }

  String durationLabel(Duration value) =>
      '${value.inMinutes}:${value.inSeconds.remainder(60).toString().padLeft(2, '0')}';

  String timeLabel(dynamic value) {
    final date = DateTime.tryParse('${value ?? ''}')?.toLocal();
    if (date == null) return '';
    return '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  String dateLabel(dynamic value) {
    final date = DateTime.tryParse('${value ?? ''}')?.toLocal();
    if (date == null) return '';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    if (day == today) return 'Today';
    if (day == today.subtract(const Duration(days: 1))) return 'Yesterday';
    return '${date.day}/${date.month}/${date.year}';
  }

  void failure(String message) {
    if (mounted) MomEaseSnackBar.showError(context, message: message);
  }

  void info(String message) {
    if (mounted) MomEaseSnackBar.showInfo(context, message: message);
  }

  Stream<List<Map<String, dynamic>>> messages(int id) => streams.putIfAbsent(
    id,
    () => db
        .from('family_chat_messages')
        .stream(primaryKey: ['message_id'])
        .eq('caregiver_link_id', id)
        .order('created_at', ascending: true),
  );

  Future<void> refreshPresence(int roomId) async {
    if (selected?.id != roomId || !mounted) return;
    try {
      await db.rpc('chat_heartbeat', params: {'p_link_id': roomId});
      final online = await db.rpc(
        'chat_partner_online',
        params: {'p_link_id': roomId},
      );
      if (mounted && selected?.id == roomId) {
        final value = online == true;
        if (partnerOnline != value) setState(() => partnerOnline = value);
      }
    } catch (e) {
      debugPrint('Chat presence: $e');
      if (mounted && partnerOnline) setState(() => partnerOnline = false);
    }
  }

  void startPresence(int roomId) {
    presenceTimer?.cancel();
    partnerOnline = false;
    refreshPresence(roomId);
    presenceTimer = Timer.periodic(const Duration(seconds: 12), (_) {
      refreshPresence(roomId);
    });
  }

  Future<void> markIncomingRead(
    int roomId,
    List<Map<String, dynamic>> rows,
  ) async {
    if (!mounted || selected?.id != roomId || readRequestInFlight) return;
    final uid = db.auth.currentUser?.id;
    if (uid == null) return;
    int? newest;
    for (final row in rows) {
      if (row['sender_user_id'] != uid) {
        final id = parseId(row['message_id']);
        if (id != null && (newest == null || id > newest)) newest = id;
      }
    }
    if (newest == null || newest <= (lastReadMessageId ?? 0)) return;
    readRequestInFlight = true;
    try {
      await db.rpc('chat_mark_read', params: {'p_link_id': roomId});
      lastReadMessageId = newest;
    } catch (e) {
      debugPrint('Chat read receipt: $e');
    } finally {
      readRequestInFlight = false;
    }
  }

  String displayName(_ChatPartner partner) {
    final nickname = nicknames[partner.id]?.trim() ?? '';
    return nickname.isEmpty ? partner.name : nickname;
  }

  Future<void> loadNickname(int linkId) async {
    final uid = db.auth.currentUser?.id;
    if (uid == null) return;
    try {
      final row = await db
          .from('family_chat_nicknames')
          .select('nickname')
          .eq('owner_user_id', uid)
          .eq('caregiver_link_id', linkId)
          .maybeSingle();
      if (!mounted) return;
      setState(() {
        final name = (row?['nickname'] ?? '').toString().trim();
        if (name.isEmpty) {
          nicknames.remove(linkId);
        } else {
          nicknames[linkId] = name;
        }
      });
    } catch (e) {
      debugPrint('[ChatRoom] Nickname lookup failed: $e');
    }
  }

  Future<void> saveNickname(int linkId, String? nickname) async {
    final uid = db.auth.currentUser?.id;
    if (uid == null) throw StateError('Please sign in again.');
    final name = (nickname ?? '').trim();
    if (name.isEmpty) {
      await db
          .from('family_chat_nicknames')
          .delete()
          .eq('owner_user_id', uid)
          .eq('caregiver_link_id', linkId);
    } else {
      await db.from('family_chat_nicknames').upsert({
        'owner_user_id': uid,
        'caregiver_link_id': linkId,
        'nickname': name,
      }, onConflict: 'owner_user_id,caregiver_link_id');
    }
    if (!mounted) return;
    setState(() {
      if (name.isEmpty) {
        nicknames.remove(linkId);
      } else {
        nicknames[linkId] = name;
      }
    });
  }

  void startReply(Map<String, dynamic> row) {
    if (!mounted) return;
    setState(() => replyingTo = row);
  }

  // Message actions are deliberately restricted to the current room.
  // Users can reply to any message, but can only delete messages they sent.
  Future<void> showMessageActions(Map<String, dynamic> row) async {
    final messageId = parseId(row['message_id']);
    final roomId = parseId(row['caregiver_link_id']);
    final userId = db.auth.currentUser?.id;
    if (!mounted || messageId == null || roomId == null ||
        selected?.id != roomId || userId == null) {
      return;
    }

    final isMine = row['sender_user_id'] == userId;
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(
              leading: const Icon(Icons.reply_rounded, color: navy),
              title: const Text('Reply', style: TextStyle(color: navy)),
              onTap: () => Navigator.pop(sheetContext, 'reply'),
            ),
            if (isMine)
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded,
                    color: Color(0xFFC53B4D)),
                title: const Text('Delete message',
                    style: TextStyle(color: Color(0xFFC53B4D))),
                onTap: () => Navigator.pop(sheetContext, 'delete'),
              ),
          ]),
        ),
      ),
    );

    if (!mounted || selected?.id != roomId ||
        db.auth.currentUser?.id != userId) {
      return;
    }
    if (action == 'reply') {
      startReply(row);
    } else if (action == 'delete' && isMine) {
      await deleteOwnMessage(row);
    }
  }

  Future<void> deleteOwnMessage(Map<String, dynamic> row) async {
    final messageId = parseId(row['message_id']);
    final roomId = parseId(row['caregiver_link_id']);
    final userId = db.auth.currentUser?.id;
    if (!mounted || messageId == null || roomId == null ||
        selected?.id != roomId || userId == null ||
        row['sender_user_id'] != userId ||
        deletingMessageIds.contains(messageId)) {
      return;
    }

    final confirmed = await MomEaseConfirmationDialog.show(
      context,
      title: 'Delete message?',
      message: 'This message will be deleted for everyone in this chat. '
          'This action cannot be undone.',
      confirmText: 'Delete',
      cancelText: 'Cancel',
      isDestructive: true,
    );
    if (!confirmed || !mounted || selected?.id != roomId ||
        db.auth.currentUser?.id != userId) {
      return;
    }

    deletingMessageIds.add(messageId);
    bool deleted = false;
    try {
      // A DELETE returning no rows does not necessarily mean that the row
      // still exists. Verify the database state before reporting failure.
      final returned = await db
          .from('family_chat_messages')
          .delete()
          .eq('message_id', messageId)
          .eq('caregiver_link_id', roomId)
          .eq('sender_user_id', userId)
          .select('message_id');

      if (returned.isNotEmpty) {
        deleted = true;
      } else {
        final remaining = await db
            .from('family_chat_messages')
            .select('message_id')
            .eq('message_id', messageId)
            .eq('caregiver_link_id', roomId)
            .eq('sender_user_id', userId)
            .maybeSingle();
        deleted = remaining == null;
      }
    } on PostgrestException catch (error) {
      debugPrint('[ChatRoom.Delete] Database error code=${error.code}');
      // A server-side DELETE can commit even if its response fails.
      // Verify whether the message remains before displaying an error.
      try {
        final remaining = await db
            .from('family_chat_messages')
            .select('message_id')
            .eq('message_id', messageId)
            .eq('caregiver_link_id', roomId)
            .eq('sender_user_id', userId)
            .maybeSingle();
        deleted = remaining == null;
      } catch (verifyError) {
        debugPrint('[ChatRoom.Delete] Verification error: ${verifyError.runtimeType}');
      }
    } catch (error) {
      debugPrint('[ChatRoom.Delete] Request error: ${error.runtimeType}');
      try {
        final remaining = await db
            .from('family_chat_messages')
            .select('message_id')
            .eq('message_id', messageId)
            .eq('caregiver_link_id', roomId)
            .eq('sender_user_id', userId)
            .maybeSingle();
        deleted = remaining == null;
      } catch (verifyError) {
        debugPrint('[ChatRoom.Delete] Verification error: ${verifyError.runtimeType}');
      }
    } finally {
      deletingMessageIds.remove(messageId);
    }

    if (!mounted || selected?.id != roomId) return;
    if (!deleted) {
      failure('Could not delete message. Please try again.');
      return;
    }

    // Keep UI-only cleanup separate from the database request: a player
    // failure must never turn a successful deletion into an error message.
    setState(() {
      locallyDeletedMessageIds.add(messageId);
      if (parseId(replyingTo?['message_id']) == messageId) {
        replyingTo = null;
      }
    });
    final mediaPath = (row['media_path'] ?? '').toString();
    if (mediaPath.isNotEmpty && playingPath == mediaPath) {
      try {
        await player.stop();
        if (mounted) {
          setState(() {
            playing = false;
            playingPath = null;
            audioPosition = Duration.zero;
          });
        }
      } catch (error) {
        debugPrint('[ChatRoom.Delete] Player cleanup error: ${error.runtimeType}');
      }
    }
    debugPrint('[ChatRoom.Delete] Message deletion confirmed.');
    if (mounted) {
      MomEaseSnackBar.showSuccess(context, message: 'Message deleted.');
    }
    // Realtime synchronizes the deletion to the other participant.
    // Media files remain untouched; Storage cleanup needs separate policies.
  }

  String quotedSummary(Map<String, dynamic>? row) {
    if (row == null) return 'Original message unavailable';
    final shared = _learnPostPattern.firstMatch('${row['message_text'] ?? ''}');
    if (shared != null) return 'MomEase Learn: ${shared.group(1)}';
    switch ('${row['message_type'] ?? 'text'}') {
      case 'image': return '📷 Photo';
      case 'video': return '🎥 Video';
      case 'audio': return '🎤 Voice message';
      default: return '${row['message_text'] ?? ''}';
    }
  }

  void jumpToMessage(int id) {
    if (!mounted || selected == null) return;
    final index = visibleRows.indexWhere((r) => parseId(r['message_id']) == id);
    if (index < 0) {
      info('Original message unavailable.');
      return;
    }
    pendingJumpId = id;
    setState(() => highlightedMessageId = id);
    _attemptMessageJump(id, index, 0);
    highlightTimer?.cancel();
    highlightTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && highlightedMessageId == id) {
        setState(() => highlightedMessageId = null);
      }
    });
  }

  void _attemptMessageJump(int id, int index, int attempt) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || selected == null || !scroll.hasClients || pendingJumpId != id) return;
      final ctx = messageKeys[id]?.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(ctx,
          duration: const Duration(milliseconds: 320),
          alignment: 0.4, curve: Curves.easeInOut);
        pendingJumpId = null;
        return;
      }
      if (attempt >= 8) {
        pendingJumpId = null;
        info('Could not locate the message.');
        return;
      }
      final reversedIndex = visibleRows.length - 1 - index;
      final guess = (reversedIndex * 105.0).clamp(0.0, scroll.position.maxScrollExtent);
      scroll.jumpTo(guess);
      _attemptMessageJump(id, index, attempt + 1);
    });
  }

  Future<void> openDetails(_ChatPartner partner) async {
    if (selected?.id != partner.id) return;
    final target = await Navigator.of(context).push<int>(
      MaterialPageRoute<int>(
        builder: (_) => ChatDetailsPage(
          linkId: partner.id,
          realName: partner.name,
          nickname: nicknames[partner.id],
          avatarUrl: partner.avatar,
          roleLabel: widget.forPregnantWoman ? 'Caregiver' : 'Mother',
          messageStream: messages(partner.id),
          signedMediaUrl: signedUrl,
          onSaveNickname: (name) => saveNickname(partner.id, name),
          currentUserId: db.auth.currentUser?.id,
        ),
      ),
    );
    if (mounted && selected?.id == partner.id && target != null) jumpToMessage(target);
  }

  Future<void> loadRooms() async {
    if (!mounted) return;
    setState(() {
      loading = true;
      loadError = null;
    });
    try {
      final rooms = <_ChatPartner>[];
      if (widget.forPregnantWoman) {
        final response = await db.rpc('get_my_family_chat_links');
        final ids = <int>{};
        if (response is List) {
          for (final item in response) {
            if (item is! Map) continue;
            final row = Map<String, dynamic>.from(item);
            final id = parseId(row['caregiver_link_id']);
            if (id == null || !ids.add(id)) continue;
            final name = '${row['caregiver_name'] ?? ''}'.trim();
            rooms.add(_ChatPartner(id, name.isEmpty ? 'Caregiver' : name));
          }
        }
      } else {
        final id = parseId(await db.rpc('my_family_chat_link_id'));
        if (id != null) {
          String name = 'MomEase Member';
          String? avatar;
          try {
            final row = firstRow(await db.rpc('my_family_chat_partner'));
            final fullName = '${row?['full_name'] ?? ''}'.trim();
            if (fullName.isNotEmpty) name = fullName;
            avatar = row?['avatar_url']?.toString();
          } catch (e) {
            debugPrint('Chat partner profile: $e');
          }
          rooms.add(_ChatPartner(id, name, avatar));
        }
      }
      // Load last activity before rendering the list, avoiding stale initial order.
      final lastDates = await Future.wait(rooms.map((room) async {
        try {
          final recent = await db.from('family_chat_messages')
              .select('created_at')
              .eq('caregiver_link_id', room.id)
              .order('created_at', ascending: false)
              .limit(1);
          if (recent.isNotEmpty) {
            return MapEntry<int, DateTime?>(room.id,
                DateTime.tryParse('${recent.first['created_at']}'));
          }
        } catch (e) {
          debugPrint('Chat last activity lookup: $e');
        }
        return MapEntry<int, DateTime?>(room.id, null);
      }));
      if (!mounted) return;
      for (final entry in lastDates) {
        if (entry.value != null) roomLastActivity[entry.key] = entry.value!;
      }
      _ChatPartner? restored;
      for (final room in rooms) {
        if (room.id == selected?.id) restored = room;
      }
      setState(() {
        partners = rooms;
        selected = restored;
        loading = false;
      });
    } catch (e) {
      debugPrint('Load chat rooms: $e');
      if (mounted) {
        setState(() {
          loading = false;
          loadError = 'Unable to load chats.';
        });
      }
    }
  }

  Future<void> openRoom(_ChatPartner partner) async {
    lastReadMessageId = null;
    input.clear();
    replyingTo = null;
    visibleRows = [];
    locallyDeletedMessageIds.clear();
    messageKeys.clear();
    await player.stop();
    if (!mounted) return;
    setState(() {
      selected = partner;
      scrollRoomId = partner.id;
      previousMessageCount = 0;
      initialScrollPending = true;
      showJumpToLatest = false;
      backgroundIndex = 0;
      playing = false;
      playingPath = null;
      audioPosition = Duration.zero;
    });
    startPresence(partner.id);
    loadNickname(partner.id);
    final prefs = await SharedPreferences.getInstance();
    if (!mounted || selected?.id != partner.id) return;
    setState(
      () => backgroundIndex = (prefs.getInt('chat_bg_${partner.id}') ?? 0)
          .clamp(0, backgrounds.length - 1),
    );
  }

  Future<void> back() async {
    presenceTimer?.cancel();
    if (recording || startingRecording) await finishRecording(send: false);
    if (!mounted) return;
    if (selected == null) {
      Navigator.of(context).maybePop();
      return;
    }
    input.clear();
    await player.stop();
    if (mounted) {
      setState(() {
        selected = null;
        scrollRoomId = null;
        previousMessageCount = 0;
        initialScrollPending = false;
        showJumpToLatest = false;
        playing = false;
        playingPath = null;
      });
    }
  }

  bool get nearLatest {
    if (!scroll.hasClients) return true;
    final position = scroll.position;
    return position.pixels < 110;
  }

  void onChatScroll() {
    if (!mounted || selected == null || !scroll.hasClients) return;
    final shouldShow = !nearLatest;
    if (showJumpToLatest != shouldShow) {
      setState(() => showJumpToLatest = shouldShow);
    }
  }

  void jumpToLatest({bool animate = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !scroll.hasClients || selected == null) return;
      const bottom = 0.0;
      if (animate) {
        scroll.animateTo(
          bottom,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
        );
      } else {
        scroll.jumpTo(bottom);
      }
      if (showJumpToLatest) setState(() => showJumpToLatest = false);
    });
  }

  void handleMessageListUpdate(int roomId, int count, bool wasNearLatest) {
    if (selected?.id != roomId) return;
    if (scrollRoomId != roomId) {
      scrollRoomId = roomId;
      previousMessageCount = 0;
      initialScrollPending = true;
    }
    final initial = initialScrollPending;
    final newMessages = count > previousMessageCount;
    // Determine whether the user is reading history BEFORE the new rows lay out.
    final follow = wasNearLatest;
    previousMessageCount = count;
    if (initial) {
      initialScrollPending = false;
      // Two layout frames ensure that the ListView has measured its children.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && selected?.id == roomId) jumpToLatest(animate: false);
        });
      });
    } else if (newMessages && follow) {
      jumpToLatest();
    }
  }

  void scrollBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !scroll.hasClients) return;
      scroll.animateTo(
        0.0,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> sendText() async {
    final text = input.text.trim();
    final partner = selected;
    final uid = db.auth.currentUser?.id;
    if (text.isEmpty || partner == null || uid == null || sending || recording) {
      return;
    }
    setState(() => sending = true);
    try {
      await db.from('family_chat_messages').insert({
        'caregiver_link_id': partner.id,
        'sender_user_id': uid,
        'message_text': text,
        'message_type': 'text',
        'reply_to_message_id': replyingTo?['message_id'],
      });
      if (mounted && selected?.id == partner.id && input.text.trim() == text) {
        input.clear();
      }
      if (mounted) setState(() => replyingTo = null);
      scrollBottom();
    } catch (e) {
      debugPrint('Send text: $e');
      failure('Message not sent. Please try again.');
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<void> showAttachmentOptions() async {
    if (selected == null || sending || recording || startingRecording) return;
    await showModalBottomSheet<void>(
      context: context, backgroundColor: Colors.white, showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheetContext) => SafeArea(child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Add Attachment', style: TextStyle(
            color: navy, fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            _attachmentAction(sheetContext, Icons.photo_library_outlined,
              'Album', pickAndSendAlbumMedia),
            _attachmentAction(sheetContext, Icons.camera_alt_outlined,
              'Camera', () => pickAndSendImage(ImageSource.camera)),
            _attachmentAction(sheetContext, Icons.videocam_outlined,
              'Video', pickAndSendVideo),
          ]),
        ]),
      )),
    );
  }

  Widget _attachmentAction(BuildContext sheetContext, IconData icon,
      String label, Future<void> Function() action) => InkWell(
    borderRadius: BorderRadius.circular(16),
    onTap: () { Navigator.pop(sheetContext); action(); },
    child: Padding(padding: const EdgeInsets.all(12), child: Column(children: [
      Container(width: 56, height: 56,
        decoration: BoxDecoration(color: const Color(0xFFFBE7F1),
          borderRadius: BorderRadius.circular(17)),
        child: Icon(icon, color: pink, size: 27)),
      const SizedBox(height: 8),
      Text(label, style: const TextStyle(color: navy, fontSize: 13)),
    ])),
  );

  // Album supports both existing photos and videos; Camera/Video stay unchanged.
  Future<void> pickAndSendAlbumMedia() async {
    final partner = selected;
    if (partner == null || sending || recording || startingRecording) return;
    try {
      final picked = await picker.pickMedia();
      if (picked == null || !mounted || selected?.id != partner.id) return;

      final name = picked.name.toLowerCase();
      final extension = name.contains('.') ? name.split('.').last : '';
      final file = File(picked.path);
      final isVideo = extension == 'mp4' || extension == 'mov';
      final isImage = extension == 'jpg' || extension == 'jpeg' ||
          extension == 'png' || extension == 'webp';

      if (!isVideo && !isImage) {
        failure('Unsupported media format. Choose JPG, PNG, WebP, MP4 or MOV.');
        return;
      }
      final bytes = await file.length();
      if (!mounted || selected?.id != partner.id) return;
      if (bytes > 45 * 1024 * 1024) {
        failure('Media must be smaller than 45 MB.');
        return;
      }
      if (isVideo) {
        final confirmed = await Navigator.of(context).push<bool>(
          MaterialPageRoute<bool>(
            builder: (_) => _ChatVideoPreview(file: file),
          ),
        );
        if (confirmed != true || !mounted || selected?.id != partner.id) return;
        await uploadMedia(file, 'video', extension, partner);
      } else {
        await uploadMedia(file, 'image',
          extension == 'jpeg' ? 'jpg' : extension, partner);
      }
    } catch (e) {
      debugPrint('Album media selection/send failed: $e');
      failure('Unable to select or send media from album.');
    }
  }

  Future<void> pickAndSendImage(ImageSource source) async {
    final partner = selected;
    if (partner == null || sending) return;
    try {
      final picked = await picker.pickImage(source: source,
        imageQuality: 78, maxWidth: 1600);
      if (picked == null || !mounted || selected?.id != partner.id) return;
      await uploadMedia(File(picked.path), 'image', 'jpg', partner);
    } catch (e) {
      debugPrint('Pick image: $e');
      failure('Unable to take or select a photo.');
    }
  }

  Future<void> pickAndSendVideo() async {
    final partner = selected;
    if (partner == null || sending) return;
    try {
      final picked = await picker.pickVideo(source: ImageSource.camera,
        maxDuration: const Duration(seconds: 60));
      if (picked == null || !mounted || selected?.id != partner.id) return;
      final file = File(picked.path);
      if (await file.length() > 45 * 1024 * 1024) {
        failure('Video must be smaller than 45 MB.');
        return;
      }
      final confirmed = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(builder: (_) => _ChatVideoPreview(file: file)));
      if (confirmed != true || !mounted || selected?.id != partner.id) return;
      final ext = picked.path.toLowerCase().endsWith('.mov') ? 'mov' : 'mp4';
      await uploadMedia(file, 'video', ext, partner);
    } catch (e) {
      debugPrint('Record video: $e');
      failure('Unable to record or send video.');
    }
  }

  Future<void> uploadMedia(
    File file,
    String type,
    String extension,
    _ChatPartner partner, {
    int? duration,
    VoidCallback? onSuccess,
  }) async {
    final uid = db.auth.currentUser?.id;
    if (uid == null || sending || !mounted) return;
    setState(() => sending = true);
    final path =
        '${partner.id}/$uid/${DateTime.now().microsecondsSinceEpoch}.$extension';
    // Temporary diagnostics: verify the path against Storage RLS.
    // Never print the full auth UUID or access token in logs.
    debugPrint('CHAT DEBUG linkId: ${partner.id}');
    debugPrint(
      'CHAT DEBUG upload path: '
      '${partner.id}/<current-user-uid>/${path.split('/').last}',
    );
    debugPrint('CHAT DEBUG signed in: ${db.auth.currentUser != null}');
    debugPrint(
      'CHAT DEBUG auth UID matches path folder: '
      '${path.split('/')[1] == uid}',
    );
    // Check chat authorization using the current app session before upload.
    // Do not log auth tokens, full user IDs, or private message contents.
    debugPrint('CHAT DEBUG checking chat access for linkId: ${partner.id}');
    try {
      final allowed = await db.rpc(
        'can_access_family_chat',
        params: {'p_link_id': partner.id},
      );
      debugPrint('CHAT DEBUG can_access_family_chat: $allowed');
      if (allowed != true) {
        debugPrint('CHAT DEBUG access denied; skipping Storage upload');
        failure('Chat access is not authorized. Please refresh your chats.');
        if (mounted) setState(() => sending = false);
        return;
      }
    } catch (e) {
      debugPrint('CHAT DEBUG can_access_family_chat ERROR: $e');
      failure('Unable to verify chat access. Please try again.');
      if (mounted) setState(() => sending = false);
      return;
    }
    if (!mounted || selected?.id != partner.id) {
      debugPrint('CHAT DEBUG chat changed before upload; cancelling');
      if (mounted) setState(() => sending = false);
      return;
    }
    bool uploaded = false;
    try {
      await db.storage
          .from(bucket)
          .upload(
            path,
            file,
            fileOptions: FileOptions(
              contentType: type == 'image' ? (extension == 'png' ? 'image/png'
                  : extension == 'webp' ? 'image/webp' : 'image/jpeg')
                : type == 'video' ? (extension == 'mov' ? 'video/quicktime' : 'video/mp4')
                : 'audio/mp4',
            ),
          );
      uploaded = true;
      debugPrint(
        'CHAT DEBUG Storage upload succeeded for linkId: ${partner.id}',
      );
      await db.from('family_chat_messages').insert({
        'caregiver_link_id': partner.id,
        'sender_user_id': uid,
        'message_text': '',
        'message_type': type,
        'media_path': path,
        'media_duration_seconds': duration,
        'reply_to_message_id': replyingTo?['message_id'],
      });
      debugPrint('CHAT DEBUG message row inserted for linkId: ${partner.id}');
      onSuccess?.call();
      if (mounted) setState(() => replyingTo = null);
      scrollBottom();
    } catch (e) {
      debugPrint('CHAT MEDIA ERROR type=$type stage=${uploaded ? 'database insert' : 'storage upload'}');
      debugPrint('CHAT MEDIA ERROR class=${e.runtimeType} details=$e');
      if (e is StorageException) {
        debugPrint('CHAT MEDIA STORAGE status=${e.statusCode} code=${e.error}');
      }
      if (e is PostgrestException) {
        debugPrint('CHAT MEDIA DATABASE code=${e.code} message=${e.message}');
      }
      if (uploaded) {
        try {
          await db.storage.from(bucket).remove([path]);
        } catch (cleanupError) {
          debugPrint('Media cleanup: $cleanupError');
        }
      }
      failure(
        type == 'image'
            ? 'Photo could not be sent. Please retry.'
            : type == 'video' ? 'Video could not be sent. Please retry.'
            : 'Voice message could not be sent. Please retry.',
      );
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<String> signedUrl(String path) async {
    final cached = urlCache[path];
    if (cached != null && DateTime.now().isBefore(cached.expires)) {
      return cached.url;
    }
    final url = await db.storage.from(bucket).createSignedUrl(path, 3600);
    urlCache[path] = (
      url: url,
      expires: DateTime.now().add(const Duration(minutes: 55)),
    );
    return url;
  }

  Future<void> callPartner(_ChatPartner partner) async {
    try {
      debugPrint('[ChatRoom] Phone lookup link=${partner.id}');
      final result = await db.rpc(
        'get_family_chat_partner_phone',
        params: {'p_link_id': partner.id},
      );
      final number = (result?.toString() ?? '').trim();
      if (number.isEmpty) {
        info('Phone number is not available.');
        return;
      }
      // Only digits and telephone dialing symbols; never log private numbers.
      final dialable = number.replaceAll(RegExp(r'[\s()\-]'), '');
      if (!RegExp(r'^\+?[0-9*#]{5,20}$').hasMatch(dialable)) {
        info('The saved phone number is not valid.');
        return;
      }
      final uri = Uri(scheme: 'tel', path: dialable);
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        failure('Unable to open the phone dialer.');
      }
    } catch (e) {
      debugPrint('[ChatRoom] Phone call failed: ${e.runtimeType}: $e');
      failure('Unable to retrieve the phone number.');
    }
  }

  Future<void> startRecording() async {
    if (selected == null || sending || recording || startingRecording) return;
    setState(() {
      startingRecording = true;
      cancelRecording = false;
      lockedRecording = false;
      voiceSwipeDx = 0;
      voiceSwipeDy = 0;
      recordingSeconds = 0;
      pausedRecording = false;
      elapsedBeforePause = 0;
      resumedAt = null;
    });
    if (voiceDraftPath != null) await discardVoiceDraft();
    try {
      if (!await recorder.hasPermission()) {
        failure('Please allow microphone access.');
        return;
      }
      if (!mounted || cancelRecording) return;
      final path =
          '${Directory.systemTemp.path}/momease_${DateTime.now().microsecondsSinceEpoch}.m4a';
      await recorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc),
        path: path,
      );
      recordStart = DateTime.now();
      resumedAt = recordStart;
      if (!mounted || cancelRecording) {
        final discarded = await recorder.stop();
        if (discarded != null) await deleteTemp(File(discarded));
        return;
      }
      setState(() => recording = true);
      recordingTimer?.cancel();
      recordingTimer = Timer.periodic(const Duration(milliseconds: 250), (_) {
        if (mounted && recordStart != null) {
          setState(
            () => recordingSeconds = elapsedBeforePause +
                (pausedRecording || resumedAt == null ? 0 : DateTime.now().difference(resumedAt!).inSeconds),
          );
        }
      });
    } catch (e) {
      debugPrint('Start recording: $e');
      failure('Unable to record audio.');
    } finally {
      if (mounted) setState(() => startingRecording = false);
    }
  }

  Future<void> finishRecording({required bool send}) async {
    if (finishingRecording || (!recording && !startingRecording)) return;
    finishingRecording = true;
    if (!send) cancelRecording = true;
    try {
      // A long-press may be released before microphone initialization completes.
      if (startingRecording && !recording) {
        for (var i = 0; i < 60 && startingRecording; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
      }
      if (!recording) return;
      final partner = selected;
      recordingTimer?.cancel();
      final seconds = recordingSeconds;
      final path = await recorder.stop();
      if (mounted) {
        setState(() {
          recording = false;
          lockedRecording = false;
          recordingSeconds = 0;
          pausedRecording = false;
        });
      }
      if (path == null) return;
      final file = File(path);
      try {
        if (!send ||
            cancelRecording ||
            partner == null ||
            !mounted ||
            selected?.id != partner.id) {
          return;
        }
        if (seconds < 1) {
          info('Hold to record for at least one second.');
          return;
        }
        debugPrint('[ChatRoom] Sending recorded audio duration=$seconds');
        await uploadMedia(file, 'audio', 'm4a', partner, duration: seconds);
      } finally {
        await deleteTemp(file);
      }
    } catch (e) {
      debugPrint('[ChatRoom] Finish recording failed: $e');
      failure('Unable to send voice message.');
    } finally {
      recordStart = null;
      cancelRecording = false;
      finishingRecording = false;
      if (mounted) {
        setState(() {
          recording = false;
          startingRecording = false;
          lockedRecording = false;
          recordingSeconds = 0;
        });
      }
    }
  }

  Future<void> pauseOrResumeVoice() async {
    if (!recording || !lockedRecording || finishingRecording) return;
    try {
      if (pausedRecording) {
        await recorder.resume();
        resumedAt = DateTime.now();
        if (mounted) setState(() => pausedRecording = false);
      } else {
        await recorder.pause();
        elapsedBeforePause = recordingSeconds;
        resumedAt = null;
        if (mounted) setState(() => pausedRecording = true);
      }
    } catch (e) {
      debugPrint('Pause/resume recording: $e');
      failure('Unable to pause or resume recording.');
    }
  }

  Future<void> makeVoiceDraft() async {
    if (!recording || !lockedRecording || finishingRecording) return;
    finishingRecording = true;
    try {
      recordingTimer?.cancel();
      final seconds = recordingSeconds;
      final path = await recorder.stop();
      if (!mounted) return;
      setState(() {
        recording = false;
        lockedRecording = false;
        pausedRecording = false;
        voiceDraftPath = path;
        voiceDraftSeconds = seconds;
        recordingSeconds = 0;
      });
    } catch (e) {
      debugPrint('Create voice draft: $e');
      failure('Unable to prepare voice preview.');
    } finally {
      finishingRecording = false;
    }
  }

  Future<void> discardVoiceDraft() async {
    final path = voiceDraftPath;
    await draftPlayer.stop();
    if (mounted) {
      setState(() {
      voiceDraftPath = null;
      voiceDraftSeconds = 0;
      draftPlaying = false;
    });
    }
    if (path != null) await deleteTemp(File(path));
  }

  Future<void> toggleVoiceDraftPlayback() async {
    final path = voiceDraftPath;
    if (path == null) return;
    try {
      if (draftPlaying) {
        await draftPlayer.pause();
        if (mounted) setState(() => draftPlaying = false);
      } else {
        if (draftPlayer.state == PlayerState.paused) {
          await draftPlayer.resume();
        } else {
          await draftPlayer.play(DeviceFileSource(path));
        }
        if (mounted) setState(() => draftPlaying = true);
      }
    } catch (e) {
      debugPrint('Voice draft playback: $e');
      failure('Unable to play voice preview.');
    }
  }

  Future<void> sendVoiceDraft() async {
    final path = voiceDraftPath;
    final partner = selected;
    if (path == null || partner == null || sending) return;
    if (voiceDraftSeconds < 1) {
      info('Record at least one second.');
      return;
    }
    await draftPlayer.stop();
    await uploadMedia(File(path), 'audio', 'm4a', partner,
        duration: voiceDraftSeconds,
        onSuccess: () { discardVoiceDraft(); });
  }

  Future<void> deleteTemp(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } catch (e) {
      debugPrint('Delete temporary recording: $e');
    }
  }

  Future<void> playAudio(String path) async {
    try {
      if (playingPath == path && playing) {
        await player.pause();
        if (mounted) setState(() => playing = false);
        return;
      }
      if (playingPath == path) {
        await player.resume();
        if (mounted) setState(() => playing = true);
        return;
      }
      final url = await signedUrl(path);
      await player.stop();
      if (!mounted) return;
      setState(() {
        playingPath = path;
        playing = false;
        audioPosition = Duration.zero;
        audioDuration = Duration.zero;
      });
      await player.play(UrlSource(url));
      if (mounted) setState(() => playing = true);
    } catch (e) {
      debugPrint('Audio playback: $e');
      failure('Unable to play voice message.');
    }
  }

  Future<void> seekAudio(String path, double value) async {
    if (playingPath != path || audioDuration.inMilliseconds <= 0) return;
    await player.seek(
      Duration(milliseconds: (audioDuration.inMilliseconds * value).round()),
    );
  }

  Future<void> chooseBackground() async {
    final partner = selected;
    if (partner == null) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 12, 22, 30),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Chat theme',
                style: TextStyle(
                  color: navy,
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 7),
              const Text(
                'Choose a background color',
                style: TextStyle(color: muted, fontSize: 13),
              ),
              const SizedBox(height: 26),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (int i = 0; i < backgrounds.length; i++)
                    InkWell(
                      onTap: () async {
                        final prefs = await SharedPreferences.getInstance();
                        await prefs.setInt('chat_bg_${partner.id}', i);
                        if (mounted && selected?.id == partner.id) {
                          setState(() => backgroundIndex = i);
                        }
                        if (sheetContext.mounted) Navigator.pop(sheetContext);
                      },
                      borderRadius: BorderRadius.circular(50),
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: backgrounds[i],
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: i == backgroundIndex
                                ? pink
                                : const Color(0xFFE4DCE5),
                            width: i == backgroundIndex ? 3 : 2,
                          ),
                        ),
                        child: i == backgroundIndex
                            ? const Icon(Icons.check_rounded, color: pink)
                            : null,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget avatar(_ChatPartner partner, {double size = 48}) {
    final letter = partner.name.isEmpty ? '?' : partner.name[0].toUpperCase();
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
      child: Text(
        letter,
        style: TextStyle(
          color: pink,
          fontSize: size * .40,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
    final url = partner.avatar;
    if (url == null || !(Uri.tryParse(url)?.hasScheme ?? false)) {
      return fallback;
    }
    return ClipOval(
      child: Image.network(
        url,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => fallback,
      ),
    );
  }

  Widget chatTile(_ChatPartner partner) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: messages(partner.id),
      builder: (context, snapshot) {
        final rows = snapshot.data ?? [];
        final last = rows.isEmpty ? null : rows.last;
        // A stream may temporarily have no snapshot during refresh/reconnect.
        // Never erase the last known activity because of a transient empty state.
        if (snapshot.hasData && last != null) {
          final lastDate = DateTime.tryParse('${last['created_at'] ?? ''}');
          final previousDate = roomLastActivity[partner.id];
          if (lastDate != null &&
              (previousDate == null || lastDate.isAfter(previousDate))) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              final known = roomLastActivity[partner.id];
              if (known != null && !lastDate.isAfter(known)) return;
              setState(() => roomLastActivity[partner.id] = lastDate);
            });
          }
        }
        final uid = db.auth.currentUser?.id;
        final unreadCount = uid == null ? 0 : rows.where((row) =>
          row['sender_user_id'] != uid && row['read_at'] == null).length;
        final type = '${last?['message_type'] ?? 'text'}';
        final preview = last == null
            ? 'Start a conversation'
            : type == 'image'
            ? '📷 Photo'
            : type == 'audio'
            ? '🎤 Voice message'
            : type == 'video'
            ? '🎥 Video'
            : _learnPostPattern.hasMatch('${last['message_text'] ?? ''}')
            ? '📖 Shared a learning post'
            : '${last['message_text'] ?? ''}';
        return InkWell(
          onTap: () => openRoom(partner),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
            child: Row(
              children: [
                avatar(partner, size: 58),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayName(partner),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: navy,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        preview,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: muted, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (last != null)
                      Text(
                        timeLabel(last['created_at']),
                        style: const TextStyle(color: muted, fontSize: 11),
                      ),
                    const SizedBox(height: 8),
                    if (unreadCount > 0) ...[
                      Container(
                        constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                        decoration: const BoxDecoration(
                          color: Color(0xFFE53935),
                          borderRadius: BorderRadius.all(Radius.circular(12)),
                        ),
                        child: Text(unreadCount > 99 ? '99+' : '$unreadCount',
                          style: const TextStyle(color: Colors.white, fontSize: 11,
                            fontWeight: FontWeight.w700)),
                      ),
                      const SizedBox(height: 5),
                    ],
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: pink,
                      size: 22,
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // IG-style voice bubble: play/pause, waveform scrub, elapsed time.
  // The waveform is decorative (deterministic), not audio amplitude analysis.
  Widget voiceBubble(String path, int seconds, bool mine) {
    final current = playingPath == path;
    final total = current && audioDuration.inMilliseconds > 0
        ? audioDuration
        : Duration(seconds: seconds);
    final position = current ? audioPosition : Duration.zero;
    final progress = total.inMilliseconds <= 0
        ? 0.0
        : (position.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
    final foreground = navy;
    final faded = const Color(0xFFE9B7D1);
    return SizedBox(
      width: 260,
      child: Row(
        children: [
          InkWell(
            onTap: () => playAudio(path),
            borderRadius: BorderRadius.circular(50),
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFFFD8E9),
              ),
              child: Icon(
                current && playing
                    ? Icons.pause_rounded
                    : Icons.play_arrow_rounded,
                color: foreground,
                size: 27,
              ),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 37,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      const barWidth = 2.5;
                      const gap = 2.3;
                      final count = math.max(
                        8,
                        (constraints.maxWidth / (barWidth + gap)).floor(),
                      );
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapDown: (details) => scrubVoice(
                          path,
                          details.localPosition.dx,
                          constraints.maxWidth,
                        ),
                        onHorizontalDragUpdate: (details) => scrubVoice(
                          path,
                          details.localPosition.dx,
                          constraints.maxWidth,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: List.generate(count, (index) {
                            final fraction = (index + 1) / count;
                            final height =
                                7.0 +
                                ((index * 17 + index * index * 3) % 22)
                                    .toDouble();
                            return Container(
                              width: barWidth,
                              height: height,
                              decoration: BoxDecoration(
                                color: fraction <= progress
                                    ? foreground
                                    : faded,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            );
                          }),
                        ),
                      );
                    },
                  ),
                ),
                Text(
                  current
                      ? '${durationLabel(position)} / ${durationLabel(total)}'
                      : durationLabel(total),
                  style: TextStyle(color: muted, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> scrubVoice(String path, double dx, double width) async {
    if (width <= 0) return;
    try {
      if (playingPath != path) {
        await playAudio(path);
      }
      if (playingPath != path) return;
      final length = audioDuration.inMilliseconds;
      if (length <= 0) return;
      final ratio = (dx / width).clamp(0.0, 1.0);
      await player.seek(Duration(milliseconds: (length * ratio).round()));
    } catch (e) {
      debugPrint('[ChatRoom] Voice seek failed: $e');
    }
  }

  // Shared learning posts travel as normal text messages, so existing chat
  // permissions and RLS still control who may send and read them.
  static final RegExp _learnPostPattern = RegExp(
    r'^MomEase Learn Post\n([^\n]{1,500})\nmomease://learn/([0-9a-fA-F-]{36})$',
  );

  Future<void> _openSharedLearningPost(String resourceId) async {
    try {
      // Recheck publication status when opened; never trust a chat label.
      final data = await db.from('educational_resources')
          .select().eq('resource_id', resourceId).eq('status', 'published').maybeSingle();
      if (data == null) {
        info('This learning post is no longer available.');
        return;
      }
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => EducationDetailScreen(
          resource: EducationResource.fromJson(data),
        ),
      ));
    } catch (e) {
      debugPrint('Open shared learning post failed: ${e.runtimeType}');
      failure('Unable to open learning post.');
    }
  }

  Widget _sharedLearningCard(RegExpMatch match) {
    final title = match.group(1)!;
    final resourceId = match.group(2)!;
    return InkWell(
      onTap: () => _openSharedLearningPost(resourceId),
      borderRadius: BorderRadius.circular(13),
      child: Container(
        constraints: const BoxConstraints(minWidth: 195),
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF9FC),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: const Color(0xFFF1D5E4)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(children: [
            Icon(Icons.play_circle_outline_rounded, color: pink, size: 20),
            SizedBox(width: 6),
            Text('MomEase Learn', style: TextStyle(
              color: pink, fontSize: 12, fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: 8),
          Text(title, maxLines: 3, overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: navy, fontWeight: FontWeight.w700,
              fontSize: 14)),
          const SizedBox(height: 9),
          const Row(mainAxisSize: MainAxisSize.min, children: [
            Text('View post', style: TextStyle(color: pink,
              fontWeight: FontWeight.w600, fontSize: 12)),
            SizedBox(width: 3),
            Icon(Icons.arrow_forward_ios_rounded, size: 12, color: pink),
          ]),
        ]),
      ),
    );
  }

  Widget mediaContent(Map<String, dynamic> row, bool mine) {
    final type = '${row['message_type'] ?? 'text'}';
    final path = '${row['media_path'] ?? ''}';
    if (type == 'text') {
      final match = _learnPostPattern.firstMatch('${row['message_text'] ?? ''}');
      if (match != null) return _sharedLearningCard(match);
    }
    if (type == 'image' && path.isNotEmpty) {
      return FutureBuilder<String>(
        future: signedUrl(path),
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Text('Photo unavailable');
          if (!snapshot.hasData) {
            return const SizedBox(
              width: 190,
              height: 150,
              child: Center(child: CircularProgressIndicator(color: pink)),
            );
          }
          return GestureDetector(
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => ChatPhotoViewer(url: snapshot.data!),
            )),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.network(
                snapshot.data!,
                width: 220,
                height: 220,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => const SizedBox(
                  width: 180,
                  height: 100,
                  child: Center(child: Text('Photo unavailable')),
                ),
              ),
            ),
          );
        },
      );
    }
    if (type == 'video' && path.isNotEmpty) {
      return _ChatVideoPlayer(path: path, signedMediaUrl: signedUrl);
    }
    if (type == 'audio' && path.isNotEmpty) {
      final seconds =
          int.tryParse('${row['media_duration_seconds'] ?? 0}') ?? 0;
      return voiceBubble(path, seconds, mine);
    }
    return Text(
      '${row['message_text'] ?? ''}',
      style: TextStyle(color: navy, fontSize: 14.5, height: 1.4),
    );
  }

  Widget bubble(Map<String, dynamic> row, _ChatPartner partner) {
    final id = parseId(row['message_id']);
    final replyId = parseId(row['reply_to_message_id']);
    final original = replyId == null ? null : visibleRows.cast<Map<String, dynamic>?>().firstWhere(
      (item) => parseId(item?['message_id']) == replyId, orElse: () => null);

    final mine = row['sender_user_id'] == db.auth.currentUser?.id;
    final type = '${row['message_type'] ?? 'text'}';
    final read = row['read_at'] != null;
    return Padding(
      key: id == null ? null : messageKeys.putIfAbsent(id, () => GlobalKey()),
      padding: const EdgeInsets.only(bottom: 10),
      child: _LimitedSwipeReply(
        key: ValueKey('swipe_reply_${partner.id}_${row['message_id']}'),
        onReply: () => startReply(row),
        child: GestureDetector(
          onLongPress: () => showMessageActions(row),
          child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisAlignment: mine
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        children: [
          if (!mine) ...[avatar(partner, size: 27), const SizedBox(width: 8)],
          Flexible(
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width * .78,
              ),
              padding: EdgeInsets.fromLTRB(
                type == 'image' ? 5 : 13,
                type == 'image' ? 5 : 10,
                type == 'image' ? 5 : 13,
                7,
              ),
              decoration: BoxDecoration(
                color: highlightedMessageId == id
                  ? const Color(0xFFFFD4E8) : mine ? myBubble : theirBubble,
                border: mine
                    ? null
                    : Border.all(color: const Color(0xFFF0E4EE)),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(19),
                  topRight: const Radius.circular(19),
                  bottomLeft: Radius.circular(mine ? 19 : 5),
                  bottomRight: Radius.circular(mine ? 5 : 19),
                ),
                boxShadow: [
                  BoxShadow(color: navy.withValues(alpha: .035), blurRadius: 8),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (replyId != null) ...[
                    InkWell(onTap: () => jumpToMessage(replyId),
                      child: Container(width: double.infinity,
                        padding: const EdgeInsets.all(9),
                        margin: const EdgeInsets.only(bottom: 7),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0D9E8),
                          borderRadius: BorderRadius.circular(9)),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(original == null ? 'Message' :
                            original['sender_user_id'] == db.auth.currentUser?.id
                              ? 'You' : displayName(partner),
                            style: const TextStyle(color: pink, fontSize: 11,
                              fontWeight: FontWeight.w700)),
                          Text(quotedSummary(original), maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: navy, fontSize: 12)),
                        ])),
                    ),
                  ],
                  mediaContent(row, mine),
                  const SizedBox(height: 5),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        timeLabel(row['created_at']),
                        style: const TextStyle(color: muted, fontSize: 10),
                      ),
                      if (mine) ...[
                        const SizedBox(width: 4),
                        Icon(
                          read ? Icons.done_all_rounded : Icons.done_rounded,
                          size: 14,
                          color: read ? pink : muted,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      ),
      ),
    );
  }

  // Compact WhatsApp-style voice controls in MomEase colours.
  Widget recordingIndicator() {
    final isDraft = voiceDraftPath != null;
    return Expanded(
      child: Container(
        height: 64,
        padding: const EdgeInsets.symmetric(horizontal: 5),
        decoration: BoxDecoration(
          color: const Color(0xFFFCE9F2),
          borderRadius: BorderRadius.circular(23),
        ),
        child: Row(children: [
          IconButton(
            tooltip: isDraft ? 'Delete voice draft' : 'Delete recording',
            onPressed: finishingRecording ? null :
                isDraft ? discardVoiceDraft : () => finishRecording(send: false),
            icon: const Icon(Icons.delete_outline_rounded,
                color: Color(0xFFBF628E), size: 24),
          ),
          if (isDraft)
            IconButton(
              tooltip: draftPlaying ? 'Pause preview' : 'Play preview',
              onPressed: toggleVoiceDraftPlayback,
              icon: Icon(draftPlaying ? Icons.pause_circle_filled_rounded
                  : Icons.play_circle_fill_rounded,
                  color: pink, size: 29),
            ),
          Expanded(child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: List.generate(24, (i) => Container(
              width: 2.5,
              height: 7.0 + ((i * 13 + (isDraft ? voiceDraftSeconds : recordingSeconds)) % 21),
              decoration: BoxDecoration(
                color: const Color(0xFFD77CA7),
                borderRadius: BorderRadius.circular(3),
              ),
            )),
          )),
          const SizedBox(width: 6),
          Text(durationLabel(Duration(seconds: isDraft ? voiceDraftSeconds : recordingSeconds)),
              style: const TextStyle(color: navy, fontSize: 12,
                  fontWeight: FontWeight.w700)),
          if (!isDraft && lockedRecording)
            IconButton(
              tooltip: 'Finish and preview recording',
              onPressed: finishingRecording ? null : makeVoiceDraft,
              icon: const Icon(Icons.check_circle_outline_rounded,
                  color: pink, size: 23),
            ),
          if (!isDraft)
            IconButton(
              tooltip: pausedRecording ? 'Resume recording' : 'Pause recording',
              onPressed: !lockedRecording || finishingRecording ? null : pauseOrResumeVoice,
              icon: Icon(pausedRecording ? Icons.mic_rounded
                  : Icons.pause_circle_outline_rounded,
                  color: pink, size: 25),
            ),
          IconButton(
            tooltip: 'Send voice message',
            onPressed: finishingRecording || sending ? null :
                isDraft ? sendVoiceDraft :
                lockedRecording ? () => finishRecording(send: true) : null,
            icon: Container(
              width: 36, height: 36,
              decoration: const BoxDecoration(color: pink, shape: BoxShape.circle),
              child: const Icon(Icons.send_rounded, color: Colors.white, size: 19),
            ),
          ),
        ]),
      ),
    );
  }

  // Open lock becomes a closed lock as the finger approaches the lock target.
  // After locking, the cue is removed from the screen entirely.
  Widget voiceGestureGuide() {
    final progress = (-voiceSwipeDy / 34).clamp(0.0, 1.0);
    final nearLock = progress >= .55;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (!recording || lockedRecording || finishingRecording) return;
        setState(() {
          lockedRecording = true;
          cancelRecording = false;
          voiceSwipeDx = 0;
          voiceSwipeDy = 0;
        });
        debugPrint('[ChatRoom] Recording locked by tapping lock');
      },
      child: Transform.translate(
      offset: Offset(0, -progress * 7),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 110),
        width: 44 + progress * 5,
        height: 44 + progress * 5,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Color.lerp(const Color(0xFFFCE9F2),
              const Color(0xFFD678A5), progress),
          shape: BoxShape.circle,
          border: Border.all(
            color: const Color(0xFFD678A5),
            width: 1 + progress,
          ),
        ),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 130),
          child: Icon(
            nearLock ? Icons.lock_rounded : Icons.lock_open_rounded,
            key: ValueKey(nearLock),
            color: nearLock ? Colors.white : const Color(0xFFB74C83),
            size: 23 + progress * 2,
          ),
        ),
      ),
      ),
    );
  }

  // Track the original pointer on the stable composer ancestor. The mic's
  // GestureDetector can be replaced while recording starts, but this Listener
  // remains mounted and continues receiving move/up events.
  void onVoicePointerMove(PointerMoveEvent event) {
    if (event.pointer != voicePointerId || !voiceLongPressActive ||
        lockedRecording || finishingRecording) {
      return;
    }
    final origin = voicePointerOrigin;
    if (origin == null) return;
    final delta = event.position - origin;
    final dx = delta.dx;
    final dy = delta.dy;
    if (dy <= -34 && dy.abs() > dx.abs() * .5) {
      if (!mounted) return;
      setState(() {
        lockedRecording = true;
        cancelRecording = false;
        voiceSwipeDx = 0;
        voiceSwipeDy = 0;
      });
      debugPrint('[ChatRoom] Recording locked by upward pointer movement');
      return;
    }
    if (!mounted) return;
    setState(() {
      voiceSwipeDx = dx.clamp(-75.0, 0.0);
      voiceSwipeDy = dy.clamp(-34.0, 0.0);
      cancelRecording = dx < -75 && dx.abs() > dy.abs();
    });
  }

  void onVoicePointerFinished(int pointer, {bool cancelled = false}) {
    if (pointer != voicePointerId) return;
    voicePointerId = null;
    voicePointerOrigin = null;
    final wasActive = voiceLongPressActive;
    voiceLongPressActive = false;
    if (!wasActive || lockedRecording || finishingRecording) return;
    finishRecording(send: !cancelled && !cancelRecording);
  }

  Widget microphoneButton() {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (event) {
        if (voicePointerId != null || recording || startingRecording ||
            sending || voiceDraftPath != null) {
          return;
        }
        voicePointerId = event.pointer;
        voicePointerOrigin = event.position;
        voiceLongPressActive = false;
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onLongPressStart: (_) {
          if (voicePointerId == null) return;
          voiceLongPressActive = true;
          startRecording();
        },
        child: Container(
          width: 45,
          height: 45,
          margin: const EdgeInsets.only(left: 4),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: recording ? pink : const Color(0xFFFFE2EF),
          ),
          child: Icon(Icons.mic_rounded,
            color: recording ? Colors.white : pink, size: 24),
        ),
      ),
    );
  }

  Widget composer() {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerMove: onVoicePointerMove,
      onPointerUp: (event) => onVoicePointerFinished(event.pointer),
      onPointerCancel: (event) => onVoicePointerFinished(event.pointer, cancelled: true),
      child: Container(
      padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
      decoration: BoxDecoration(
        color: backgrounds[backgroundIndex],
        border: null,
      ),
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (replyingTo != null && !recording && voiceDraftPath == null) Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(color: const Color(0xFFFBEAF2),
              borderRadius: BorderRadius.circular(12)),
            child: Row(children: [
              const Icon(Icons.reply_rounded, color: pink, size: 20),
              const SizedBox(width: 8),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Replying to message', style: TextStyle(
                    color: pink, fontSize: 11, fontWeight: FontWeight.w600)),
                  Text(quotedSummary(replyingTo), maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: navy, fontSize: 12)),
                ])),
              IconButton(onPressed: () => setState(() => replyingTo = null),
                icon: const Icon(Icons.close_rounded, color: muted)),
            ])),
          Row(children: [
            if (!recording && !startingRecording && voiceDraftPath == null)
              IconButton(
                onPressed: sending || startingRecording ? null : showAttachmentOptions,
                tooltip: 'Add attachment',
                icon: const Icon(
                  Icons.add_circle_rounded,
                  color: pink,
                  size: 29,
                ),
              ),
            if (recording || lockedRecording || voiceDraftPath != null)
              recordingIndicator()
            else
              Expanded(
                child: TextField(
                  controller: input,
                  enabled: !startingRecording && !sending,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: 2000,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: 'Message...',
                    counterText: '',
                    hintStyle: const TextStyle(color: muted, fontSize: 14),
                    filled: true,
                    fillColor: const Color(0xFFFAF5FA),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 11,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(28),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
            if (voiceDraftPath == null && (!recording || !lockedRecording))
              AnimatedBuilder(
                animation: input,
                builder: (context, child) {
                  if (!recording && !startingRecording &&
                      input.text.trim().isNotEmpty) {
                    return IconButton(
                      onPressed: sending ? null : sendText,
                      icon: sending
                          ? const SizedBox(
                              width: 21,
                              height: 21,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: pink),
                            )
                          : const Icon(Icons.send_rounded,
                              color: pink, size: 26),
                    );
                  }
                  // Stack does not reserve an extra row for the lock.
                  return SizedBox(
                    width: 52,
                    height: 52,
                    child: Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.bottomCenter,
                      children: [
                        if ((recording || startingRecording) &&
                            !lockedRecording)
                          Positioned(
                            bottom: 65,
                            child: voiceGestureGuide(),
                          ),
                        Positioned(bottom: 3, child: microphoneButton()),
                      ],
                    ),
                  );
                },
              ),
          ]),
        ]),
      ),
      ),
    );
  }

  Widget thread(_ChatPartner partner, List<Map<String, dynamic>> rows) {
    // Hide confirmed deletions immediately while Realtime catches up.
    final displayedRows = rows.where((row) =>
        !locallyDeletedMessageIds.contains(parseId(row['message_id'])))
        .toList();
    visibleRows = displayedRows;
    return ColoredBox(
      color: backgrounds[backgroundIndex],
      child: Column(
      children: [
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(
                child: ColoredBox(
                  color: backgrounds[backgroundIndex],
                  child: displayedRows.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              avatar(partner, size: 76),
                              const SizedBox(height: 14),
                              Text(
                                displayName(partner),
                                style: const TextStyle(
                                  color: navy,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 7),
                              const Text(
                                'Start your conversation 💗',
                                style: TextStyle(color: muted, fontSize: 13),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          key: ValueKey('chat_messages_${partner.id}'),
                          controller: scroll,
                          reverse: true,
                          padding: const EdgeInsets.fromLTRB(15, 18, 15, 18),
                          itemCount: displayedRows.length,
                          itemBuilder: (context, index) {
                            final actualIndex = displayedRows.length - 1 - index;
                            final row = displayedRows[actualIndex];
                            // Reverse ListView: the next chronological message
                            // is physically below this item on screen.
                            final previous = actualIndex > 0
                                ? displayedRows[actualIndex - 1]
                                : null;
                            final showDate =
                                previous == null ||
                                dateLabel(previous['created_at']) !=
                                    dateLabel(row['created_at']);
                            return Column(
                              children: [
                                if (showDate)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 16,
                                    ),
                                    child: Text(
                                      dateLabel(row['created_at']),
                                      style: const TextStyle(
                                        color: muted,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                bubble(row, partner),
                              ],
                            );
                          },
                        ),
                ),
              ),
              if (showJumpToLatest)
                Positioned(
                  right: 17,
                  bottom: 16,
                  child: Material(
                    elevation: 5,
                    color: Colors.white,
                    shape: const CircleBorder(),
                    child: IconButton(
                      tooltip: 'Jump to latest messages',
                      icon: const Icon(
                        Icons.keyboard_double_arrow_down_rounded,
                        color: pink,
                      ),
                      onPressed: () => jumpToLatest(),
                    ),
                  ),
                ),
            ],
          ),
        ),
        composer(),
      ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final partner = selected;
    Widget content;
    if (loading) {
      content = const Center(child: CircularProgressIndicator(color: pink));
    } else if (loadError != null) {
      content = Center(
        child: TextButton(
          onPressed: loadRooms,
          child: Text('$loadError\nTap to retry', textAlign: TextAlign.center),
        ),
      );
    } else if (partners.isEmpty) {
      content = const Center(
        child: Padding(
          padding: EdgeInsets.all(25),
          child: Text(
            'Chats will appear after your caregiver link is active.',
            textAlign: TextAlign.center,
            style: TextStyle(color: muted),
          ),
        ),
      );
    } else if (partner == null) {
      content = RefreshIndicator(
        color: pink,
        onRefresh: loadRooms,
        child: ListView(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(22, 22, 22, 8),
              child: Text(
                'Your conversations',
                style: TextStyle(
                  color: muted,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            for (final room in (List<_ChatPartner>.of(partners)
              ..sort((a, b) {
                final aTime = roomLastActivity[a.id];
                final bTime = roomLastActivity[b.id];
                if (aTime == null && bTime == null) return a.id.compareTo(b.id);
                if (aTime == null) return 1;
                if (bTime == null) return -1;
                final order = bTime.compareTo(aTime);
                return order != 0 ? order : a.id.compareTo(b.id);
              }))) KeyedSubtree(key: ValueKey('chat_tile_${room.id}'), child: chatTile(room)),
          ],
        ),
      );
    } else {
      content = StreamBuilder<List<Map<String, dynamic>>>(
        key: ValueKey(partner.id),
        stream: messages(partner.id),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Unable to load messages. Check database permissions.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator(color: pink));
          }
          final rows = snapshot.data!;
          locallyDeletedMessageIds.removeWhere((id) =>
              !rows.any((row) => parseId(row['message_id']) == id));
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && selected?.id == partner.id) {
              markIncomingRead(partner.id, rows);
            }
          });
          if (initialScrollPending || rows.length != previousMessageCount) {
            final wasNearLatest = nearLatest;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && selected?.id == partner.id) {
                handleMessageListUpdate(partner.id, rows.length, wasNearLatest);
              }
            });
          }
          return thread(partner, rows);
        },
      );
    }
    return PopScope(
      canPop: partner == null && !recording && !startingRecording,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) back();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFFFFBFE),
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          elevation: 0,
          centerTitle: partner == null,
          leading: IconButton(
            onPressed: back,
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: navy,
              size: 20,
            ),
          ),
          title: partner == null
              ? const Text(
                  'Messages',
                  style: TextStyle(
                    color: navy,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                )
              : Row(
                  children: [
                    avatar(partner, size: 35),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            displayName(partner),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: navy,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Row(
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: partnerOnline
                                      ? const Color(0xFF38B77C)
                                      : muted,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                partnerOnline ? 'Online in chat' : 'Offline',
                                style: const TextStyle(
                                  color: muted,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
          actions: partner == null
              ? [
                  IconButton(
                    onPressed: loadRooms,
                    tooltip: 'Refresh',
                    icon: const Icon(Icons.refresh_rounded, color: pink),
                  ),
                ]
              : [
                  IconButton(
                    onPressed: () => callPartner(partner),
                    tooltip: 'Voice call',
                    icon: const Icon(Icons.call_outlined, color: pink),
                  ),
                  IconButton(
                    onPressed: chooseBackground,
                    tooltip: 'Chat theme',
                    icon: const Icon(Icons.palette_outlined, color: pink),
                  ),
                  IconButton(
                    onPressed: () => openDetails(partner),
                    tooltip: 'Chat details',
                    icon: const Icon(Icons.more_horiz_rounded, color: pink),
                  ),
                ],
        ),
        body: SafeArea(child: partner != null ? content : Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Material(
                color: myBubble,
                borderRadius: BorderRadius.circular(16),
                child: ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  leading: const CircleAvatar(backgroundColor: Colors.white,
                    child: Icon(Icons.smart_toy_outlined, color: pink)),
                  title: const Text('Chat with AI', style: TextStyle(color: navy, fontWeight: FontWeight.w800)),
                  subtitle: const Text('Pregnancy assistant · Powered by Gemini', style: TextStyle(color: muted, fontSize: 12)),
                  trailing: const Icon(Icons.chevron_right_rounded, color: pink),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => const AiChatScreen())),
                ),
              ),
            ),
            Expanded(child: content),
          ],
        )),
      ),
    );
  }

  @override
  void dispose() {
    recordingTimer?.cancel();
    highlightTimer?.cancel();
    presenceTimer?.cancel();
    scroll.removeListener(onChatScroll);
    completeSub?.cancel();
    positionSub?.cancel();
    durationSub?.cancel();
    if (recording || startingRecording) recorder.stop();
    recorder.dispose();
    player.dispose();
    draftPlayer.dispose();
    if (voiceDraftPath != null) deleteTemp(File(voiceDraftPath!));
    input.dispose();
     super.dispose();
  }
}


class _ChatVideoPreview extends StatelessWidget {
  const _ChatVideoPreview({required this.file});
  final File file;
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFFFFBFE),
    appBar: AppBar(backgroundColor: Colors.white,
      foregroundColor: const Color(0xFF17214A), title: const Text('Preview Video')),
    body: Column(children: [
      Expanded(child: _ChatVideoPlayer(file: file)),
      SafeArea(child: Padding(padding: const EdgeInsets.all(16),
        child: FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFFD678A5),
            minimumSize: const Size(double.infinity, 50)),
          onPressed: () => Navigator.pop(context, true),
          icon: const Icon(Icons.send_rounded), label: const Text('Send Video')))),
    ]),
  );
}

class _ChatVideoPlayer extends StatefulWidget {
  const _ChatVideoPlayer({this.path, this.file, this.signedMediaUrl});
  final String? path;
  final File? file;
  final Future<String> Function(String path)? signedMediaUrl;
  @override
  State<_ChatVideoPlayer> createState() => _ChatVideoPlayerState();
}

class _ChatVideoPlayerState extends State<_ChatVideoPlayer> {
  VideoPlayerController? controller;
  bool failed = false;
  @override
  void initState() { super.initState(); initialize(); }
  Future<void> initialize() async {
    try {
      final c = widget.file != null
        ? VideoPlayerController.file(widget.file!)
        : VideoPlayerController.networkUrl(Uri.parse(
            await widget.signedMediaUrl!(widget.path!)));
      await c.initialize();
      if (!mounted) { await c.dispose(); return; }
      setState(() => controller = c);
    } catch (e) {
      debugPrint('Chat video playback: $e');
      if (mounted) setState(() => failed = true);
    }
  }
  @override
  void dispose() { controller?.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final c = controller;
    if (failed) {
      return const SizedBox(height: 150,
      child: Center(child: Text('Video unavailable')));
    }
    if (c == null) {
      return const SizedBox(height: 150,
      child: Center(child: CircularProgressIndicator()));
    }
    return GestureDetector(
      onTap: () async {
        if (c.value.isPlaying) { await c.pause(); }
        else { await c.play(); }
        if (mounted) setState(() {});
      },
      child: ConstrainedBox(constraints: const BoxConstraints(maxHeight: 320),
        child: AspectRatio(aspectRatio: c.value.aspectRatio,
          child: Stack(fit: StackFit.expand, children: [
            VideoPlayer(c),
            if (!c.value.isPlaying) const Center(child: Icon(
              Icons.play_circle_fill_rounded, color: Colors.white, size: 52)),
          ]))),
    );
  }
}


// Short, bounded WhatsApp-style swipe-to-reply.
// Unlike Dismissible, this never drags a message across the screen.
class _LimitedSwipeReply extends StatefulWidget {
  const _LimitedSwipeReply({super.key, required this.child, required this.onReply});
  final Widget child;
  final VoidCallback onReply;

  @override
  State<_LimitedSwipeReply> createState() => _LimitedSwipeReplyState();
}

class _LimitedSwipeReplyState extends State<_LimitedSwipeReply> {
  static const double _maxDrag = 72;
  static const double _replyThreshold = 54;
  double _drag = 0;

  void _finish() {
    final shouldReply = _drag >= _replyThreshold;
    setState(() => _drag = 0);
    if (shouldReply) widget.onReply();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragUpdate: (details) {
        setState(() => _drag = (_drag + details.delta.dx).clamp(0.0, _maxDrag));
      },
      onHorizontalDragEnd: (_) => _finish(),
      onHorizontalDragCancel: _finish,
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          if (_drag > 5)
            Positioned(
              left: 12,
              child: Opacity(
                opacity: (_drag / _replyThreshold).clamp(0.0, 1.0),
                child: const Icon(Icons.reply_rounded,
                    color: Color(0xFFC46C9C), size: 27),
              ),
            ),
          AnimatedContainer(
            duration: Duration(milliseconds: _drag == 0 ? 140 : 0),
            curve: Curves.easeOutCubic,
            transform: Matrix4.translationValues(_drag, 0, 0),
            child: widget.child,
          ),
        ],
      ),
    );
  }
}
