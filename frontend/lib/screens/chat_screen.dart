import 'package:flutter/material.dart';

import '../api_service.dart';
import '../l10n/app_strings.dart';
import '../services/meal_service.dart';
import '../widgets/hover_pop.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    this.api,
    this.mealService,
    this.userId,
    this.preferredLanguage = 'en',
    this.showAppBar = false,
  });

  final ApiService? api;
  final MealService? mealService;
  final String? userId;
  final String preferredLanguage;
  final bool showAppBar;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatMessageItem {
  const _ChatMessageItem({
    required this.role,
    required this.content,
    required this.language,
    this.disclaimer,
    this.followUps = const [],
  });

  final String role;
  final String content;
  final String language;
  final String? disclaimer;
  final List<String> followUps;
}

class _ChatScreenState extends State<ChatScreen> {
  static const Map<String, List<String>> _starterPrompts = {
    'en': [
      'How can I make homemade chapati & salan lighter?',
      'Healthy evening snacks with chai in Pakistan?',
      'How should I balance biryani with salad or raita?',
    ],
    'roman_ur': [
      'Ghar ki chapati aur salan ko halka aur sehatmand kaise banayein?',
      'Chai ke sath sehatmand shaam ke snacks kya ho sakte hain?',
      'Biryani ke sath salad aur raita kaise balance karein?',
    ],
    'ur': [
      'گھر کی چپاتی اور سالن کو متوازن اور صحت بخش کیسے بنائیں؟',
      'چائے کے ساتھ صحت مند شام کے اسنیکس کیا ہو سکتے ہیں؟',
      'بریانی کے ساتھ سلاد اور رائتہ کا توازن کیسے رکھیں؟',
    ],
  };

  late final ApiService _api;
  late final bool _ownsApi;
  late String _language;
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  final List<_ChatMessageItem> _messages = [];
  List<RecentMealSummaryItem> _recentMeals = const [];
  bool _includeRecentMeals = true;
  bool _sending = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _ownsApi = widget.api == null;
    _api = widget.api ?? ApiService();
    _language = normalizeAiLanguage(widget.preferredLanguage);
    _loadRecentMeals();
  }

  @override
  void didUpdateWidget(covariant ChatScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.preferredLanguage != widget.preferredLanguage) {
      _language = normalizeAiLanguage(widget.preferredLanguage);
    }
  }

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    if (_ownsApi) {
      _api.close();
    }
    super.dispose();
  }

  Future<void> _loadRecentMeals() async {
    final mealService = widget.mealService;
    final userId = widget.userId;
    if (mealService == null || userId == null || userId.isEmpty) {
      return;
    }
    try {
      final logs = await mealService.getMealLogs(userId);
      if (!mounted) return;
      setState(() {
        _recentMeals = logs
            .take(5)
            .map(
              (log) => RecentMealSummaryItem(
                food: log.confirmedFood,
                portionGrams: log.portionGrams,
                calories: log.calories,
                nutritionStatus: log.nutritionStatus,
              ),
            )
            .toList();
      });
    } catch (_) {
      // Context enrichment is optional; keep chat usable even if logs fail.
    }
  }

  Future<void> _sendMessage([String? presetText]) async {
    final text = (presetText ?? _inputController.text).trim();
    if (text.isEmpty || _sending) return;

    final history = _messages
        .take(12)
        .map((m) => WellnessChatTurn(role: m.role, content: m.content))
        .toList();

    if (presetText == null) {
      _inputController.clear();
    }

    setState(() {
      _messages.add(
        _ChatMessageItem(role: 'user', content: text, language: _language),
      );
      _sending = true;
      _errorMessage = null;
    });
    _scrollToBottom();

    try {
      final reply = await _api.chat(
        message: text,
        history: history,
        recentMeals: _includeRecentMeals ? _recentMeals : const [],
        language: _language,
      );
      if (!mounted) return;
      setState(() {
        _messages.add(
          _ChatMessageItem(
            role: 'assistant',
            content: reply.reply,
            language: reply.language,
            disclaimer: reply.disclaimer,
            followUps: reply.suggestedFollowUps,
          ),
        );
      });
      _scrollToBottom();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage =
            'Could not reach the wellness coach right now. Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() => _sending = false);
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = context.l10n;
    final starters = _starterPrompts[_language] ?? _starterPrompts['en']!;

    final body = Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      s.wellnessCoachTitle,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (_messages.isNotEmpty)
                    TextButton.icon(
                      onPressed: _sending
                          ? null
                          : () => setState(() {
                                _messages.clear();
                                _errorMessage = null;
                              }),
                      icon: const Icon(Icons.delete_outline, size: 18),
                      label: Text(s.clear),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (final entry in kAiLanguageLabels.entries)
                    ChoiceChip(
                      key: Key('chatLangChip_${entry.key}'),
                      label: Text(entry.value),
                      selected: _language == entry.key,
                      onSelected: _sending
                          ? null
                          : (_) => setState(() => _language = entry.key),
                    ),
                  if (_recentMeals.isNotEmpty)
                    FilterChip(
                      key: const Key('chatRecentMealsToggle'),
                      label: Text(s.recentMealsChip(_recentMeals.length)),
                      selected: _includeRecentMeals,
                      onSelected: _sending
                          ? null
                          : (val) => setState(() => _includeRecentMeals = val),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withValues(
                    alpha: 0.55,
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.health_and_safety_outlined,
                      size: 18,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        s.chatDisclaimerBanner,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _messages.isEmpty
              ? ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Card.outlined(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              s.chatEmptyHeading,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              s.chatEmptySubtitle,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 12),
                            for (var i = 0; i < starters.length; i++) ...[
                              ActionChip(
                                key: Key('chatStarterChip_$i'),
                                avatar: const Icon(Icons.auto_awesome, size: 16),
                                label: SizedBox(
                                  width: double.infinity,
                                  child: Text(
                                    starters[i],
                                    textDirection: _language == 'ur'
                                        ? TextDirection.rtl
                                        : TextDirection.ltr,
                                  ),
                                ),
                                onPressed: _sending
                                    ? null
                                    : () => _sendMessage(starters[i]),
                              ),
                              if (i < starters.length - 1)
                                const SizedBox(height: 8),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                )
              : ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  itemCount: _messages.length + (_sending ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (_sending && index == _messages.length) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Row(
                          children: [
                            const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                            const SizedBox(width: 10),
                            Text(s.coachThinking),
                          ],
                        ),
                      );
                    }
                    final item = _messages[index];
                    final isUser = item.role == 'user';
                    final isRtl = item.language == 'ur';
                    final isLatestAssistant =
                        !isUser && index == _messages.length - 1;
                    return Align(
                      alignment: isUser
                          ? AlignmentDirectional.centerEnd
                          : AlignmentDirectional.centerStart,
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 460),
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isUser
                              ? theme.colorScheme.primaryContainer
                              : theme.colorScheme.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(14),
                          border: isUser
                              ? null
                              : Border.all(
                                  color: theme.colorScheme.outlineVariant,
                                ),
                        ),
                        child: Directionality(
                          textDirection: isRtl
                              ? TextDirection.rtl
                              : TextDirection.ltr,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                item.content,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: isUser
                                      ? theme.colorScheme.onPrimaryContainer
                                      : theme.colorScheme.onSurface,
                                ),
                              ),
                              if (item.disclaimer != null &&
                                  item.disclaimer!.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(
                                  item.disclaimer!,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                              if (isLatestAssistant &&
                                  item.followUps.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    for (final followUp in item.followUps)
                                      ActionChip(
                                        label: Text(
                                          followUp,
                                          style: theme.textTheme.labelSmall,
                                        ),
                                        onPressed: _sending
                                            ? null
                                            : () => _sendMessage(followUp),
                                      ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
        if (_errorMessage != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            child: Text(
              _errorMessage!,
              style: TextStyle(color: theme.colorScheme.error, fontSize: 13),
            ),
          ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('chatInputField'),
                    controller: _inputController,
                    textInputAction: TextInputAction.send,
                    minLines: 1,
                    maxLines: 3,
                    onSubmitted: (_) => _sendMessage(),
                    decoration: InputDecoration(
                      hintText: s.chatInputHint,
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                HoverPop(
                  scale: 1.15,
                  child: IconButton.filled(
                    key: const Key('chatSendButton'),
                    onPressed: _sending ? null : () => _sendMessage(),
                    icon: const Icon(Icons.send),
                    tooltip: s.send,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );

    if (!widget.showAppBar) {
      return body;
    }

    return Scaffold(
      appBar: AppBar(title: Text(s.wellnessCoachAppBar)),
      body: body,
    );
  }
}
