import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'care_notification_service.dart';
import '../screens/notifications/care_notification_screen.dart';

class SosPushService {
  static final navigator = GlobalKey<NavigatorState>();
  static final _local = FlutterLocalNotificationsPlugin();
  static final _vibration = Int64List.fromList([0, 800, 300, 800, 300, 800, 300, 800]);
  static final _channel = AndroidNotificationChannel('momease_sos_alarm_v3', 'Emergency SOS Alarm v3', description: 'Emergency alerts from linked family members', importance: Importance.max, playSound: true, sound: const RawResourceAndroidNotificationSound('sos_alarm'), enableVibration: true, vibrationPattern: _vibration);
  // Ordinary reminders must never use the emergency SOS alarm channel.
  static const _careChannel = AndroidNotificationChannel('momease_care_reminders_v1', 'MomEase Care Reminders', description: 'Appointments, pregnancy updates and doctor instructions', importance: Importance.high, playSound: true);
  static String? _pendingCare;
  static bool _openingCare = false;
  static bool _ready = false;
  static Future<void> _queue = Future.value();
  static String? _token;
  static String? _owner;
  static String? _pendingAlert;
  static bool _opening = false;
  static SupabaseClient get _db => Supabase.instance.client;
  static Future<void> initialize() async {
    try {
      await Firebase.initializeApp();
      debugPrint('[SOS] event=firebase_initialized');
      if (!Platform.isAndroid) return;
      await _local.initialize(settings: const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')), onDidReceiveNotificationResponse: (r) => _openPayload(r.payload));
      await _local.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.createNotificationChannel(_channel);
      try {
        await _local.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.createNotificationChannel(_careChannel);
      } catch (error) { debugPrint('[CarePush] event=channel_creation_failed type=${error.runtimeType}'); }
      _ready = true;
      debugPrint('[SOS] event=notification_initialized');
      final messaging = FirebaseMessaging.instance;
      _db.auth.onAuthStateChange.listen((state) {
        if (state.event == AuthChangeEvent.signedOut) { _pendingAlert = null; _pendingCare = null; _enqueue(() async { if (_db.auth.currentUser == null) { await messaging.deleteToken(); _token = null; _owner = null; } }); }
        if (state.event == AuthChangeEvent.signedIn || state.event == AuthChangeEvent.initialSession) { _enqueue(_register); if (_pendingAlert != null) unawaited(_route()); if (_pendingCare != null) unawaited(_routeCare()); }
      });
      messaging.onTokenRefresh.listen((_) => _enqueue(_register));
      FirebaseMessaging.onMessageOpenedApp.listen(_openRemote);
      FirebaseMessaging.onMessage.listen((m) async {
        if (m.data['type'] == 'care') { await _showCareForeground(m); return; }
        if (m.data['type'] != 'sos' || _db.auth.currentUser == null) return;
        final id = m.data['alert_id'];
        if (id is! String || !await _canRead(id)) return;
        try {
          final uid = _db.auth.currentUser?.id;
          final row = await _db.from('notifications').select('acknowledged_at').eq('user_id', uid!).eq('sos_alert_id', id).eq('type', 'sos').maybeSingle();
          if (row == null || row['acknowledged_at'] != null || _db.auth.currentUser?.id != uid) return;
          await _local.show(id: id.hashCode & 0x7fffffff, title: m.notification?.title ?? 'Emergency SOS Alert', body: m.notification?.body ?? 'Your linked family member needs assistance.', notificationDetails: NotificationDetails(android: AndroidNotificationDetails('momease_sos_alarm_v3', 'Emergency SOS Alarm v3', importance: Importance.max, priority: Priority.high, playSound: true, sound: const RawResourceAndroidNotificationSound('sos_alarm'), enableVibration: true, vibrationPattern: _vibration)), payload: id);
        } catch (error) { debugPrint('[SOS] event=foreground_failed type=${error.runtimeType}'); }
      });
      final initial = await messaging.getInitialMessage();
      if (initial != null) _openRemote(initial);
      final localInitial = await _local.getNotificationAppLaunchDetails();
      if (localInitial?.didNotificationLaunchApp == true) _openPayload(localInitial?.notificationResponse?.payload);
      _enqueue(_register);
    } catch (error) { debugPrint('[SOS] event=initialization_failed type=${error.runtimeType}'); if (error is FirebaseException) debugPrint('[SOS] firebase_code=${error.code}'); }
  }
  static void _enqueue(Future<void> Function() action) {
    _queue = _queue.then((_) => action()).catchError((Object error) { debugPrint('[SOS] event=device_registration_failed type=${error.runtimeType}'); if (error is FirebaseException) debugPrint('[SOS] firebase_code=${error.code}'); if (error is PostgrestException) debugPrint('[SOS] database_code=${error.code}'); });
  }
  static Future<void> _register() async {
    final uid = _db.auth.currentUser?.id;
    debugPrint('[SOS] event=register_start ready=$_ready session_present=${uid != null}');
    if (!_ready || uid == null) return;
    final account = await _db.from('user_accounts').select('role,status').eq('user_id',uid).maybeSingle();
    debugPrint('[SOS] event=account_check caregiver=${account?['role'] == 'caregiver'} active=${account?['status'] == 'active'}');
    if (!['caregiver','pregnant_woman'].contains(account?['role']) || account?['status'] != 'active' || _db.auth.currentUser?.id != uid) return;
    final m = FirebaseMessaging.instance;
    final permission = await m.requestPermission();
    debugPrint('[SOS] event=permission status=${permission.authorizationStatus.name}');
    if (permission.authorizationStatus == AuthorizationStatus.denied) return;
    final token = await m.getToken();
    debugPrint('[SOS] event=token_received present=${token != null}');
    if (token == null || _db.auth.currentUser?.id != uid) return;
    if (_owner == uid && _token != null && _token != token) await _db.rpc('unregister_device_token',params:{'p_token':_token});
    await _db.rpc('register_device_token',params:{'p_token':token,'p_platform':'android'});
    _token = token; _owner = uid;
    debugPrint('[SOS] event=device_registered');
  }
  static Future<void> beforeLogout() async {
    if (!_ready) return;
    await _queue;
    final uid = _db.auth.currentUser?.id;
    try {
      final token = _token ?? await FirebaseMessaging.instance.getToken();
      if (token != null && uid != null && _db.auth.currentUser?.id == uid) await _db.rpc('unregister_device_token',params:{'p_token':token}).timeout(const Duration(seconds: 5));
    } catch (_) { debugPrint('[SOS] Device unregister failed'); }
    try { await FirebaseMessaging.instance.deleteToken().timeout(const Duration(seconds: 5));  } catch (_) { debugPrint('[SOS] Device cleanup failed'); }
    _token = null; _owner = null; _pendingAlert = null; _pendingCare = null;
  }
  static Future<void> acknowledge(String notificationId, String alertId) async {
    final result = await _db.rpc('acknowledge_sos', params: {'p_notification_id': notificationId}).timeout(const Duration(seconds: 10));
    if (result != true) throw StateError('Acknowledgement not confirmed');
    try {
      await _local.cancel(id: alertId.hashCode & 0x7fffffff);
    } catch (error) { debugPrint('[SOS] event=cancel_local_failed type=${error.runtimeType}'); }
    debugPrint('[SOS] event=acknowledged');
  }
  static Future<bool> _canRead(String id) async {
    try { return await _db.rpc('can_access_sos_alert',params:{'p_alert_id':id}) == true; } catch (_) { return false; }
  }
  static void _openRemote(RemoteMessage message) {
    if (message.data['type'] == 'sos') _open(message.data['alert_id']);
    if (message.data['type'] == 'care') _openCare(message.data['notification_id']);
  }
  static void _openPayload(String? payload) {
    if (payload?.startsWith('care:') == true) {
      _openCare(payload!.substring(5));
    } else {
      _open(payload);
    }
  }
  static bool _validCareId(dynamic id) => id is String && RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$').hasMatch(id);
  static Future<void> _showCareForeground(RemoteMessage message) async {
    final id = message.data['notification_id'];
    final uid = _db.auth.currentUser?.id;
    if (!_validCareId(id) || uid == null) return;
    try {
      final item = await CareNotificationService().byId(id as String);
      if (item == null || item.read || _db.auth.currentUser?.id != uid) return;
      CareNotificationService.refresh();
      final body = item.type == 'health_risk_test' ? item.body : item.type == 'appointment_reminder' ? 'Open MomEase to view your appointment reminder.' : item.type == 'doctor_instructions' ? 'Open MomEase to view your doctor’s instructions.' : 'Open MomEase to view the latest pregnancy stage.';
      await _local.show(id: ('care:$id').hashCode & 0x7fffffff, title: item.title, body: body,
        notificationDetails: const NotificationDetails(android: AndroidNotificationDetails('momease_care_reminders_v1','MomEase Care Reminders',importance: Importance.high,priority: Priority.high,playSound:true)), payload: 'care:$id');
    } catch (error) { debugPrint('[CarePush] event=foreground_failed type=${error.runtimeType}'); }
  }
  static void _openCare(dynamic id) {
    if (!_validCareId(id)) return;
    _pendingCare = id as String;
    unawaited(_routeCare());
  }
  static Future<void> _routeCare() async {
    if (_openingCare) return;
    _openingCare = true;
    try {
      await Future<void>.delayed(const Duration(seconds: 2));
      final id = _pendingCare;
      final uid = _db.auth.currentUser?.id;
      if (id == null || uid == null || navigator.currentState == null) return;
      final item = await CareNotificationService().byId(id);
      if (_pendingCare != id || _db.auth.currentUser?.id != uid) return;
      _pendingCare = null;
      if (item == null) return; // Revoked link, other account or expired permission.
      navigator.currentState?.push(MaterialPageRoute(builder: (_) => CareNotificationScreen(initialId:id)));
    } catch (error) { debugPrint('[CarePush] event=route_failed type=${error.runtimeType}'); }
    finally { _openingCare = false; }
  }
  static void _open(dynamic id) {
    if (id is! String || !RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(id)) return;
    _pendingAlert = id;
    unawaited(_route());
  }
  static Future<void> _route() async {
    if (_opening) return;
    _opening = true;
    try {
      // Allow the existing app startup/auth navigation to settle.
      await Future<void>.delayed(const Duration(seconds: 2));
      final id = _pendingAlert;
      if (id == null || _db.auth.currentUser == null || navigator.currentState == null) return;
      if (!await _canRead(id) || _pendingAlert != id) return;
      _pendingAlert = null;
      navigator.currentState?.push(MaterialPageRoute(builder: (_) => SosInboxScreen(eventId:id)));
    } finally { _opening = false; }
  }
}


class SosInboxScreen extends StatefulWidget {
  final String? eventId;
  const SosInboxScreen({super.key, this.eventId});

  @override
  State<SosInboxScreen> createState() => _SosInboxScreenState();
}

class _SosInboxScreenState extends State<SosInboxScreen> {
  static const Color _navy = Color(0xFF17214A);
  static const Color _pink = Color(0xFFD91C78);
  static const Color _softPink = Color(0xFFFFF5F9);
  static const Color _lightBorder = Color(0xFFEFE3EA);
  static const Color _sosRed = Color(0xFFBC3A53);
  static const Color _softRed = Color(0xFFFDECEF);
  static const Color _locationPink = Color(0xFFF25DAA);
  static const Color _green = Color(0xFF268C4E);
  static const Color _softGreen = Color(0xFFEAF8EE);

  late Future<List<Map<String, dynamic>>> items;
  bool _autoOpened = false;

  @override
  void initState() {
    super.initState();
    items = load();
  }

  Future<List<Map<String, dynamic>>> load() async {
    final db = Supabase.instance.client;
    final query = db
        .from('notifications')
        .select('notification_id,read_at,acknowledged_at,created_at,sos_alert_id,title,message,sos_alerts(latitude,longitude,location,alert_date_time)')
        .eq('type', 'sos');
    final rows = widget.eventId == null
        ? await query.order('created_at', ascending: false)
        : await query.eq('sos_alert_id', widget.eventId!).order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> _markRead(String notificationId) async {
    try {
      await Supabase.instance.client
          .rpc('mark_notification_read', params: {'p_notification_id': notificationId});
    } catch (_) {
      debugPrint('[SOS] Mark read failed');
    }
  }

  Future<void> _openDetails(Map<String, dynamic> row) async {
    await _markRead(row['notification_id'].toString());
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _SosAlertDetailScreen(row: row),
      ),
    );
    if (mounted) setState(() => items = load());
  }

  String _formatTime(dynamic raw) {
    final date = DateTime.tryParse(raw?.toString() ?? '');
    if (date == null) return '--';
    final local = date.toLocal();
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final meridiem = local.hour < 12 ? 'AM' : 'PM';
    return '${local.day} ${months[local.month - 1]} ${local.year}, $hour:$minute $meridiem';
  }

  Widget _statusChip(bool acknowledged) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: acknowledged ? _softGreen : _softRed,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        acknowledged ? 'Acknowledged' : 'Awaiting response',
        style: TextStyle(
          color: acknowledged ? _green : _sosRed,
          fontWeight: FontWeight.w800,
          fontSize: 13,
        ),
      ),
    );
  }

  Widget _listTile(Map<String, dynamic> row) {
    final acknowledged = row['acknowledged_at'] != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: _lightBorder),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => _openDetails(row),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: _softRed,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Icon(
                    Icons.warning_amber_rounded,
                    color: _sosRed,
                    size: 34,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Emergency SOS',
                        style: TextStyle(
                          color: _navy,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      _statusChip(acknowledged),
                      const SizedBox(height: 14),
                      const Text(
                        'Your linked family member needs assistance.',
                        style: TextStyle(
                          color: _navy,
                          fontSize: 14,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          const Icon(Icons.access_time_rounded, size: 18, color: Color(0xFF8E8595)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _formatTime(row['created_at']),
                              style: const TextStyle(
                                color: Color(0xFF8E8595),
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(top: 8, left: 10),
                  child: Icon(
                    Icons.chevron_right_rounded,
                    color: Color(0xFF9B92A0),
                    size: 22,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFDF6FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        centerTitle: true,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: _navy),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Emergency SOS',
          style: TextStyle(
            color: _navy,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: items,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: TextButton(
                onPressed: () => setState(() => items = load()),
                child: const Text('Unable to load alerts. Retry'),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator(color: _pink));
          }
          final rows = snapshot.data!;
          if (widget.eventId != null && rows.isNotEmpty && !_autoOpened) {
            _autoOpened = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) unawaited(_openDetails(rows.first));
            });
          }
          return RefreshIndicator(
            color: _pink,
            onRefresh: () async {
              setState(() => items = load());
              await items;
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                if (rows.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 90),
                    child: Column(
                      children: const [
                        Icon(Icons.notifications_none_rounded, size: 56, color: Color(0xFFC5BBC6)),
                        SizedBox(height: 12),
                        Text(
                          'No SOS alerts available.',
                          style: TextStyle(
                            color: _navy,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  )
                else ...rows.map(_listTile),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SosAlertDetailScreen extends StatefulWidget {
  const _SosAlertDetailScreen({required this.row});
  final Map<String, dynamic> row;

  @override
  State<_SosAlertDetailScreen> createState() => _SosAlertDetailScreenState();
}

class _SosAlertDetailScreenState extends State<_SosAlertDetailScreen> {
  static const Color _navy = Color(0xFF17214A);
  static const Color _softPink = Color(0xFFFDF2F7);
  static const Color _lightBorder = Color(0xFFEFE3EA);
  static const Color _sosRed = Color(0xFFBC3A53);
  static const Color _softRed = Color(0xFFFDECEF);
  static const Color _locationPink = Color(0xFFF25DAA);
  static const Color _softLocation = Color(0xFFFFF0F8);
  static const Color _responsePink = Color(0xFFFF4AA5);
  static const Color _green = Color(0xFF268C4E);
  static const Color _softGreen = Color(0xFFEAF8EE);
  static const Color _muted = Color(0xFF8E8595);

  bool _busy = false;
  String? _errorText;
  late bool _acknowledged;

  Map<String, dynamic>? get _event => widget.row['sos_alerts'] as Map<String, dynamic>?;
  String get _notificationId => widget.row['notification_id'].toString();
  String get _alertId => widget.row['sos_alert_id'].toString();
  dynamic get _lat => _event?['latitude'];
  dynamic get _lng => _event?['longitude'];

  @override
  void initState() {
    super.initState();
    _acknowledged = widget.row['acknowledged_at'] != null;
  }

  String _formatTime(dynamic raw) {
    final date = DateTime.tryParse(raw?.toString() ?? '');
    if (date == null) return '--';
    final local = date.toLocal();
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final meridiem = local.hour < 12 ? 'AM' : 'PM';
    return '${local.day} ${months[local.month - 1]} ${local.year}, $hour:$minute $meridiem';
  }

  Future<void> _openMaps() async {
    if (_lat == null || _lng == null) return;
    try {
      final ok = await launchUrl(
        Uri.https('www.google.com', '/maps/dir/', {'api': '1', 'destination': '$_lat,$_lng'}),
        mode: LaunchMode.externalApplication,
      );
      if (!ok) throw StateError('Map unavailable');
    } catch (_) {
      if (!mounted) return;
      setState(() => _errorText = 'Unable to open Google Maps.');
    }
  }

  Future<void> _acknowledge() async {
    if (_busy || _acknowledged) return;
    setState(() {
      _busy = true;
      _errorText = null;
    });
    try {
      await SosPushService.acknowledge(_notificationId, _alertId);
      if (!mounted) return;
      setState(() {
        _acknowledged = true;
        _busy = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _errorText = 'Unable to confirm. Please retry.';
      });
    }
  }

  Widget _card({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _lightBorder),
      ),
      child: child,
    );
  }

  Widget _statusChip() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: _acknowledged ? _softGreen : _softRed,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        _acknowledged ? 'Acknowledged' : 'Awaiting response',
        style: TextStyle(
          color: _acknowledged ? _green : _sosRed,
          fontWeight: FontWeight.w800,
          fontSize: 13,
        ),
      ),
    );
  }

  Widget _sectionHeader({required IconData icon, required Color iconColor, required Color bg, required String title}) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Icon(icon, color: iconColor, size: 22),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: _navy,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final event = _event;
    final location = event?['location']?.toString().trim();
    final gpsText = (_lat == null || _lng == null)
        ? 'GPS unavailable'
        : 'GPS: ${_lat.toString()}, ${_lng.toString()}';

    return Scaffold(
      backgroundColor: _softPink,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: _navy),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Emergency SOS',
          style: TextStyle(
            color: _navy,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_errorText != null) ...[
                Text(_errorText!, style: const TextStyle(color: _sosRed, fontSize: 13)),
                const SizedBox(height: 8),
              ],
              _acknowledged
 ?                     Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      decoration: BoxDecoration(
                        color: _softGreen,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      alignment: Alignment.center,
                      child: const Text(
                        'SOS acknowledged',
                        style: TextStyle(
                          color: _green,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    )
 :                     SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _busy ? null : _acknowledge,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _responsePink,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        child: Text(_busy ? 'Confirming...' : 'Acknowledge SOS'),
                      ),
                    ),
              const SizedBox(height: 5),
              Text(
                _acknowledged ? 'Receipt confirmed.' : 'Confirm that you received this alert.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: _muted, fontSize: 11),
              ),
            ],
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          children: [
            _card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionHeader(
                    icon: Icons.warning_amber_rounded,
                    iconColor: _sosRed,
                    bg: _softRed,
                    title: 'Emergency SOS',
                  ),
                  const SizedBox(height: 8),
                  _statusChip(),
                  const SizedBox(height: 8),
                  const Text(
                    'Your linked family member needs assistance.',
                    style: TextStyle(
                      color: _navy,
                      fontSize: 13,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.access_time_rounded, size: 20, color: _muted),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          _formatTime(event?['alert_date_time'] ?? widget.row['created_at']),
                          style: const TextStyle(
                            color: _muted,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionHeader(
                    icon: Icons.location_on_outlined,
                    iconColor: _locationPink,
                    bg: _softLocation,
                    title: 'Emergency location',
                  ),
                  const SizedBox(height: 18),
                  Text(
                    (location == null || location.isEmpty) ? 'Location unavailable' : location,
                    style: const TextStyle(
                      color: _navy,
                      fontSize: 15,
                      height: 1.65,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    gpsText,
                    style: const TextStyle(
                      color: _muted,
                      fontSize: 14,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: (_lat == null || _lng == null) ? null : _openMaps,
                      icon: const Icon(Icons.map_outlined),
                      label: const Text('Open Google Maps'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _navy,
                        side: const BorderSide(color: Color(0xFFD7D1DA)),
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

          ],
        ),
      ),
    );
  }
}
