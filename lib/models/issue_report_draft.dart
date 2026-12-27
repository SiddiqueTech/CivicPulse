import 'dart:typed_data';

class IssueReportDraft {
  String category;
  String description;
  String landmark;
  String address;
  String photoLabel;
  Uint8List? photoBytes;
  double? latitude;
  double? longitude;
  IssueReportDraft({
    required this.category,
    this.description = '',
    this.landmark = '',
    this.address = '',
    this.photoLabel = '',
    this.photoBytes,
    this.latitude,
    this.longitude,
  });
}
