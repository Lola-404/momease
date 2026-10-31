class HealthRecord {
  final String id, userId, title, recordType, filePath, fileName;
  final String? notes;
  final DateTime? checkupDate;
  final DateTime createdAt;
  final int fileSize;

  const HealthRecord({required this.id, required this.userId, required this.title,
    required this.recordType, required this.filePath, required this.fileName,
    required this.fileSize, required this.createdAt, this.notes, this.checkupDate});

  factory HealthRecord.fromJson(Map<String, dynamic> json) => HealthRecord(
    id: json['id'] as String,
    userId: json['user_id'] as String,
    title: json['title'] as String,
    recordType: (json['record_type'] as String?) ?? 'Other',
    filePath: json['file_path'] as String,
    fileName: json['file_name'] as String,
    fileSize: (json['file_size'] as num).toInt(),
    notes: json['notes'] as String?,
    checkupDate: json['checkup_date'] == null ? null : DateTime.tryParse(json['checkup_date'].toString()),
    createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
  );
  bool get isPdf => filePath.toLowerCase().endsWith('.pdf');
}
