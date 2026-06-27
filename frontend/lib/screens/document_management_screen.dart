import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:file_picker/file_picker.dart';
import 'package:customer_support_rag/models/models.dart';
import 'package:customer_support_rag/services/api.dart';
import 'package:customer_support_rag/themes/app_theme.dart';

class DocumentManagementScreen extends StatefulWidget {
  const DocumentManagementScreen({super.key});

  @override
  State<DocumentManagementScreen> createState() => _DocumentManagementScreenState();
}

class _DocumentManagementScreenState extends State<DocumentManagementScreen> {
  List<DocumentModel> _documents = [];
  bool _isLoading = false;
  bool _isUploading = false;
  String _uploadStatus = '';

  @override
  void initState() {
    super.initState();
    _loadDocuments();
  }

  /// Lists all documents currently indexed in the system
  Future<void> _loadDocuments() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final response = await http.get(Uri.parse(Api.documents));
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        setState(() {
          _documents = data.map((item) => DocumentModel.fromJson(item)).toList();
        });
      } else {
        throw Exception('Failed to load documents: ${response.statusCode}');
      }
    } catch (e) {
      _showSnackBar('Failed to load documents: $e', isError: true);
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  /// Handles document uploading & indexing
  Future<void> _pickAndUploadDocument() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'md', 'txt', 'faq', 'docx'],
        withData: true,
      );

      if (result == null || result.files.isEmpty) return;

      final file = result.files.first;
      final bytes = file.bytes;
      final fileName = file.name;

      if (bytes == null) {
        _showSnackBar('Could not read file bytes.', isError: true);
        return;
      }

      setState(() {
        _isUploading = true;
        _uploadStatus = 'Uploading file $fileName...';
      });

      // 1. Upload file using Multipart Request
      final request = http.MultipartRequest('POST', Uri.parse(Api.upload));
      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: fileName,
        ),
      );

      final streamedResponse = await request.send();
      final uploadResponse = await http.Response.fromStream(streamedResponse);

      if (uploadResponse.statusCode != 200) {
        final error = jsonDecode(uploadResponse.body);
        throw Exception(error['detail'] ?? 'Failed to upload document');
      }

      final uploadResData = jsonDecode(uploadResponse.body);
      final serverTempPath = uploadResData['temp_file_path'] ?? fileName;

      setState(() {
        _uploadStatus = 'Parsing & Indexing (Docling + Embeddings)...';
      });

      // 2. Index file
      final indexResponse = await http.post(
        Uri.parse(Api.index),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'file_name': serverTempPath}),
      );

      if (indexResponse.statusCode != 200) {
        final error = jsonDecode(indexResponse.body);
        throw Exception(error['detail'] ?? 'Failed to index document');
      }

      _showSnackBar('Document "$fileName" uploaded and indexed successfully!');
      _loadDocuments();
    } catch (e) {
      _showSnackBar('Failed to process document: $e', isError: true);
    } finally {
      setState(() {
        _isUploading = false;
        _uploadStatus = '';
      });
    }
  }

  /// Deletes a document by ID
  Future<void> _deleteDocument(DocumentModel doc) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Document'),
        content: Text('Are you sure you want to delete "${doc.fileName}"? This will remove its vectors from search.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppTheme.accentEscalation),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final response = await http.delete(Uri.parse(Api.deleteDocument(doc.id)));
      if (response.statusCode == 200) {
        _showSnackBar('Document deleted successfully.');
        _loadDocuments();
      } else {
        final error = jsonDecode(response.body);
        throw Exception(error['detail'] ?? 'Failed to delete document');
      }
    } catch (e) {
      _showSnackBar('Failed to delete document: $e', isError: true);
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppTheme.accentEscalation : AppTheme.accentConfidence,
      ),
    );
  }

  IconData _getFileIcon(String type) {
    switch (type.toLowerCase()) {
      case 'pdf':
        return Icons.picture_as_pdf_rounded;
      case 'md':
      case 'markdown':
        return Icons.markdown_copy_rounded;
      case 'txt':
      case 'text':
        return Icons.description_rounded;
      default:
        return Icons.article_rounded;
    }
  }

  Color _getFileColor(String type) {
    switch (type.toLowerCase()) {
      case 'pdf':
        return Colors.red.shade600;
      case 'md':
        return Colors.blue.shade600;
      case 'txt':
        return Colors.grey.shade600;
      default:
        return Colors.teal.shade600;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Document Center'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _isLoading || _isUploading ? null : _loadDocuments,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _isLoading || _isUploading ? null : _pickAndUploadDocument,
        icon: const Icon(Icons.upload_file_rounded),
        label: const Text('Upload Document'),
      ),
      body: Stack(
        children: [
          _isLoading && _documents.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : _documents.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.cloud_off_rounded,
                            size: 64,
                            color: theme.colorScheme.onBackground.withOpacity(0.3),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'No documents indexed',
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: theme.colorScheme.onBackground.withOpacity(0.5),
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text('Upload FAQs or manuals to populate your RAG database.'),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.only(left: 20.0, right: 20.0, top: 16.0, bottom: 80.0),
                      itemCount: _documents.length,
                      itemBuilder: (context, index) {
                        final doc = _documents[index];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: ListTile(
                            leading: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: _getFileColor(doc.fileType).withOpacity(0.1),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                _getFileIcon(doc.fileType),
                                color: _getFileColor(doc.fileType),
                              ),
                            ),
                            title: Text(
                              doc.fileName,
                              style: const TextStyle(fontWeight: FontWeight.bold),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              '${doc.formattedSize} • Indexed ${doc.createdAt.day}/${doc.createdAt.month}/${doc.createdAt.year}',
                            ),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline_rounded),
                              color: AppTheme.accentEscalation,
                              onPressed: () => _deleteDocument(doc),
                            ),
                          ),
                        );
                      },
                    ),

          if (_isUploading)
            Container(
              color: Colors.black.withOpacity(0.6),
              child: Center(
                child: Card(
                  margin: const EdgeInsets.symmetric(horizontal: 40),
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 20),
                        Text(
                          _uploadStatus,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
