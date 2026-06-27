import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';
import 'package:customer_support_rag/models/models.dart';
import 'package:customer_support_rag/services/api.dart';

class ChatProvider extends ChangeNotifier {
  List<MessageModel> _messages = [];
  List<Map<String, dynamic>> _sessions = [];
  String? _currentSessionId;
  bool _isStreaming = false;
  bool _isEscalated = false;
  Map<String, dynamic>? _ticketSummary;
  String? _errorMessage;

  List<MessageModel> get messages => _messages;
  List<Map<String, dynamic>> get sessions => _sessions;
  String? get currentSessionId => _currentSessionId;
  bool get isStreaming => _isStreaming;
  bool get isEscalated => _isEscalated;
  Map<String, dynamic>? get ticketSummary => _ticketSummary;
  String? get errorMessage => _errorMessage;

  ChatProvider() {
    _initSession();
  }

  void _initSession() {
    _currentSessionId = const Uuid().v4();
    _messages = [];
    _isEscalated = false;
    _ticketSummary = null;
    _errorMessage = null;
    loadSessions();
  }

  /// Reset and start a fresh session
  void createNewSession() {
    _initSession();
    notifyListeners();
  }

  /// Fetch all sessions from history API
  Future<void> loadSessions() async {
    try {
      final response = await http.get(Uri.parse(Api.history));
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        _sessions = List<Map<String, dynamic>>.from(data);
        notifyListeners();
      } else {
        print("Failed to load sessions: ${response.statusCode}");
      }
    } catch (e) {
      print("Error loading sessions: $e");
    }
  }

  /// Selects a historical session and loads its messages
  Future<void> selectSession(String sessionId) async {
    _currentSessionId = sessionId;
    _isStreaming = false;
    _isEscalated = false;
    _ticketSummary = null;
    _errorMessage = null;
    _messages = [];
    notifyListeners();

    try {
      final url = Uri.parse(Api.history).replace(queryParameters: {'session_id': sessionId});
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        _messages = data.map((item) => MessageModel.fromJson(item)).toList();
        
        // Check if any assistant response recommended escalation
        _isEscalated = _messages.any((msg) => msg.escalate);
        if (_isEscalated) {
          fetchTicketSummary(sessionId);
        }
        notifyListeners();
      } else {
        throw Exception('Failed to load conversation: ${response.statusCode}');
      }
    } catch (e) {
      _errorMessage = "Failed to load conversation: $e";
      notifyListeners();
    }
  }

  /// Sends a message and streams the assistant response using SSE
  Future<void> sendMessage(String query) async {
    if (query.trim().isEmpty || _isStreaming) return;

    _errorMessage = null;
    
    // 1. Add User Message immediately
    final userMsgId = const Uuid().v4();
    final userMsg = MessageModel(
      id: userMsgId,
      role: 'user',
      content: query,
      timestamp: DateTime.now(),
    );
    _messages.add(userMsg);
    
    // 2. Add placeholder Assistant Message that will stream
    final assistantMsgId = const Uuid().v4();
    final assistantMsg = MessageModel(
      id: assistantMsgId,
      role: 'assistant',
      content: '',
      timestamp: DateTime.now(),
      isStreaming: true,
    );
    _messages.add(assistantMsg);
    
    _isStreaming = true;
    notifyListeners();

    // 3. Connect to Chat Stream Endpoint (SSE)
    final client = http.Client();
    final request = http.Request('POST', Uri.parse(Api.chat));
    request.headers['Content-Type'] = 'application/json';
    request.body = jsonEncode({
      'session_id': _currentSessionId!,
      'query': query,
    });

    try {
      final response = await client.send(request);
      if (response.statusCode != 200) {
        throw Exception('Server error: ${response.statusCode}');
      }

      // Read SSE stream line by line
      final stream = response.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter());

      await for (final line in stream) {
        if (line.startsWith('data: ')) {
          final dataStr = line.substring(6).trim();
          if (dataStr == 'end') continue;
          
          try {
            final data = jsonDecode(dataStr);
            final idx = _messages.indexWhere((m) => m.id == assistantMsgId);
            
            if (idx != -1) {
              if (data['type'] == 'content') {
                _messages[idx].content += data['delta'];
                notifyListeners();
              } else if (data['type'] == 'metadata') {
                final double confidence = (data['confidence'] as num).toDouble();
                final bool escalate = data['escalate'] ?? false;
                
                List<Citation> cits = [];
                if (data['citations'] != null) {
                  cits = (data['citations'] as List)
                      .map((item) => Citation.fromJson(item))
                      .toList();
                }

                _messages[idx] = MessageModel(
                  id: assistantMsgId,
                  role: 'assistant',
                  content: _messages[idx].content,
                  confidence: confidence,
                  escalate: escalate,
                  citations: cits,
                  timestamp: DateTime.now(),
                  isStreaming: false,
                );

                if (escalate) {
                  _isEscalated = true;
                  fetchTicketSummary(_currentSessionId!);
                }
                notifyListeners();
              } else if (data['type'] == 'error') {
                throw Exception(data['content']);
              }
            }
          } catch (e) {
            // Heartbeats or malformed JSON
          }
        }
      }
    } catch (e) {
      _errorMessage = e.toString();
      final idx = _messages.indexWhere((m) => m.id == assistantMsgId);
      if (idx != -1) {
        _messages[idx] = MessageModel(
          id: assistantMsgId,
          role: 'assistant',
          content: _messages[idx].content + "\n\n*(Error: $e)*",
          timestamp: DateTime.now(),
          isStreaming: false,
        );
      }
      notifyListeners();
    } finally {
      client.close();
      _isStreaming = false;
      notifyListeners();
      loadSessions();
    }
  }

  /// Submits user feedback (thumbs up / thumbs down) for a message
  Future<void> rateMessage(String messageId, String rating) async {
    try {
      // Optimistic UI update
      final idx = _messages.indexWhere((m) => m.id == messageId);
      if (idx != -1) {
        _messages[idx].rating = rating;
        notifyListeners();
      }
      
      final response = await http.post(
        Uri.parse(Api.feedback),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'message_id': messageId,
          'rating': rating,
        }),
      );

      if (response.statusCode != 200) {
        print("Failed to save feedback: ${response.statusCode}");
      }
    } catch (e) {
      print("Error saving feedback: $e");
    }
  }

  /// Fetch Ticket Summary for escalation
  Future<void> fetchTicketSummary(String sessionId) async {
    try {
      final response = await http.post(
        Uri.parse(Api.summarize),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'session_id': sessionId}),
      );

      if (response.statusCode == 200) {
        _ticketSummary = jsonDecode(response.body);
        notifyListeners();
      } else {
        print("Failed to summarize ticket: ${response.statusCode}");
      }
    } catch (e) {
      print("Error summarizing ticket: $e");
    }
  }
}
