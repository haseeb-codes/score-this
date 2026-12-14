import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/decision_outcome.dart';
import '../services/gemini_chat_service.dart';

class GeminiChatScreen extends StatefulWidget {
  final DecisionOutcome outcome;
  final QuestionOutcome? questionOutcome;
  final Uint8List? imageBytes;
  final GeminiChatService chatService;
  final Future<void> Function()? onOpenApiSettings;
  final bool autoSendInitialPrompt;

  const GeminiChatScreen({
    super.key,
    required this.outcome,
    this.questionOutcome,
    this.imageBytes,
    required this.chatService,
    this.onOpenApiSettings,
    this.autoSendInitialPrompt = true,
  });

  @override
  State<GeminiChatScreen> createState() => _GeminiChatScreenState();
}

class _GeminiChatScreenState extends State<GeminiChatScreen> {
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  late final Uint8List? _effectiveImageBytes;
  late final QuestionOutcome _focusedQuestion;
  late List<String> _remainingSuggestions;
  final List<GeminiChatMessage> _messages = <GeminiChatMessage>[];

  bool _isSending = false;
  String? _errorMessage;
  bool _errorNeedsApiKey = false;
  int _messageCounter = 0;

  bool get _hasImage =>
      _effectiveImageBytes != null && _effectiveImageBytes.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _effectiveImageBytes = widget.imageBytes ?? widget.outcome.imageBytes;
    _focusedQuestion = widget.questionOutcome ?? widget.outcome.primaryOutcome;
    _remainingSuggestions = List<String>.from(
      widget.chatService.buildSuggestedFollowUps(
        widget.outcome,
        question: _focusedQuestion,
        hasImage: _hasImage,
      ),
    );
    _inputController.addListener(_onDraftChanged);

    if (widget.autoSendInitialPrompt) {
      _startInitialDiscussion();
    }
  }

  @override
  void dispose() {
    _inputController.removeListener(_onDraftChanged);
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onDraftChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  String _nextMessageId() {
    _messageCounter++;
    return 'msg_${DateTime.now().microsecondsSinceEpoch}_$_messageCounter';
  }

  void _startInitialDiscussion() {
    final starterPrompt = widget.chatService.buildInitialPrompt(
      widget.outcome,
      question: _focusedQuestion,
      hasImage: _hasImage,
    );
    _messages.add(
      GeminiChatMessage(
        id: _nextMessageId(),
        role: GeminiChatRole.user,
        text: starterPrompt,
        includesDecisionContext: true,
        includesImage: _hasImage,
      ),
    );
    _isSending = true;
    _errorMessage = null;
    _errorNeedsApiKey = false;
    _fetchGeminiReply();
  }

  Future<void> _restartDiscussion() async {
    if (_isSending) return;
    setState(() {
      _messages.clear();
      _remainingSuggestions = List<String>.from(
        widget.chatService.buildSuggestedFollowUps(
          widget.outcome,
          question: _focusedQuestion,
          hasImage: _hasImage,
        ),
      );
      _errorMessage = null;
      _errorNeedsApiKey = false;
      _startInitialDiscussion();
    });
    _scrollToBottom();
  }

  Future<void> _sendUserMessage(String rawText) async {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty || _isSending) return;

    _inputController.clear();
    final isFirstUserMessage =
        !_messages.any((m) => m.role == GeminiChatRole.user);

    setState(() {
      _messages.add(
        GeminiChatMessage(
          id: _nextMessageId(),
          role: GeminiChatRole.user,
          text: trimmed,
          includesDecisionContext: isFirstUserMessage,
          includesImage: isFirstUserMessage && _hasImage,
        ),
      );
      _remainingSuggestions.remove(trimmed);
      _isSending = true;
      _errorMessage = null;
      _errorNeedsApiKey = false;
    });
    _scrollToBottom();

    await _fetchGeminiReply();
  }

  Future<void> _retryLastRequest() async {
    if (_isSending) return;
    if (_messages.isEmpty) {
      await _restartDiscussion();
      return;
    }
    if (_messages.last.role != GeminiChatRole.user) return;

    setState(() {
      _isSending = true;
      _errorMessage = null;
      _errorNeedsApiKey = false;
    });
    _scrollToBottom();

    await _fetchGeminiReply();
  }

  Future<void> _fetchGeminiReply() async {
    try {
      final replyText = await widget.chatService.sendMessage(
        outcome: widget.outcome,
        question: _focusedQuestion,
        messages: List<GeminiChatMessage>.unmodifiable(_messages),
        imageBytes: _effectiveImageBytes,
      );
      if (!mounted) return;
      setState(() {
        _messages.add(
          GeminiChatMessage(
            id: _nextMessageId(),
            role: GeminiChatRole.model,
            text: replyText,
          ),
        );
        _isSending = false;
        _errorMessage = null;
        _errorNeedsApiKey = false;
      });
      _scrollToBottom();
    } on GeminiChatException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSending = false;
        _errorMessage = e.message;
        _errorNeedsApiKey = e.isMissingApiKey;
      });
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSending = false;
        _errorMessage = 'Unexpected error while chatting with Gemini: $e';
        _errorNeedsApiKey = false;
      });
      _scrollToBottom();
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _openFullScreenImage(Uint8List bytes) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (dialogContext) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 4.0,
                child: Image.memory(
                  bytes,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                ),
              ),
            ),
            Positioned(
              top: 12,
              right: 12,
              child: SafeArea(
                child: IconButton.filledTonal(
                  tooltip: 'Close image',
                  onPressed: () => Navigator.pop(dialogContext),
                  icon: const Icon(Icons.close_rounded),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _copyMessage(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Copied Gemini reply to clipboard.'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final providerLabel = widget.chatService.activeProvider.shortLabel;
    final activeModel = widget.chatService.modelName;
    final hasModelReply =
        _messages.any((m) => m.role == GeminiChatRole.model);
    final canSend = !_isSending && _inputController.text.trim().isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: <Color>[
                    colorScheme.primary,
                    colorScheme.tertiary,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              alignment: Alignment.center,
              child: Icon(
                Icons.auto_awesome_rounded,
                size: 18,
                color: colorScheme.onPrimary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Discuss with $providerLabel',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    _focusedQuestion.questionTitle.trim().isNotEmpty
                        ? _focusedQuestion.questionTitle
                        : widget.outcome.templateName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Restart discussion',
            onPressed: _isSending ? null : _restartDiscussion,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              children: [
                _SharedDecisionContextCard(
                  questionOutcome: _focusedQuestion,
                  modelLabel: activeModel,
                  imageBytes: _effectiveImageBytes,
                  onTapImage: _hasImage
                      ? () => _openFullScreenImage(_effectiveImageBytes!)
                      : null,
                ),
                const SizedBox(height: 14),
                ..._messages.map(
                  (message) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _ChatMessageBubble(
                      message: message,
                      assistantLabel: providerLabel,
                      onCopy: message.role == GeminiChatRole.model
                          ? () => _copyMessage(message.text)
                          : null,
                    ),
                  ),
                ),
                if (_isSending)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _ThinkingBubble(
                      hasImage: _hasImage,
                      providerLabel: providerLabel,
                    ),
                  ),
                if (_errorMessage != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _ChatErrorCard(
                      message: _errorMessage!,
                      needsApiKey: _errorNeedsApiKey,
                      onRetry: _retryLastRequest,
                      onOpenApiSettings: widget.onOpenApiSettings == null
                          ? null
                          : () async {
                              await widget.onOpenApiSettings!();
                              if (!mounted) return;
                              if (widget.chatService.hasApiKey) {
                                await _retryLastRequest();
                              }
                            },
                    ),
                  ),
              ],
            ),
          ),
          if (hasModelReply &&
              !_isSending &&
              _remainingSuggestions.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
              decoration: BoxDecoration(
                color: colorScheme.surface,
                border: Border(
                  top: BorderSide(
                    color: colorScheme.outlineVariant.withValues(alpha: 0.6),
                  ),
                ),
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: _remainingSuggestions.map((suggestion) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        avatar: Icon(
                          Icons.auto_awesome_outlined,
                          size: 15,
                          color: colorScheme.primary,
                        ),
                        label: Text(
                          suggestion,
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        onPressed: () => _sendUserMessage(suggestion),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              decoration: BoxDecoration(
                color: colorScheme.surface,
                border: Border(
                  top: BorderSide(color: colorScheme.outlineVariant),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('gemini_chat_input'),
                      controller: _inputController,
                      minLines: 1,
                      maxLines: 4,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.send,
                      enabled: !_isSending,
                      onSubmitted: (value) {
                        if (value.trim().isNotEmpty) {
                          _sendUserMessage(value);
                        }
                      },
                      decoration: const InputDecoration(
                        hintText: 'Ask Gemini a follow-up question...',
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    key: const Key('gemini_chat_send_button'),
                    onPressed: canSend
                        ? () => _sendUserMessage(_inputController.text)
                        : null,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(46, 46),
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Icon(Icons.arrow_upward_rounded, size: 22),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SharedDecisionContextCard extends StatelessWidget {
  final QuestionOutcome questionOutcome;
  final String modelLabel;
  final Uint8List? imageBytes;
  final VoidCallback? onTapImage;

  const _SharedDecisionContextCard({
    required this.questionOutcome,
    required this.modelLabel,
    this.imageBytes,
    this.onTapImage,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final hasImage = imageBytes != null && imageBytes!.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      hasImage
                          ? Icons.image_outlined
                          : Icons.analytics_outlined,
                      size: 13,
                      color: colorScheme.onPrimaryContainer,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      hasImage
                          ? 'Image & result shared'
                          : 'Question result shared',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Flexible(
                child: Text(
                  modelLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (hasImage) ...[
                InkWell(
                  onTap: onTapImage,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Image.memory(
                      imageBytes!,
                      width: 64,
                      height: 64,
                      fit: BoxFit.contain,
                      gaplessPlayback: true,
                      errorBuilder: (_, _, _) => Container(
                        width: 64,
                        height: 64,
                        color: colorScheme.surfaceContainerHighest,
                        alignment: Alignment.center,
                        child: Icon(
                          Icons.broken_image_outlined,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      questionOutcome.prompt.trim().isNotEmpty
                          ? questionOutcome.prompt.trim()
                          : questionOutcome.questionTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: questionOutcome.rankedOptions
                          .take(4)
                          .toList()
                          .asMap()
                          .entries
                          .map((entry) {
                        final opt = entry.value;
                        return _ScorePill(
                          label: opt.option,
                          percentage: opt.percentage,
                          highlighted: entry.key == 0,
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ScorePill extends StatelessWidget {
  final String label;
  final int percentage;
  final bool highlighted;

  const _ScorePill({
    required this.label,
    required this.percentage,
    required this.highlighted,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: highlighted
            ? colorScheme.primaryContainer.withValues(alpha: 0.75)
            : colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: highlighted
              ? colorScheme.primary.withValues(alpha: 0.4)
              : colorScheme.outlineVariant,
        ),
      ),
      child: Text(
        '$label • $percentage%',
        style: theme.textTheme.labelSmall?.copyWith(
          fontWeight: highlighted ? FontWeight.w800 : FontWeight.w600,
          color: highlighted
              ? colorScheme.onPrimaryContainer
              : colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _ChatMessageBubble extends StatelessWidget {
  final GeminiChatMessage message;
  final String assistantLabel;
  final VoidCallback? onCopy;

  const _ChatMessageBubble({
    required this.message,
    required this.assistantLabel,
    this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isUser = message.role == GeminiChatRole.user;

    if (isUser) {
      return Align(
        alignment: Alignment.centerRight,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width * 0.82,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: colorScheme.primaryContainer,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(18),
                topRight: Radius.circular(18),
                bottomLeft: Radius.circular(18),
                bottomRight: Radius.circular(6),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (message.includesDecisionContext) ...[
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        message.includesImage
                            ? Icons.attachment_rounded
                            : Icons.bar_chart_rounded,
                        size: 13,
                        color: colorScheme.onPrimaryContainer
                            .withValues(alpha: 0.78),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        message.includesImage
                            ? 'Image + scores attached'
                            : 'Decision scores attached',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onPrimaryContainer
                              .withValues(alpha: 0.78),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                ],
                SelectableText(
                  message.text,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onPrimaryContainer,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.90,
        ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerLow,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(18),
              topRight: Radius.circular(18),
              bottomRight: Radius.circular(18),
              bottomLeft: Radius.circular(6),
            ),
            border: Border.all(color: colorScheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.auto_awesome_rounded,
                    size: 15,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    assistantLabel,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: colorScheme.primary,
                    ),
                  ),
                  const Spacer(),
                  if (onCopy != null)
                    IconButton(
                      tooltip: 'Copy reply',
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 28,
                        minHeight: 28,
                      ),
                      onPressed: onCopy,
                      icon: Icon(
                        Icons.copy_rounded,
                        size: 15,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              _FormattedGeminiText(text: message.text),
            ],
          ),
        ),
      ),
    );
  }
}

class _ThinkingBubble extends StatelessWidget {
  final bool hasImage;
  final String providerLabel;

  const _ThinkingBubble({
    required this.hasImage,
    required this.providerLabel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: colorScheme.outlineVariant),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                hasImage
                    ? '$providerLabel is analyzing the picture and results...'
                    : '$providerLabel is analyzing the decision results...',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatErrorCard extends StatelessWidget {
  final String message;
  final bool needsApiKey;
  final VoidCallback onRetry;
  final Future<void> Function()? onOpenApiSettings;

  const _ChatErrorCard({
    required this.message,
    required this.needsApiKey,
    required this.onRetry,
    this.onOpenApiSettings,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.error_outline_rounded,
                size: 20,
                color: colorScheme.onErrorContainer,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onErrorContainer,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (needsApiKey && onOpenApiSettings != null)
                FilledButton.tonalIcon(
                  onPressed: onOpenApiSettings,
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.key_rounded, size: 16),
                  label: const Text('Set API Key'),
                ),
              OutlinedButton.icon(
                onPressed: onRetry,
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  foregroundColor: colorScheme.onErrorContainer,
                  side: BorderSide(
                    color: colorScheme.onErrorContainer.withValues(alpha: 0.4),
                  ),
                ),
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Retry'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Lightweight inline formatter for Gemini responses supporting headings,
/// bullet points, **bold**, *italic*, and `inline code` without external packages.
class _FormattedGeminiText extends StatelessWidget {
  final String text;

  const _FormattedGeminiText({required this.text});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final baseStyle = theme.textTheme.bodyMedium?.copyWith(
          color: colorScheme.onSurface,
          height: 1.45,
        ) ??
        const TextStyle(fontSize: 14, height: 1.45);

    final lines = text.replaceAll('\r\n', '\n').split('\n');
    final spans = <InlineSpan>[];

    for (var i = 0; i < lines.length; i++) {
      var line = lines[i];
      var lineStyle = baseStyle;

      final headingMatch = RegExp(r'^#{1,3}\s+(.*)$').firstMatch(line);
      if (headingMatch != null) {
        line = headingMatch.group(1)!;
        lineStyle = baseStyle.copyWith(fontWeight: FontWeight.w800);
      } else {
        final bulletMatch = RegExp(r'^\s*[-*]\s+(.*)$').firstMatch(line);
        if (bulletMatch != null) {
          line = '• ${bulletMatch.group(1)!}';
        }
      }

      spans.addAll(_parseInlineSpans(line, lineStyle, colorScheme));
      if (i < lines.length - 1) {
        spans.add(const TextSpan(text: '\n'));
      }
    }

    return SelectableText.rich(TextSpan(style: baseStyle, children: spans));
  }

  List<InlineSpan> _parseInlineSpans(
    String line,
    TextStyle baseStyle,
    ColorScheme colorScheme,
  ) {
    final spans = <InlineSpan>[];
    final pattern = RegExp(r'(\*\*[^*]+\*\*|`[^`]+`|\*[^*\n]+\*)');
    var start = 0;

    for (final match in pattern.allMatches(line)) {
      if (match.start > start) {
        spans.add(
          TextSpan(text: line.substring(start, match.start), style: baseStyle),
        );
      }
      final token = match.group(0)!;
      if (token.startsWith('**') && token.endsWith('**')) {
        spans.add(
          TextSpan(
            text: token.substring(2, token.length - 2),
            style: baseStyle.copyWith(fontWeight: FontWeight.w700),
          ),
        );
      } else if (token.startsWith('`') && token.endsWith('`')) {
        spans.add(
          TextSpan(
            text: token.substring(1, token.length - 1),
            style: baseStyle.copyWith(
              fontFamily: 'monospace',
              backgroundColor: colorScheme.surfaceContainerHighest,
            ),
          ),
        );
      } else if (token.startsWith('*') && token.endsWith('*')) {
        spans.add(
          TextSpan(
            text: token.substring(1, token.length - 1),
            style: baseStyle.copyWith(fontStyle: FontStyle.italic),
          ),
        );
      }
      start = match.end;
    }

    if (start < line.length) {
      spans.add(TextSpan(text: line.substring(start), style: baseStyle));
    }
    return spans;
  }
}
