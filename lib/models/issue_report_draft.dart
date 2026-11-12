import 'dart:typed_data';

class IssueReportDraft {
  String category;
  String description;
  String landmark;
  String address;
  String photoLabel;
  Uint8List? photoBytes;
  IssueReportDraft({
    required this.category,
    this.description = '',
    this.landmark = '',
    this.address = '',
    this.photoLabel = '',
    this.photoBytes,
  });
}
