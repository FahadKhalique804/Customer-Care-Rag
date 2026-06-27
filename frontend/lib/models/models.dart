class Citation {
  final int sourceNum;
  final String documentName;
  final int page;
  final String section;

  Citation({
    required this.sourceNum,
    required this.documentName,
    required this.page,
    required this.section,
  });

  factory Citation.fromJson(Map<String, dynamic> json) {
    return Citation(
      sourceNum: json['source_num'] ?? 0,
      documentName: json['document_name'] ?? 'Unknown',
      page: json['page'] ?? 1,
      section: json['section'] ?? 'General',
    );
  }
}

class MessageModel {
  final String id;
  final String role; // 'user' or 'assistant'
  String content;
  final double? confidence;
  final String? language;
  String? rating; // 'up', 'down', or null
  final DateTime timestamp;
  final List<Citation>? citations;
  final bool isStreaming;
  final bool escalate;

  MessageModel({
    required this.id,
    required this.role,
    required this.content,
    this.confidence,
    this.language,
    this.rating,
    required this.timestamp,
    this.citations,
    this.isStreaming = false,
    this.escalate = false,
  });

  factory MessageModel.fromJson(Map<String, dynamic> json) {
    List<Citation>? cits;
    if (json['citations'] != null) {
      cits = (json['citations'] as List)
          .map((item) => Citation.fromJson(item))
          .toList();
    }
    
    // Server confidence might be 0-100. Let's make sure it handles double/int safely
    double? confVal;
    if (json['confidence'] != null) {
      confVal = (json['confidence'] as num).toDouble();
    }

    return MessageModel(
      id: json['id'] ?? '',
      role: json['role'] ?? 'user',
      content: json['content'] ?? '',
      confidence: confVal,
      language: json['language'],
      rating: json['rating'],
      timestamp: json['timestamp'] != null 
          ? DateTime.parse(json['timestamp']) 
          : DateTime.now(),
      citations: cits,
      isStreaming: false,
      escalate: json['escalate'] ?? false,
    );
  }
}

class DocumentModel {
  final int id;
  final String fileName;
  final String fileType;
  final int size;
  final DateTime createdAt;

  DocumentModel({
    required this.id,
    required this.fileName,
    required this.fileType,
    required this.size,
    required this.createdAt,
  });

  factory DocumentModel.fromJson(Map<String, dynamic> json) {
    return DocumentModel(
      id: json['id'],
      fileName: json['file_name'],
      fileType: json['file_type'],
      size: json['size'],
      createdAt: json['created_at'] != null 
          ? DateTime.parse(json['created_at']) 
          : DateTime.now(),
    );
  }

  String get formattedSize {
    if (size < 1024) return '$size B';
    if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(1)} KB';
    return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
