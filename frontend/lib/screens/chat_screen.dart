import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:customer_support_rag/providers/chat_provider.dart';
import 'package:customer_support_rag/providers/settings_provider.dart';
import 'package:customer_support_rag/widgets/chat_bubble.dart';
import 'package:customer_support_rag/screens/document_management_screen.dart';
import 'package:customer_support_rag/screens/settings_screen.dart';
import 'package:customer_support_rag/themes/app_theme.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  void _sendMessage() {
    final text = _inputController.text.trim();
    if (text.isEmpty) return;

    final chatProvider = Provider.of<ChatProvider>(context, listen: false);
    chatProvider.sendMessage(text);
    _inputController.clear();
    
    // Scroll to bottom after frame rendering
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
  }

  void _openEscalationSummary(BuildContext context, Map<String, dynamic>? summary) {
    if (summary == null) return;
    
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.assignment_ind_rounded, color: AppTheme.accentEscalation),
            SizedBox(width: 8),
            Text('Escalated Ticket Summary'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSummaryField('Issue Description', summary['Issue'] ?? 'N/A'),
            const SizedBox(height: 12),
            _buildSummaryField('Troubleshooting Steps Done', summary['Troubleshooting'] ?? 'N/A'),
            const SizedBox(height: 12),
            _buildSummaryField('Recommended Resolution', summary['Resolution'] ?? 'N/A'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryField(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            color: Colors.grey,
            letterSpacing: 1.0,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.04),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            value,
            style: const TextStyle(fontSize: 13, height: 1.3),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final chatProvider = Provider.of<ChatProvider>(context);
    final settingsProvider = Provider.of<SettingsProvider>(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    // Trigger scroll-to-bottom on stream update
    if (chatProvider.isStreaming) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
    }

    // Responsive design flags
    final double screenWidth = MediaQuery.of(context).size.width;
    final bool isWideScreen = screenWidth > 800;

    // Sidebar Widget (Unified for drawer and desktop pane)
    Widget buildSidebar() {
      return Container(
        color: isDark ? const Color(0xFF111827) : const Color(0xFFF3F4F6),
        child: Column(
          children: [
            // Sidebar Header
            Padding(
              padding: const EdgeInsets.all(20.0),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: theme.colorScheme.primary,
                    radius: 18,
                    child: const Icon(Icons.bolt, color: Colors.white, size: 20),
                  ),
                  const SizedBox(width: 10),
                  const Text(
                    'Support RAG',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
                  ),
                ],
              ),
            ),
            
            // New Session Button
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                  backgroundColor: theme.colorScheme.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () {
                  chatProvider.createNewSession();
                  if (!isWideScreen) Navigator.pop(context);
                },
                icon: const Icon(Icons.add_comment_rounded),
                label: const Text('New Conversation'),
              ),
            ),
            const SizedBox(height: 16),
            
            // Sessions List
            Expanded(
              child: ListView.builder(
                itemCount: chatProvider.sessions.length,
                itemBuilder: (context, index) {
                  final sess = chatProvider.sessions[index];
                  final isSelected = sess['session_id'] == chatProvider.currentSessionId;
                  
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 4.0),
                    child: Container(
                      decoration: BoxDecoration(
                        color: isSelected
                            ? theme.colorScheme.primary.withOpacity(0.1)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: ListTile(
                        dense: true,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        title: Text(
                          sess['title'] ?? 'New Conversation',
                          style: TextStyle(
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                            color: isSelected ? theme.colorScheme.primary : null,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          sess['created_at'].toString().split('T')[0],
                          style: const TextStyle(fontSize: 10),
                        ),
                        leading: Icon(
                          Icons.chat_bubble_outline_rounded,
                          size: 18,
                          color: isSelected ? theme.colorScheme.primary : null,
                        ),
                        onTap: () {
                          chatProvider.selectSession(sess['session_id']);
                          if (!isWideScreen) Navigator.pop(context);
                        },
                      ),
                    ),
                  );
                },
              ),
            ),

            const Divider(height: 1),

            // Sidebar Footer Actions
            Padding(
              padding: const EdgeInsets.all(12.0),
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.cloud_upload_rounded),
                    title: const Text('Document Center'),
                    dense: true,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    onTap: () {
                      if (!isWideScreen) Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const DocumentManagementScreen()),
                      );
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.settings_rounded),
                    title: const Text('Settings'),
                    dense: true,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    onTap: () {
                      if (!isWideScreen) Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const SettingsScreen()),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: isWideScreen
          ? null
          : AppBar(
              title: const Text('Support Assistant'),
              actions: [
                IconButton(
                  icon: const Icon(Icons.add_rounded),
                  tooltip: 'New Conversation',
                  onPressed: () => chatProvider.createNewSession(),
                ),
              ],
            ),
      drawer: isWideScreen ? null : Drawer(child: buildSidebar()),
      body: Row(
        children: [
          // Sidebar on Wide Screens
          if (isWideScreen)
            SizedBox(
              width: 280,
              child: buildSidebar(),
            ),

          // Main Chat Area
          Expanded(
            child: Column(
              children: [
                // 1. Escalated ticket banner
                if (chatProvider.isEscalated)
                  Container(
                    width: double.infinity,
                    color: AppTheme.accentEscalation.withOpacity(0.15),
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.warning_rounded, color: AppTheme.accentEscalation, size: 20),
                            SizedBox(width: 8),
                            Text(
                              'Escalated to human agent.',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppTheme.accentEscalation,
                              ),
                            ),
                          ],
                        ),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.accentEscalation,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          ),
                          onPressed: () => _openEscalationSummary(context, chatProvider.ticketSummary),
                          icon: const Icon(Icons.receipt_long_rounded, size: 16),
                          label: const Text('View Ticket Summary'),
                        ),
                      ],
                    ),
                  ),

                // 2. Chat list messages
                Expanded(
                  child: chatProvider.messages.isEmpty
                      ? _buildEmptyState(theme, settingsProvider)
                      : ListView.builder(
                          controller: _scrollController,
                          itemCount: chatProvider.messages.length,
                          itemBuilder: (context, index) {
                            final msg = chatProvider.messages[index];
                            return ChatBubble(
                              message: msg,
                              onRate: (rating) => chatProvider.rateMessage(msg.id, rating),
                            );
                          },
                        ),
                ),

                // 3. Error Banner
                if (chatProvider.errorMessage != null)
                  Container(
                    color: theme.colorScheme.errorContainer,
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Icon(Icons.error_outline_rounded, color: theme.colorScheme.error),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            chatProvider.errorMessage!,
                            style: TextStyle(color: theme.colorScheme.onErrorContainer),
                          ),
                        ),
                      ],
                    ),
                  ),

                // 4. Input message box
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Row(
                    children: [
                      // Message Text Field
                      Expanded(
                        child: TextField(
                          controller: _inputController,
                          minLines: 1,
                          maxLines: 4,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _sendMessage(),
                          decoration: InputDecoration(
                            hintText: 'Ask a support query...',
                            hintStyle: const TextStyle(fontSize: 15),
                            suffixIcon: chatProvider.isStreaming
                                ? const Padding(
                                    padding: EdgeInsets.all(12.0),
                                    child: SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    ),
                                  )
                                : null,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      
                      // Send Floating Action Button
                      FloatingActionButton(
                        onPressed: chatProvider.isStreaming ? null : _sendMessage,
                        elevation: 0,
                        child: const Icon(Icons.send_rounded),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(ThemeData theme, SettingsProvider settings) {
    final isDark = theme.brightness == Brightness.dark;
    
    // Custom recommendation chips based on selected language
    List<String> getSuggestionChips() {
      switch (settings.selectedLanguage) {
        case 'ur':
          return [
            'ڈاکومنٹ کیسے اپ لوڈ کریں؟',
            'پاس ورڈ کیسے ری سیٹ کریں؟',
            'ڈیوائس کنیکٹ نہیں ہو رہی'
          ];
        case 'es':
          return [
            '¿Cómo subir documentos?',
            '¿Cómo restablecer mi contraseña?',
            'El dispositivo no se conecta'
          ];
        case 'ar':
          return [
            'كيف أقوم برفع المستندات؟',
            'كيف أقوم بإعادة تعيين كلمة المرور؟',
            'الجهاز لا يتصل بالشبكة'
          ];
        case 'fr':
          return [
            'Comment uploader un document?',
            'Comment réinitialiser le mot de passe?',
            'Appareil impossible à connecter'
          ];
        default:
          return [
            'How do I upload custom guides?',
            'How to configure network credentials?',
            'I cannot connect my device to the router'
          ];
      }
    }

    return Center(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Logo Glow Box
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withOpacity(0.08),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: theme.colorScheme.primary.withOpacity(0.15),
                    width: 2,
                  ),
                ),
                child: Icon(
                  Icons.support_agent_rounded,
                  size: 64,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 24),
              
              Text(
                'AI RAG Customer Support',
                style: theme.textTheme.titleLarge?.copyWith(fontSize: 22, fontWeight: FontWeight.w900),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              
              Text(
                'Ask questions grounded strictly in your company documents. Unresolved issues are escalated to live agents with automated summaries.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: isDark ? AppTheme.subTextDark : AppTheme.subTextLight,
                  height: 1.4,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 36),

              // Suggestion chips
              const Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: EdgeInsets.only(left: 8.0, bottom: 12),
                  child: Text(
                    'SUGGESTIONS',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.0,
                      color: Colors.grey,
                    ),
                  ),
                ),
              ),
              
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.start,
                children: getSuggestionChips().map((suggestion) {
                  return InkWell(
                    onTap: () {
                      _inputController.text = suggestion;
                      _sendMessage();
                    },
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: Text(
                        suggestion,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
