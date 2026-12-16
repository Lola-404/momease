import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';
import 'chat_photo_viewer.dart';

typedef ChatMessage = Map<String, dynamic>;

class ChatDetailsPage extends StatefulWidget {
  const ChatDetailsPage({
    super.key,
    required this.linkId,
    required this.realName,
    required this.nickname,
    required this.avatarUrl,
    required this.roleLabel,
    required this.messageStream,
    required this.signedMediaUrl,
    required this.onSaveNickname,
    required this.currentUserId,
  });

  final String? currentUserId;
  final int linkId;
  final String realName;
  final String? nickname;
  final String? avatarUrl;
  final String roleLabel;
  final Stream<List<ChatMessage>> messageStream;
  final Future<String> Function(String path) signedMediaUrl;
  final Future<void> Function(String? nickname) onSaveNickname;

  @override
  State<ChatDetailsPage> createState() => _ChatDetailsPageState();
}

class _ChatDetailsPageState extends State<ChatDetailsPage> {
  static const navy = Color(0xFF17214A);
  static const pink = Color(0xFFD678A5);
  static const muted = Color(0xFF8C8194);
  String? nickname;

  @override
  void initState() {
    super.initState();
    nickname = widget.nickname;
  }

  String get displayName => (nickname?.trim().isNotEmpty ?? false)
      ? nickname!.trim()
      : widget.realName;

  Widget profileAvatar({double size = 78}) {
    final url = widget.avatarUrl;
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: const Color(0xFFF9E2EF),
      backgroundImage: url != null && Uri.tryParse(url)?.hasScheme == true
          ? NetworkImage(url)
          : null,
      child: url == null || Uri.tryParse(url)?.hasScheme != true
          ? Text(widget.realName.isEmpty ? '?' : widget.realName[0].toUpperCase(),
              style: TextStyle(color: pink, fontSize: size * .38))
          : null,
    );
  }

  Future<void> editNickname() async {
    final controller = TextEditingController(text: nickname ?? '');
    String? chosen;
    bool reset = false;
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        title: const Text('Set Nickname', style: TextStyle(color: navy)),
        content: TextField(
          controller: controller,
          maxLength: 40,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            hintText: 'Enter a private nickname',
            helperText: 'Only you can see this nickname',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () { reset = true; Navigator.pop(dialogContext, true); },
            child: const Text('Reset', style: TextStyle(color: muted)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: pink),
            onPressed: () {
              chosen = controller.text.trim();
              Navigator.pop(dialogContext, true);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    // Capture the text before disposing the controller.
    final value = reset ? '' : chosen;
    controller.dispose();
    if (result != true || value == null || !mounted) return;
    try {
      await widget.onSaveNickname(value);
      if (mounted) setState(() => nickname = value.isEmpty ? null : value);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save nickname. Please retry.')),
      );
    }
  }

  Widget actionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color background,
    required Color iconColor,
    required VoidCallback onTap,
  }) => Material(
    color: background,
    borderRadius: BorderRadius.circular(16),
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
        child: Row(children: [
          Icon(icon, color: iconColor, size: 21),
          const SizedBox(width: 12),
          Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(color: navy, fontSize: 14, fontWeight: FontWeight.w600)),
              const SizedBox(height: 3),
              Text(subtitle, style: const TextStyle(color: muted, fontSize: 11)),
            ],
          )),
          const Icon(Icons.chevron_right_rounded, color: Color(0xFFB8A8BA)),
        ]),
      ),
    ),
  );

  Future<void> openSearch() async {
    final target = await Navigator.of(context).push<int>(MaterialPageRoute<int>(
      builder: (_) => _ChatHistorySearch(
        messageStream: widget.messageStream,
        currentUserId: widget.currentUserId,
        partnerName: displayName),
    ));
    if (!mounted || target == null) return;
    Navigator.pop(context, target);
  }

  void openGallery() {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => _ChatMediaGallery(
        messageStream: widget.messageStream,
        signedMediaUrl: widget.signedMediaUrl,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    appBar: AppBar(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      centerTitle: true,
      leading: IconButton(
        onPressed: () => Navigator.pop(context),
        icon: const Icon(Icons.arrow_back_ios_new_rounded, color: navy, size: 20),
      ),
      title: const Text('Chat Details', style: TextStyle(color: navy, fontSize: 17, fontWeight: FontWeight.w600)),
    ),
    body: StreamBuilder<List<ChatMessage>>(
      stream: widget.messageStream,
      builder: (context, snapshot) {
        final media = (snapshot.data ?? []).where((row) =>
          row['message_type'] == 'image' || row['message_type'] == 'video').toList().reversed.toList();
        return ListView(children: [
          const SizedBox(height: 36),
          Center(child: profileAvatar()),
          const SizedBox(height: 13),
          Text(displayName, textAlign: TextAlign.center,
              style: const TextStyle(color: navy, fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 7),
          Text(widget.roleLabel, textAlign: TextAlign.center,
              style: const TextStyle(color: muted, fontSize: 12)),
          const SizedBox(height: 25),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(children: [
              actionTile(icon: Icons.edit_outlined, title: 'Set Nickname',
                subtitle: 'Only visible to you', background: const Color(0xFFFBEAF2),
                iconColor: pink, onTap: editNickname),
              const SizedBox(height: 10),
              actionTile(icon: Icons.search_rounded, title: 'Search Chat History',
                subtitle: 'Find messages in this conversation',
                background: const Color(0xFFFBEAF2), iconColor: pink, onTap: openSearch),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: const Color(0xFFF2EAF9), borderRadius: BorderRadius.circular(16)),
                child: Column(children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.perm_media_outlined, color: Color(0xFF9970BA)),
                    title: const Text('Shared Photos & Videos',
                      style: TextStyle(color: navy, fontSize: 14, fontWeight: FontWeight.w600)),
                    subtitle: const Text('View media shared in this chat',
                      style: TextStyle(color: muted, fontSize: 11)),
                    trailing: const Icon(Icons.chevron_right_rounded, color: Color(0xFFB8A8BA)),
                    onTap: openGallery,
                  ),
                  const SizedBox(height: 5),
                  Row(children: List.generate(3, (index) => Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: index < 2 ? 7 : 0),
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: index < media.length
                              ? _MediaThumbnail(row: media[index], signedMediaUrl: widget.signedMediaUrl)
                              : const ColoredBox(color: Color(0xFFE9DFF2),
                                  child: Center(child: Icon(Icons.image_outlined, color: Color(0xFFB69DCB)))),
                        ),
                      ),
                    ),
                  ))),
                ]),
              ),
            ]),
          ),
        ]);
      },
    ),
  );
}

class _ChatHistorySearch extends StatefulWidget {
  const _ChatHistorySearch({required this.messageStream,
    required this.currentUserId, required this.partnerName});
  final Stream<List<ChatMessage>> messageStream;
  final String? currentUserId;
  final String partnerName;
  @override
  State<_ChatHistorySearch> createState() => _ChatHistorySearchState();
}

class _ChatHistorySearchState extends State<_ChatHistorySearch> {
  static const navy = Color(0xFF17214A);
  static const pink = Color(0xFFD678A5);
  static const muted = Color(0xFF8C8194);
  String query = '';
  DateTime? selectedDate;

  Future<void> chooseDate() async {
    final now = DateTime.now();
    final chosen = await showDatePicker(
      context: context,
      initialDate: selectedDate ?? now,
      firstDate: DateTime(2020),
      lastDate: now,
      helpText: 'Search messages by date',
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(
            primary: pink, onPrimary: Colors.white,
            surface: Color(0xFFFFFBFE), onSurface: navy,
          ),
          dialogTheme: const DialogThemeData(backgroundColor: Color(0xFFFFFBFE)),
        ),
        child: child!,
      ),
    );
    if (chosen != null && mounted) setState(() => selectedDate = chosen);
  }

  bool matchesDate(dynamic timestamp) {
    if (selectedDate == null) return true;
    final value = DateTime.tryParse('${timestamp ?? ''}')?.toLocal();
    return value != null && value.year == selectedDate!.year &&
        value.month == selectedDate!.month && value.day == selectedDate!.day;
  }

  String dateLabel(dynamic value) {
    final date = DateTime.tryParse('${value ?? ''}')?.toLocal();
    if (date == null) return '';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    final prefix = day == today ? 'Today' :
      day == today.subtract(const Duration(days: 1)) ? 'Yesterday' :
      '${date.day}/${date.month}/${date.year}';
    final h = date.hour % 12 == 0 ? 12 : date.hour % 12;
    return '$prefix · $h:${date.minute.toString().padLeft(2, '0')} ${date.hour < 12 ? 'AM' : 'PM'}';
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    appBar: AppBar(backgroundColor: Colors.white,
      surfaceTintColor: Colors.white, centerTitle: true,
      leading: IconButton(onPressed: () => Navigator.pop(context),
        icon: const Icon(Icons.arrow_back_ios_new_rounded,
          color: navy, size: 20)),
      title: const Text('Search Chat History', style: TextStyle(
        color: navy, fontSize: 17, fontWeight: FontWeight.w600))),
    body: Column(children: [
      Padding(padding: const EdgeInsets.fromLTRB(16, 20, 16, 22),
        child: TextField(
          onChanged: (value) => setState(() => query = value.trim().toLowerCase()),
          style: const TextStyle(color: navy, fontSize: 15),
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search_rounded, color: muted),
            hintText: 'Search messages...', hintStyle: const TextStyle(color: muted),
            filled: true, fillColor: const Color(0xFFF6F2F7),
            contentPadding: const EdgeInsets.symmetric(vertical: 15),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(15),
              borderSide: BorderSide.none),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15),
              borderSide: const BorderSide(color: pink, width: 1.2)),
          ),
        )),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        child: Row(children: [
          Expanded(child: OutlinedButton.icon(
            onPressed: chooseDate,
            icon: const Icon(Icons.calendar_month_outlined, size: 19),
            label: Text(selectedDate == null ? 'Search by date' :
              '${selectedDate!.day}/${selectedDate!.month}/${selectedDate!.year}'),
            style: OutlinedButton.styleFrom(
              foregroundColor: navy,
              backgroundColor: const Color(0xFFFBEAF2),
              side: const BorderSide(color: Color(0xFFF3D5E5)),
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
            ),
          )),
          if (selectedDate != null) IconButton(
            tooltip: 'Clear date',
            onPressed: () => setState(() => selectedDate = null),
            icon: const Icon(Icons.close_rounded, color: muted),
          ),
        ]),
      ),
      Expanded(child: StreamBuilder<List<ChatMessage>>(
        stream: widget.messageStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Center(child: Text('Unable to search messages.'));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator(color: pink));
          final matches = snapshot.data!.where((row) =>
            matchesDate(row['created_at']) &&
            (query.isEmpty || ((row['message_text'] ?? '').toString().toLowerCase().contains(query) ||
              ('${row['message_type'] ?? ''}').toLowerCase().contains(query))) &&
            (query.isNotEmpty || selectedDate != null))
              .toList().reversed.toList();
          if (matches.isEmpty) {
            return Center(child: Text(query.isEmpty && selectedDate == null
            ? 'Search messages or choose a date' : 'No matching messages',
            style: const TextStyle(color: muted)));
          }
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(15, 0, 15, 20),
            itemCount: matches.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return const Padding(
                padding: EdgeInsets.only(bottom: 12, left: 3),
                child: Text('MESSAGES', style: TextStyle(color: muted,
                  fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1)));
              }
              final row = matches[index - 1];
              final mine = row['sender_user_id'] == widget.currentUserId;
              return Padding(padding: const EdgeInsets.only(bottom: 10),
                child: Material(color: mine ? const Color(0xFFFBEAF2)
                    : const Color(0xFFF5EFFA), borderRadius: BorderRadius.circular(16),
                  child: InkWell(borderRadius: BorderRadius.circular(16),
                    onTap: () {
                      final id = int.tryParse('${row['message_id']}');
                      if (id != null) Navigator.pop(context, id);
                    },
                    child: Padding(padding: const EdgeInsets.all(15),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Expanded(child: Text(mine ? 'You' : widget.partnerName,
                            style: const TextStyle(color: navy, fontSize: 13,
                              fontWeight: FontWeight.w700))),
                          Text(dateLabel(row['created_at']),
                            style: const TextStyle(color: muted, fontSize: 11)),
                        ]),
                        const SizedBox(height: 8),
                        Text(row['message_type'] == 'image' ? '📷 Photo' :
                           row['message_type'] == 'video' ? '🎥 Video' :
                           row['message_type'] == 'audio' ? '🎤 Voice message' :
                           '${row['message_text'] ?? ''}', maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: navy, fontSize: 14)),
                        const Align(alignment: Alignment.centerRight,
                          child: Icon(Icons.chevron_right_rounded,
                            color: Color(0xFFB8A8BA), size: 19)),
                      ])),
                  )),
              );
            },
          );
        },
      )),
    ]),
  );
}

class _MediaThumbnail extends StatelessWidget {
  const _MediaThumbnail({required this.row, required this.signedMediaUrl});
  final ChatMessage row;
  final Future<String> Function(String path) signedMediaUrl;

  @override
  Widget build(BuildContext context) {
    final path = '${row['media_path'] ?? ''}';
    if (row['message_type'] != 'image' || path.isEmpty) {
      return const ColoredBox(color: Color(0xFFE9DFF2),
        child: Center(child: Icon(Icons.videocam_outlined, color: Color(0xFF9970BA))));
    }
    return FutureBuilder<String>(
      future: signedMediaUrl(path),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const ColoredBox(color: Color(0xFFE9DFF2),
          child: Center(child: Icon(Icons.image_outlined, color: Color(0xFFB69DCB))));
        }
        return Image.network(snapshot.data!, fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const Center(child: Icon(Icons.broken_image_outlined)));
      },
    );
  }
}

class _ChatMediaGallery extends StatelessWidget {
  const _ChatMediaGallery({required this.messageStream, required this.signedMediaUrl});
  final Stream<List<ChatMessage>> messageStream;
  final Future<String> Function(String path) signedMediaUrl;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFFFFBFE),
    appBar: AppBar(backgroundColor: Colors.white, surfaceTintColor: Colors.white,
      centerTitle: true,
      leading: IconButton(onPressed: () => Navigator.pop(context),
        icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Color(0xFF17214A), size: 20)),
      title: const Text('Shared Photos & Videos', style: TextStyle(
        color: Color(0xFF17214A), fontSize: 17, fontWeight: FontWeight.w600))),
    body: StreamBuilder<List<ChatMessage>>(
      stream: messageStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) return const Center(child: Text('Unable to load shared media.'));
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final media = snapshot.data!.where((row) =>
          row['message_type'] == 'image' || row['message_type'] == 'video').toList().reversed.toList();
        if (media.isEmpty) return const Center(child: Text('No shared photos or videos yet.'));
        return GridView.builder(
          padding: const EdgeInsets.all(12),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3, crossAxisSpacing: 7, mainAxisSpacing: 7),
          itemCount: media.length,
          itemBuilder: (context, index) => InkWell(
            onTap: () async {
              final row = media[index];
              if (row['message_type'] == 'video') {
                await Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => _GalleryVideoPage(
                    path: '${row['media_path']}', signedMediaUrl: signedMediaUrl)));
                return;
              }
              if (row['message_type'] != 'image') return;
              try {
                final url = await signedMediaUrl('${row['media_path']}');
                if (!context.mounted) return;
                await Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => ChatPhotoViewer(url: url),
                ));
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Photo unavailable.')));
                }
              }
            },
            child: ClipRRect(borderRadius: BorderRadius.circular(10),
              child: _MediaThumbnail(row: media[index], signedMediaUrl: signedMediaUrl)),
          ),
        );
      },
    ),
  );
}


class _GalleryVideoPage extends StatefulWidget {
  const _GalleryVideoPage({required this.path, required this.signedMediaUrl});
  final String path;
  final Future<String> Function(String path) signedMediaUrl;
  @override
  State<_GalleryVideoPage> createState() => _GalleryVideoPageState();
}

class _GalleryVideoPageState extends State<_GalleryVideoPage> {
  VideoPlayerController? controller;
  bool failed = false;
  @override
  void initState() { super.initState(); initialize(); }
  Future<void> initialize() async {
    try {
      final url = await widget.signedMediaUrl(widget.path);
      final c = VideoPlayerController.networkUrl(Uri.parse(url));
      await c.initialize();
      if (!mounted) { await c.dispose(); return; }
      setState(() => controller = c);
      await c.play();
    } catch (e) {
      debugPrint('Gallery video: $e');
      if (mounted) setState(() => failed = true);
    }
  }
  @override
  void dispose() { controller?.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Scaffold(backgroundColor: const Color(0xFFFFFBFE),
      appBar: AppBar(backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF17214A), title: const Text('Video')),
      body: Center(child: failed ? const Text('Video unavailable',
        style: TextStyle(color: Color(0xFF17214A)))
        : c == null ? const CircularProgressIndicator(color: Color(0xFFD678A5))
        : GestureDetector(onTap: () async {
            if (c.value.isPlaying) { await c.pause(); }
            else { await c.play(); }
            if (mounted) setState(() {});
          }, child: AspectRatio(aspectRatio: c.value.aspectRatio,
            child: Stack(fit: StackFit.expand, children: [
              VideoPlayer(c),
              if (!c.value.isPlaying) const Center(child: Icon(
                Icons.play_circle_fill_rounded, color: Colors.white, size: 55)),
            ])))),
    );
  }
}
