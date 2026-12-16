import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Admin user directory. The existing database RPC remains the authority for
/// account status changes; this screen only changes presentation.
class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  static const _navy = Color(0xFF17214A);
  static const _pink = Color(0xFFD91C78);
  static const _lightPink = Color(0xFFFFF0F7);
  static const _muted = Color(0xFF807A88);
  static const _border = Color(0xFFF0E9EF);
  static const _background = Color(0xFFFCFAFC);
  final _db = Supabase.instance.client;
  final _search = TextEditingController();
  final _roles = const [
    'All', 'pregnant_woman', 'caregiver', 'doctor',
    'clinic_admin', 'confinement_provider',
  ];
  String _role = 'All';
  String _status = 'All';
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _users = [];
  final Set<String> _updating = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() { _loading = true; _error = null; });
    try {
      final rows = await _db.from('user_accounts')
          .select('user_id,full_name,email,role,status,avatar_url')
          .order('full_name', ascending: true);
      if (!mounted) return;
      setState(() {
        _users = List<Map<String, dynamic>>.from(rows);
        _loading = false;
      });
      debugPrint('[AdminUsers] event=loaded count=${_users.length}');
    } catch (error) {
      debugPrint('[AdminUsers] event=load_failed type=${error.runtimeType}');
      if (mounted) {
        setState(() {
        _loading = false;
        _error = 'Unable to load users. Check administrator permissions.';
      });
      }
    }
  }

  String _label(String role) => switch (role) {
    'pregnant_woman' => 'Pregnant Woman',
    'caregiver' => 'Caregiver',
    'doctor' => 'Doctor',
    'clinic_admin' => 'Clinic Admin',
    'confinement_provider' => 'Confinement Provider',
    _ => role,
  };

  IconData _roleIcon(String role) => switch (role) {
    'pregnant_woman' => Icons.pregnant_woman_rounded,
    'caregiver' => Icons.volunteer_activism_outlined,
    'doctor' => Icons.medical_services_outlined,
    'clinic_admin' => Icons.admin_panel_settings_outlined,
    'confinement_provider' => Icons.home_work_outlined,
    _ => Icons.person_outline_rounded,
  };

  Future<void> _changeStatus(Map<String, dynamic> user) async {
    final id = user['user_id']?.toString();
    if (id == null || _updating.contains(id)) return;
    final currentStatus = user['status']?.toString() ?? 'active';
    final next = currentStatus == 'active' ? 'inactive' : 'active';
    final action = next == 'inactive' ? 'Deactivate' : 'Reactivate';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Row(children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: _lightPink, borderRadius: BorderRadius.circular(12)),
            child: Icon(next == 'inactive' ? Icons.person_off_outlined : Icons.person_add_alt_1_outlined, color: _pink),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text('$action Account', style: const TextStyle(color: _navy, fontSize: 18, fontWeight: FontWeight.w800))),
        ]),
        content: Text('Are you sure you want to $action this account?', style: const TextStyle(color: _muted, height: 1.5)),
        actionsPadding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel', style: TextStyle(color: _muted))),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: _pink, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11))),
            child: Text(action),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _updating.add(id));
    try {
      await _db.rpc('admin_set_user_status', params: {
        'p_target_user_id': id,
        'p_new_status': next,
      });
      debugPrint('[AdminUsers] event=status_changed status=$next');
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text('Account ${next == 'active' ? 'reactivated' : 'deactivated'} successfully.'),
      ));
      }
    } catch (error) {
      debugPrint('[AdminUsers] event=status_change_failed type=${error.runtimeType}');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text('Unable to change account status. Check permissions.'),
      ));
      }
    } finally {
      if (mounted) setState(() => _updating.remove(id));
    }
  }

  Widget _filter({required String label, required String value,
    required List<String> options, required ValueChanged<String?> onChanged,
    required String Function(String) format}) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(padding: const EdgeInsets.only(left: 2, bottom: 7), child: Text(label,
          style: const TextStyle(color: _navy, fontWeight: FontWeight.w700, fontSize: 12))),
      DropdownButtonFormField<String>(
        initialValue: value,
        isExpanded: true,
        icon: const Icon(Icons.keyboard_arrow_down_rounded, color: _muted),
        style: const TextStyle(color: _navy, fontSize: 12, fontWeight: FontWeight.w600),
        dropdownColor: Colors.white,
        decoration: InputDecoration(
          filled: true, fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: _border)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: _border)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: _pink)),
        ),
        items: options.map((r) => DropdownMenuItem(value: r, child: Text(format(r), maxLines: 1, overflow: TextOverflow.ellipsis))).toList(),
        onChanged: onChanged,
      ),
    ]);
  }

  Widget _statusBadge(String status) {
    final active = status == 'active';
    final color = active ? const Color(0xFF28875D) : const Color(0xFFB36B27);
    final bg = active ? const Color(0xFFEAF7EF) : const Color(0xFFFFF3E5);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 5, height: 5, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 5),
        Text(status.isEmpty ? 'Unknown' : '${status[0].toUpperCase()}${status.substring(1)}',
          style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w700)),
      ]),
    );
  }

  Widget _userCard(Map<String, dynamic> user, String? ownId) {
    final id = user['user_id']?.toString() ?? '';
    final role = user['role']?.toString() ?? '';
    final status = user['status']?.toString() ?? 'active';
    final name = user['full_name']?.toString().trim() ?? '';
    final email = user['email']?.toString() ?? '';
    final avatar = user['avatar_url']?.toString() ?? '';
    final busy = _updating.contains(id);
    final canToggle = id != ownId && role != 'clinic_admin' && status != 'pending' && !busy;
    final active = status == 'active';
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border),
        boxShadow: [BoxShadow(color: const Color(0xFF6E4060).withValues(alpha: 0.035), blurRadius: 15, offset: const Offset(0, 4))],
      ),
      child: Column(children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 49, height: 49,
            clipBehavior: Clip.antiAlias,
            decoration: const BoxDecoration(color: _lightPink, shape: BoxShape.circle),
            child: avatar.isNotEmpty
                ? Image.network(avatar, fit: BoxFit.cover, errorBuilder: (_, _, _) => Icon(_roleIcon(role), color: _pink, size: 24))
                : Icon(_roleIcon(role), color: _pink, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name.isEmpty ? 'Unnamed User' : name, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: _navy, fontWeight: FontWeight.w800, fontSize: 14)),
            const SizedBox(height: 4),
            Text(email, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: _muted, fontSize: 11.5)),
            const SizedBox(height: 10),
            Wrap(spacing: 7, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(color: _lightPink, borderRadius: BorderRadius.circular(20)),
                child: Text(_label(role), style: const TextStyle(color: _pink, fontSize: 10, fontWeight: FontWeight.w700)),
              ),
              _statusBadge(status),
            ]),
          ])),
        ]),
        if (canToggle || busy) ...[
          const SizedBox(height: 12),
          const Divider(height: 1, color: _border),
          const SizedBox(height: 10),
          Align(alignment: Alignment.centerRight, child: busy
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: _pink, strokeWidth: 2))
              : TextButton.icon(
                  onPressed: () => _changeStatus(user),
                  style: TextButton.styleFrom(
                    foregroundColor: active ? const Color(0xFFBA465D) : const Color(0xFF268657),
                    backgroundColor: active ? const Color(0xFFFFF1F3) : const Color(0xFFEAF7EF),
                    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: Icon(active ? Icons.person_off_outlined : Icons.person_add_alt_1_outlined, size: 16),
                  label: Text(active ? 'Deactivate' : 'Activate', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11)),
                )),
        ],
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = _search.text.trim().toLowerCase();
    final visible = _users.where((u) {
      final role = u['role']?.toString() ?? '';
      final status = u['status']?.toString() ?? '';
      final name = u['full_name']?.toString().toLowerCase() ?? '';
      final email = u['email']?.toString().toLowerCase() ?? '';
      return (_role == 'All' || _role == role) &&
          (_status == 'All' || _status == status) &&
          (q.isEmpty || name.contains(q) || email.contains(q));
    }).toList();
    final ownId = _db.auth.currentUser?.id;
    final activeCount = _users.where((u) => u['status'] == 'active').length;
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        foregroundColor: _navy,
        elevation: 0,
        centerTitle: true,
        title: const Text('User Management', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: _navy)),
        leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 19), onPressed: () => Navigator.maybePop(context)),
        actions: [IconButton(tooltip: 'Refresh users', onPressed: _loading ? null : _load,
          icon: const Icon(Icons.refresh_rounded, size: 22, color: _pink))],
      ),
      body: SafeArea(child: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: Column(children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(20, 15, 20, 18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Manage your community', style: TextStyle(color: _navy, fontWeight: FontWeight.w800, fontSize: 17)),
              const SizedBox(height: 4),
              const Text('View members and manage account access.', style: TextStyle(color: _muted, fontSize: 12)),
              const SizedBox(height: 16),
              Row(children: [
                Expanded(child: _summaryTile('Total Users', '${_users.length}', Icons.people_outline_rounded)),
                const SizedBox(width: 10),
                Expanded(child: _summaryTile('Active Users', '$activeCount', Icons.verified_user_outlined)),
              ]),
              const SizedBox(height: 17),
              TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                style: const TextStyle(color: _navy, fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'Search by name or email',
                  hintStyle: const TextStyle(color: _muted, fontSize: 13),
                  prefixIcon: const Icon(Icons.search_rounded, color: _pink, size: 21),
                  suffixIcon: _search.text.isEmpty ? null : IconButton(
                    icon: const Icon(Icons.close_rounded, color: _muted, size: 18),
                    onPressed: () { _search.clear(); setState(() {}); },
                  ),
                  filled: true, fillColor: _background,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: _border)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: _border)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: _pink)),
                ),
              ),
              const SizedBox(height: 13),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: _filter(label: 'Role', value: _role, options: _roles,
                  format: (r) => r == 'All' ? 'All Roles' : _label(r),
                  onChanged: (v) { if (v != null) setState(() => _role = v); })),
                const SizedBox(width: 10),
                Expanded(child: _filter(label: 'Status', value: _status,
                  options: const ['All', 'active', 'inactive', 'pending'],
                  format: (s) => s == 'All' ? 'All Statuses' : '${s[0].toUpperCase()}${s.substring(1)}',
                  onChanged: (v) { if (v != null) setState(() => _status = v); })),
              ]),
            ]),
          ),
          Expanded(child: _loading
              ? const Center(child: CircularProgressIndicator(color: _pink))
              : _error != null
                  ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.cloud_off_outlined, color: _pink, size: 40),
                      const SizedBox(height: 12),
                      Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: _muted)),
                      const SizedBox(height: 10),
                      TextButton(onPressed: _load, child: const Text('Try Again')),
                    ])))
                  : RefreshIndicator(
                      onRefresh: _load,
                      color: _pink,
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
                        itemCount: visible.isEmpty ? 2 : visible.length + 1,
                        itemBuilder: (context, index) {
                          if (index == 0) {
                            return Padding(
                            padding: const EdgeInsets.only(bottom: 13),
                            child: Row(children: [
                              const Text('All Members', style: TextStyle(color: _navy, fontSize: 15, fontWeight: FontWeight.w800)),
                              const SizedBox(width: 8),
                              Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                decoration: BoxDecoration(color: _lightPink, borderRadius: BorderRadius.circular(20)),
                                child: Text('${visible.length}', style: const TextStyle(color: _pink, fontSize: 11, fontWeight: FontWeight.w800))),
                            ]),
                          );
                          }
                          if (visible.isEmpty) {
                            return const Padding(
                            padding: EdgeInsets.only(top: 65),
                            child: Column(children: [
                              Icon(Icons.manage_search_rounded, size: 44, color: _muted),
                              SizedBox(height: 10),
                              Text('No users found', style: TextStyle(color: _navy, fontWeight: FontWeight.w700)),
                              SizedBox(height: 5),
                              Text('Try adjusting your search or filters.', style: TextStyle(color: _muted, fontSize: 12)),
                            ]),
                          );
                          }
                          return Padding(padding: const EdgeInsets.only(bottom: 11), child: _userCard(visible[index - 1], ownId));
                        },
                      ),
                    )),
        ]),
      ))),
    );
  }

  Widget _summaryTile(String label, String value, IconData icon) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
    decoration: BoxDecoration(color: _lightPink, borderRadius: BorderRadius.circular(14)),
    child: Row(children: [
      Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
        child: Icon(icon, color: _pink, size: 19)),
      const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _muted, fontSize: 10)),
        const SizedBox(height: 3),
        Text(value, style: const TextStyle(color: _navy, fontSize: 19, fontWeight: FontWeight.w800)),
      ])),
    ]),
  );
}
