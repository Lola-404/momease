import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/care_notification_service.dart';
import '../screens/notifications/care_notification_screen.dart';

/// One badge per account; polling is a fallback when Realtime is unavailable.
class CareNotificationBell extends StatefulWidget {
  const CareNotificationBell({super.key, this.color = const Color(0xFFD91C78)});
  final Color color;
  @override State<CareNotificationBell> createState() => _CareNotificationBellState();
}
class _CareNotificationBellState extends State<CareNotificationBell> with WidgetsBindingObserver {
  final api = CareNotificationService();
  bool _unread = false, _loading = false, _again = false;
  Timer? _timer;
  RealtimeChannel? _channel;
  late final String? _uid;
  @override void initState() {
    super.initState();
    _uid = api.db.auth.currentUser?.id;
    WidgetsBinding.instance.addObserver(this);
    CareNotificationService.changes.addListener(_refresh);
    _refresh();
    _timer = Timer.periodic(const Duration(seconds:15),(_)=>_refresh());
    if (_uid != null) {
      try {
        final filter = PostgresChangeFilter(type:PostgresChangeFilterType.eq,column:'user_id',value:_uid);
        _channel = api.db.channel('care-bell-${identityHashCode(this)}')
          .onPostgresChanges(event:PostgresChangeEvent.all,schema:'public',table:'care_notifications',filter:filter,callback:(_)=>_refresh())
          .onPostgresChanges(event:PostgresChangeEvent.all,schema:'public',table:'notifications',filter:filter,callback:(_)=>_refresh())
          .onPostgresChanges(event:PostgresChangeEvent.all,schema:'public',table:'tele_notifications',filter:filter,callback:(_)=>_refresh())
          .subscribe();
      } catch (_) { debugPrint('[CareInbox] event=realtime_unavailable'); }
    }
  }
  @override void didChangeAppLifecycleState(AppLifecycleState state) {if(state==AppLifecycleState.resumed)_refresh();}
  Future<void> _refresh() async {
    if (!mounted || api.db.auth.currentUser?.id != _uid) return;
    if (_loading) {_again=true;return;}
    _loading=true;
    try {final value=await api.hasUnread();if(mounted&&api.db.auth.currentUser?.id==_uid)setState(()=>_unread=value);}
    catch (_) { /* Keep last known badge when network is unavailable. */ }
    finally {_loading=false;if(_again){_again=false;unawaited(_refresh());}}
  }
  @override void dispose() {
    _timer?.cancel();
    CareNotificationService.changes.removeListener(_refresh);
    WidgetsBinding.instance.removeObserver(this);
    if(_channel!=null) unawaited(api.db.removeChannel(_channel!));
    super.dispose();
  }
  @override Widget build(BuildContext context)=>SizedBox(width:32,height:32,child:Stack(clipBehavior:Clip.none,children:[
    IconButton(padding:EdgeInsets.zero,splashRadius:20,tooltip:'Notifications',icon:Icon(Icons.notifications_none_rounded,color:widget.color,size:23),onPressed:()async{
      await Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>const CareNotificationScreen()));
      if(mounted)await _refresh();
    }),
    if(_unread) const Positioned(right:2,top:1,child:IgnorePointer(child:DecoratedBox(decoration:BoxDecoration(color:Color(0xFFE53935),shape:BoxShape.circle),child:SizedBox(width:8,height:8)))),
  ]));
}
