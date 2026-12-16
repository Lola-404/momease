import '../services/admin_reporting_service.dart';

int _count(Object? value) {
  if (value is! num || value < 0 || value.toInt() != value) throw const FormatException('Invalid report count');
  return value.toInt();
}
class ReportMonth {
  final DateTime month;
  final List<int> counts;
  final Map<String,int> userRoles;
  ReportMonth(Map row): month=DateTime.parse(row['month'] as String), counts=[for(final key in ['users','physical','tele','confinement']) _count(row[key])], userRoles=Map<String,int>.unmodifiable((row['user_roles'] as Map).map((k,v)=>MapEntry(k.toString(),_count(v)))) {
    if(userRoles.values.fold<int>(0,(a,b)=>a+b)!=counts[0]) throw const FormatException('Invalid registration role totals');
  }
}
class ReportPackage {
  final String name;
  final int count;
  final List<int> monthly;
  ReportPackage(Map row): name=row['name'] as String, count=_count(row['n']), monthly=(row['monthly'] as List).map(_count).toList() {
    if(monthly.fold<int>(0,(a,b)=>a+b)!=count) throw const FormatException('Invalid package totals');
  }
}
class ReportPartner {
  final String name, status;
  final int count, simulated;
  final List<int> monthly;
  final List<ReportPackage> packages;
  ReportPartner(Map row): name=row['centre_name'] as String, status=row['status'] as String,
    count=_count(row['n']), simulated=_count(row['simulated']),
    monthly=(row['monthly'] as List).map(_count).toList(),
    packages=(row['packages'] as List).map((x)=>ReportPackage(x as Map)).toList() {
    if(packages.any((p)=>p.monthly.length!=monthly.length) || List.generate(monthly.length,(i)=>packages.fold<int>(0,(a,p)=>a+p.monthly[i])!=monthly[i]).any((x)=>x) || simulated>count || monthly.fold<int>(0,(a,b)=>a+b)!=count || packages.fold<int>(0,(a,b)=>a+b.count)!=count) {
      throw const FormatException('Invalid partner totals');
    }
  }
}
class AdminReport {
  final DateTime start, end, generated;
  final int totalUsers;
  final List<ReportMonth> months;
  final List<ReportPartner> partners;
  int get eligiblePartners=>partners.fold<int>(0,(a,b)=>a+b.count);
  int get simulatedPartners=>partners.fold<int>(0,(a,b)=>a+b.simulated);
  final Map<String,int> roles;
  final List<Map<String,dynamic>> statuses;
  AdminReport(Map<String,dynamic> row): start=DateTime.parse(row['period_start'] as String), end=DateTime.parse(row['period_end'] as String), generated=DateTime.parse(row['generated_at'] as String), totalUsers=_count(row['total_users']), months=(row['months'] as List).map((x)=>ReportMonth(x as Map)).toList(), partners=(row['partners'] as List).map((x)=>ReportPartner(x as Map)).toList(), roles=(row['roles'] as Map).map((k,v)=>MapEntry(k.toString(),_count(v))), statuses=(row['booking_statuses'] as List).map((x)=>Map<String,dynamic>.from(x as Map)).toList() {
    if(![1,3,6,12].contains(months.length)||end.isBefore(start)) throw const FormatException('Invalid report period');
    for(final r in statuses) { _count(r['n']); }
    if(partners.any((p)=>p.monthly.length!=months.length)||eligiblePartners!=total(3)) { throw const FormatException('Invalid partner period'); }
    if(statusCount(status:'confirmed')+statusCount(status:'completed')!=total(1)+total(2)) throw const FormatException('Inconsistent booking totals');
  }
  List<String> get registrationRoles {
    const preferred=['doctor','pregnant_woman','caregiver','confinement_provider','clinic_admin'];
    final keys={...preferred,...roles.keys,...months.expand((m)=>m.userRoles.keys)};
    return [...preferred,...(keys.difference(preferred.toSet()).toList()..sort())];
  }
  List<int> registrationSeries(String role)=>months.map((m)=>m.userRoles[role]??0).toList();
  List<int> series(int index)=>months.map((m)=>m.counts[index]).toList();
  int total(int index)=>series(index).fold(0,(a,b)=>a+b);
  int get bookings=>total(1)+total(2)+total(3);
  int statusCount({String? service,String? status})=>statuses.where((r)=>(service==null||r['service']==service)&&(status==null||r['status']==status)).fold<int>(0,(a,r)=>a+_count(r['n']));
  int get completed=>statusCount(status:'completed');
  int get cancelled=>statusCount(status:'cancelled');
}
class AdminReportingController {
  final _service=AdminReportingService();
  Future<AdminReport> load({int months=3}) async=>AdminReport(await _service.load(months:months));
}
