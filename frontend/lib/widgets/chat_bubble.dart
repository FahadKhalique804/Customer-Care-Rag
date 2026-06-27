import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:customer_support_rag/models/models.dart';
import 'package:customer_support_rag/themes/app_theme.dart';

class ChatBubble extends StatefulWidget {
  final MessageModel message;
  final Function(String rating) onRate;

  const ChatBubble({
    super.key,
    required this.message,
    required this.onRate,
  });

  @override
  State<ChatBubble> createState() => _ChatBubbleState();
}

class _ChatBubbleState extends State<ChatBubble> {
  bool _showCitations = false;

  void _copyToClipboard(BuildContext context) {
    Clipboard.setData(ClipboardData(text: widget.message.content));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Message copied to clipboard'),
        duration: Duration(seconds: 1),
      ),
    );
  }

  Color _getConfidenceColor(double confidence) {
    if (confidence >= 80) return AppTheme.accentConfidence;
    if (confidence >= 50) return Colors.amber;
    return AppTheme.accentEscalation;
  }

  @override
  Widget build(BuildContext context) {
    final isUser = widget.message.role == 'user';
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 16.0),
      child: Row(
        mainAxisAlignment: isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isUser) ...[
            CircleAvatar(
              backgroundColor: theme.colorScheme.primary.withOpacity(0.1),
              foregroundColor: theme.colorScheme.primary,
              child: const Icon(Icons.support_agent_rounded, size: 22),
            ),
            const SizedBox(width: 12),
          ],
          Flexible(
            child: Column(
              crossAxisAlignment:
                  isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                // Bubble Content Card
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isUser
                        ? theme.colorScheme.primary
                        : (isDark ? AppTheme.cardDark : Colors.white),
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(20),
                      topRight: const Radius.circular(20),
                      bottomLeft: Radius.circular(isUser ? 20 : 4),
                      bottomRight: Radius.circular(isUser ? 4 : 20),
                    ),
                    boxShadow: [
                      if (!isUser)
                        BoxShadow(
                          color: Colors.black.withOpacity(0.03),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                    ],
                    border: isUser
                        ? null
                        : Border.all(
                            color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                            width: 1,
                          ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Markdown Body
                      MarkdownBody(
                        data: widget.message.content.isEmpty
                            ? '...'
                            : widget.message.content,
                        styleSheet: MarkdownStyleSheet(
                          p: TextStyle(
                            color: isUser
                                ? Colors.white
                                : (isDark ? AppTheme.textDark : AppTheme.textLight),
                            fontSize: 15,
                            height: 1.5,
                          ),
                          code: TextStyle(
                            backgroundColor: isUser
                                ? Colors.black.withOpacity(0.1)
                                : (isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9)),
                            fontFamily: 'monospace',
                            fontSize: 13,
                          ),
                        ),
                      ),
                      
                      // Metadata block (Confidence & Escalation tag)
                      if (!isUser && widget.message.confidence != null) ...[
                        const Divider(height: 24, thickness: 0.5),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            // Confidence Indicator
                            Row(
                              children: [
                                Icon(
                                  Icons.verified_user_rounded,
                                  size: 14,
                                  color: _getConfidenceColor(widget.message.confidence!),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Confidence: ${widget.message.confidence!.toInt()}%',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: _getConfidenceColor(widget.message.confidence!),
                                  ),
                                ),
                              ],
                            ),
                            
                            // Escalated warning flag
                            if (widget.message.escalate)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppTheme.accentEscalation.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: const Row(
                                  children: [
                                    Icon(Icons.warning_amber_rounded, size: 12, color: AppTheme.accentEscalation),
                                    SizedBox(width: 4),
                                    Text(
                                      'Escalation Triggered',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.accentEscalation,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                
                // Footer (Copy, Feedback, Citations actions)
                if (!isUser && !widget.message.isStreaming && widget.message.content.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Copy Button
                      IconButton(
                        icon: const Icon(Icons.copy_rounded, size: 16),
                        tooltip: 'Copy',
                        onPressed: () => _copyToClipboard(context),
                      ),
                      
                      // Thumbs Up
                      IconButton(
                        icon: Icon(
                          widget.message.rating == 'up'
                              ? Icons.thumb_up_rounded
                              : Icons.thumb_up_outlined,
                          size: 16,
                          color: widget.message.rating == 'up'
                              ? AppTheme.accentConfidence
                              : null,
                        ),
                        tooltip: 'Helpful',
                        onPressed: () => widget.onRate('up'),
                      ),
                      
                      // Thumbs Down
                      IconButton(
                        icon: Icon(
                          widget.message.rating == 'down'
                              ? Icons.thumb_down_rounded
                              : Icons.thumb_down_outlined,
                          size: 16,
                          color: widget.message.rating == 'down'
                              ? AppTheme.accentEscalation
                              : null,
                        ),
                        tooltip: 'Not helpful',
                        onPressed: () => widget.onRate('down'),
                      ),
                      
                      // Citations Toggle Button
                      if (widget.message.citations != null &&
                          widget.message.citations!.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        TextButton.icon(
                          onPressed: () {
                            setState(() {
                              _showCitations = !_showCitations;
                            });
                          },
                          icon: Icon(
                            _showCitations
                                ? Icons.keyboard_arrow_up_rounded
                                : Icons.keyboard_arrow_down_rounded,
                            size: 18,
                          ),
                          label: Text(
                            'Sources (${widget.message.citations!.length})',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ],
                  ),
                  
                  // Citations List View
                  if (_showCitations &&
                      widget.message.citations != null &&
                      widget.message.citations!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4, left: 4),
                      child: Container(
                        width: 400,
                        constraints: const BoxConstraints(maxWidth: 500),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF1E293B) : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(10.0),
                              child: Text(
                                'DOCUMENT CITATIONS',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: theme.colorScheme.primary,
                                  letterSpacing: 1.0,
                                ),
                              ),
                            ),
                            const Divider(height: 1, thickness: 0.5),
                            ...widget.message.citations!.map((cit) {
                              return ListTile(
                                dense: true,
                                leading: CircleAvatar(
                                  radius: 10,
                                  backgroundColor: theme.colorScheme.primary.withOpacity(0.1),
                                  child: Text(
                                    '${cit.sourceNum}',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: theme.colorScheme.primary,
                                    ),
                                  ),
                                ),
                                title: Text(
                                  cit.documentName,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  'Page ${cit.page} • ${cit.section}',
                                  style: const TextStyle(fontSize: 11),
                                ),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
                              );
                            }).toList(),
                          ],
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
          if (isUser) ...[
            const SizedBox(width: 12),
            CircleAvatar(
              backgroundColor: theme.colorScheme.primary,
              foregroundColor: Colors.white,
              child: const Icon(Icons.person_rounded, size: 22),
            ),
          ],
        ],
      ),
    );
  }
}
