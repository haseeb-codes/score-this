import 'dart:async';

import 'package:flutter/material.dart';

import '../data/market_catalog.dart';
import '../models/decision_outcome.dart';
import '../models/decision_template.dart';
import '../repositories/decision_repository.dart';
import '../repositories/firebase_decision_repository.dart';
import '../repositories/local_decision_repository.dart';
import '../services/gemini_chat_service.dart';
import '../services/gemini_decisions_service.dart';
import '../services/image_input_service.dart';
import '../services/result_share_service.dart';
import '../services/supabase_auth_service.dart';
import '../services/supabase_sync_service.dart';
import '../widgets/auth_gate.dart';
import '../widgets/json_template_import_sheet.dart';
import '../widgets/market_tab_view.dart';
import '../widgets/recent_tab_view.dart';
import '../widgets/share_result_sheet.dart';
import '../widgets/storage_settings_sheet.dart';
import '../widgets/templates_tab_view.dart';
import 'compare_responses_screen.dart';
import 'gemini_chat_screen.dart';
import 'result_screen.dart';
import 'run_decision_screen.dart';
import 'template_builder_screen.dart';

class HomeDecideScreen extends StatefulWidget {
  final LocalDecisionRepository localRepository;
  final FirebaseDecisionRepository firebaseRepository;
  final SupabaseAuthService? authService;
  final SupabaseSyncService? supabaseSyncService;
  final StorageMode initialStorageMode;
  final GeminiDecisionsService decisionsService;
  final GeminiChatService? chatService;
  final ImageInputService imageInputService;
  final ResultShareService shareService;
  final int initialTabIndex;
  final ThemeMode themeMode;
  final Future<void> Function(ThemeMode mode)? onThemeModeChanged;

  const HomeDecideScreen({
    super.key,
    required this.localRepository,
    required this.firebaseRepository,
    this.authService,
    this.supabaseSyncService,
    required this.initialStorageMode,
    required this.decisionsService,
    this.chatService,
    required this.imageInputService,
    this.shareService = const ResultShareService(),
    this.initialTabIndex = 0,
    this.themeMode = ThemeMode.light,
    this.onThemeModeChanged,
  });

  @override
  State<HomeDecideScreen> createState() => _HomeDecideScreenState();
}

class _HomeDecideScreenState extends State<HomeDecideScreen> {
  late StorageMode _storageMode;
  late int _currentTabIndex;
  late final GeminiChatService _chatService;
  late final SupabaseSyncService _supabaseSyncService;
  StreamSubscription<SupabaseAuthUser?>? _authSubscription;
  SupabaseAuthUser? _signedInUser;

  List<DecisionTemplate> _templates = <DecisionTemplate>[];
  List<DecisionOutcome> _allHistory = <DecisionOutcome>[];
  bool _isLoadingData = true;
  String? _errorBanner;

  DecisionRepository get _activeRepository =>
      _storageMode == StorageMode.firebase
          ? widget.firebaseRepository
          : widget.localRepository;

  Set<String> get _savedTemplateIds =>
      _templates.map((template) => template.id).toSet();

  List<DecisionOutcome> _historyForTemplate(String templateId) {
    return _allHistory.where((o) => o.templateId == templateId).toList();
  }

  int _runCountForTemplate(String templateId) {
    var count = 0;
    for (final item in _allHistory) {
      if (item.templateId == templateId) count++;
    }
    return count;
  }

  @override
  void initState() {
    super.initState();
    _storageMode = widget.initialStorageMode;
    _currentTabIndex = widget.initialTabIndex.clamp(0, 2);
    _chatService = widget.chatService ??
        GeminiChatService(
          apiKeyProvider: widget.localRepository.getCustomChatApiKey,
          fallbackApiKeyProvider: widget.localRepository.getCustomApiKey,
          fallbackProviderSelector: widget.localRepository.getDecisionProvider,
          providerSelector: widget.localRepository.getChatProvider,
          modelNameProvider: widget.localRepository.getChatModel,
        );
    _supabaseSyncService = widget.supabaseSyncService ??
        SupabaseSyncService(
          deviceIdProvider:
              widget.localRepository.getOrCreateDeviceInstallationId,
        );
    _signedInUser = widget.authService?.currentUser;
    _authSubscription = widget.authService?.authStateChanges.listen((user) {
      if (!mounted) return;
      setState(() => _signedInUser = user);
    });
    _loadData();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoadingData = true;
      _errorBanner = null;
    });

    try {
      final templates = await _activeRepository.getTemplates();
      final history = await _activeRepository.getHistory(limit: 100);
      if (!mounted) return;
      setState(() {
        _templates = templates;
        _allHistory = history;
        _isLoadingData = false;
      });
    } catch (e) {
      if (!mounted) return;
      if (_storageMode == StorageMode.firebase) {
        _storageMode = StorageMode.local;
        await widget.localRepository.setSavedStorageMode(StorageMode.local);
        final localTemplates = await widget.localRepository.getTemplates();
        final localHistory =
            await widget.localRepository.getHistory(limit: 100);
        if (!mounted) return;
        setState(() {
          _templates = localTemplates;
          _allHistory = localHistory;
          _isLoadingData = false;
          _errorBanner =
              'Switched back to Local Storage because Firebase Sync could not load: $e';
        });
      } else {
        setState(() {
          _isLoadingData = false;
          _errorBanner = 'Could not load templates: $e';
        });
      }
    }
  }

  Future<void> _refreshSilently() async {
    try {
      final templates = await _activeRepository.getTemplates();
      final history = await _activeRepository.getHistory(limit: 100);
      if (!mounted) return;
      setState(() {
        _templates = templates;
        _allHistory = history;
      });
    } catch (_) {
      // Preserve current state on background refresh error.
    }
  }

  Future<void> _openRunDecision(
    DecisionTemplate template, {
    bool isMarketPreview = false,
    MarketTemplateItem? marketItem,
  }) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => RunDecisionScreen(
          template: template,
          repository: _activeRepository,
          decisionsService: widget.decisionsService,
          chatService: _chatService,
          imageInputService: widget.imageInputService,
          authService: widget.authService,
          supabaseSyncService: _supabaseSyncService,
          initialTemplateHistory: _historyForTemplate(template.id),
          onOpenApiSettings: _openStorageSettings,
          isMarketPreview: isMarketPreview,
          isMarketSaved: marketItem != null &&
              _savedTemplateIds.contains(marketItem.savedTemplateId),
          onSaveMarketTemplate: marketItem == null
              ? null
              : () => _saveMarketTemplate(marketItem, showSnackBar: false),
          onTemplateUpdated: (_) => _refreshSilently(),
          onTemplateDeleted: (_) => _refreshSilently(),
          onOutcomeSaved: (_) => _refreshSilently(),
          onOutcomeDeleted: (_) => _refreshSilently(),
        ),
      ),
    );
    if (mounted) {
      await _refreshSilently();
    }
  }

  Future<void> _openTemplateBuilder({DecisionTemplate? existing}) async {
    final result = await Navigator.push<TemplateBuilderResult>(
      context,
      MaterialPageRoute<TemplateBuilderResult>(
        builder: (_) => TemplateBuilderScreen(existingTemplate: existing),
      ),
    );

    if (result == null) return;

    if (result.deletedTemplateId != null) {
      await _activeRepository.deleteTemplate(result.deletedTemplateId!);
      if (_supabaseSyncService.isConfigured) {
        unawaited(_supabaseSyncService.deleteTemplate(result.deletedTemplateId!));
      }
      await _loadData();
      return;
    }

    if (result.importedTemplates != null &&
        result.importedTemplates!.isNotEmpty) {
      await _saveImportedTemplates(result.importedTemplates!);
      return;
    }

    final saved = result.savedTemplate;
    if (saved != null) {
      await _activeRepository.saveTemplate(saved);
      if (_supabaseSyncService.isConfigured) {
        unawaited(_supabaseSyncService.syncTemplate(saved));
      }
      await _loadData();
    }
  }

  Future<void> _confirmDeleteTemplate(DecisionTemplate template) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Template?'),
        content: Text(
          'Remove "${template.name}" from your saved templates? Existing decision history will stay intact.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    await _activeRepository.deleteTemplate(template.id);
    if (_supabaseSyncService.isConfigured) {
      unawaited(_supabaseSyncService.deleteTemplate(template.id));
    }
    await _loadData();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Deleted "${template.name}".')),
    );
  }

  Future<void> _openJsonImportFromHome() async {
    final result = await JsonTemplateImportSheet.show(
      context,
      allowFormFill: false,
    );

    if (result == null) return;
    final imported = result.bulkTemplates;
    if (imported != null && imported.isNotEmpty) {
      await _saveImportedTemplates(imported);
    }
  }

  Future<void> _saveImportedTemplates(List<DecisionTemplate> templates) async {
    for (final template in templates) {
      await _activeRepository.saveTemplate(template);
      if (_supabaseSyncService.isConfigured) {
        unawaited(_supabaseSyncService.syncTemplate(template));
      }
    }
    await _loadData();
    if (!mounted) return;
    final count = templates.length;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          count == 1
              ? 'Imported "${templates.first.name}" from JSON.'
              : 'Imported $count templates from JSON.',
        ),
      ),
    );
  }

  Future<void> _saveMarketTemplate(
    MarketTemplateItem item, {
    bool showSnackBar = true,
  }) async {
    final saved = item.toSavedTemplate();
    await _activeRepository.saveTemplate(saved);
    if (_supabaseSyncService.isConfigured) {
      unawaited(_supabaseSyncService.syncTemplate(saved));
    }
    await _refreshSilently();
    if (!mounted || !showSnackBar) return;

    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text('Saved "${item.template.name}" to Templates.'),
        action: SnackBarAction(
          label: 'View',
          onPressed: () {
            if (mounted) {
              setState(() => _currentTabIndex = 0);
            }
          },
        ),
      ),
    );
  }

  Future<void> _confirmDeleteOutcome(DecisionOutcome outcome) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Decision?'),
        content: Text(
          'Remove "${outcome.headlineSummary}" (${outcome.templateName}) from your recent decisions?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    await _deleteOutcome(outcome);
  }

  Future<void> _deleteOutcome(DecisionOutcome outcome) async {
    final repo = _activeRepository;
    try {
      await repo.deleteOutcome(outcome.id);
      if (_supabaseSyncService.isConfigured) {
        unawaited(_supabaseSyncService.deleteOutcome(outcome.id));
      }
      final updatedHistory = await repo.getHistory(limit: 100);
      if (!mounted) return;
      setState(() {
        _allHistory = updatedHistory;
        _errorBanner = null;
      });

      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: const Text('Deleted recent decision.'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () async {
              try {
                await repo.saveOutcome(outcome);
                if (_supabaseSyncService.isConfigured) {
                  unawaited(_supabaseSyncService.restoreOutcome(outcome.id));
                }
                if (!mounted) return;
                final restored =
                    await _activeRepository.getHistory(limit: 100);
                if (!mounted) return;
                setState(() {
                  _allHistory = restored;
                });
              } catch (e) {
                if (!mounted) return;
                setState(() {
                  _errorBanner = 'Could not restore decision: $e';
                });
              }
            },
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorBanner = 'Could not delete decision: $e';
      });
    }
  }

  Future<void> _confirmClearHistory() async {
    final count = _allHistory.length;
    if (count == 0) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear Recent Decisions?'),
        content: Text(
          'Remove all $count saved ${count == 1 ? 'decision' : 'decisions'} from your history? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear All'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await _activeRepository.clearHistory();
      if (_supabaseSyncService.isConfigured) {
        unawaited(_supabaseSyncService.softDeleteAllOutcomes());
      }
      if (!mounted) return;
      setState(() {
        _allHistory = <DecisionOutcome>[];
        _errorBanner = null;
      });
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        const SnackBar(content: Text('Cleared recent decisions.')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorBanner = 'Could not clear recent decisions: $e';
      });
    }
  }

  Future<void> _openRecentOutcome(DecisionOutcome outcome) async {
    final action = await Navigator.push<ResultAction>(
      context,
      MaterialPageRoute<ResultAction>(
        builder: (_) => ResultScreen(
          outcome: outcome,
          templateHistory: _historyForTemplate(outcome.templateId),
          allowDelete: true,
          shareService: widget.shareService,
          chatService: _chatService,
          onOpenApiSettings: _openStorageSettings,
        ),
      ),
    );

    if (!mounted) return;
    if (action == ResultAction.delete) {
      await _deleteOutcome(outcome);
    } else if (action == ResultAction.decideAgain) {
      for (final template in _templates) {
        if (template.id == outcome.templateId) {
          await _openRunDecision(template);
          return;
        }
      }
      setState(() => _currentTabIndex = 0);
    }
  }

  void _openDiscussOutcome(DecisionOutcome outcome) {
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => GeminiChatScreen(
          outcome: outcome,
          chatService: _chatService,
          onOpenApiSettings: _openStorageSettings,
        ),
      ),
    );
  }

  void _openCompareForTemplate(DecisionTemplate template) {
    final runs = _historyForTemplate(template.id);
    if (runs.length < 2) return;
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => CompareResponsesScreen(
          templateName: template.name,
          prompt: template.prompt,
          outcomes: runs,
        ),
      ),
    );
  }

  void _openCompareFromOutcome(DecisionOutcome outcome) {
    final runs = _historyForTemplate(outcome.templateId);
    if (runs.length < 2) return;
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => CompareResponsesScreen(
          templateName: outcome.templateName,
          prompt: outcome.isMultiQuestion
              ? '${outcome.questionOutcomes.length} questions evaluated together'
              : outcome.prompt,
          outcomes: runs,
          initialRunBId: outcome.id,
        ),
      ),
    );
  }

  Future<void> _openStorageSettings() async {
    final authService = widget.authService;
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(
            title: const Text(
              'Settings',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          body: StorageSettingsSheet(
            isFullScreen: true,
            currentMode: _storageMode,
            firebaseStatus: widget.firebaseRepository.getStatus(),
            onSwitchMode: _handleSwitchStorageMode,
            initialCustomApiKey: widget.localRepository.getCustomApiKey(),
            hasEnvApiKey: widget.decisionsService.hasEnvApiKey,
            hasBackendProxy: widget.decisionsService.hasBackendProxy,
            onSaveApiKey: (apiKey) async {
              await widget.localRepository.setCustomApiKey(apiKey);
            },
            initialDecisionProvider: widget.localRepository.getDecisionProvider(),
            initialDecisionModel: widget.localRepository.getDecisionModel(),
            onSaveDecisionModel: (provider, modelId) async {
              await widget.localRepository.setDecisionProvider(provider);
              await widget.localRepository.setDecisionModel(modelId);
            },
            initialChatProvider: widget.localRepository.getChatProvider(),
            initialChatModel: widget.localRepository.getChatModel(),
            onSaveChatModel: (provider, modelId) async {
              await widget.localRepository.setChatProvider(provider);
              await widget.localRepository.setChatModel(modelId);
            },
            initialChatApiKey: widget.localRepository.getCustomChatApiKey(),
            onSaveChatApiKey: (apiKey) async {
              await widget.localRepository.setCustomChatApiKey(apiKey);
            },
            supabaseSyncStatus: _supabaseSyncService.statusSummary,
            hasSupabaseSyncError: _supabaseSyncService.lastSyncError != null,
            onSyncSupabaseNow: _supabaseSyncService.isConfigured
                ? () async {
                    final res = await _supabaseSyncService.syncAllLocalData(
                      templates: _templates,
                      outcomes: _allHistory,
                    );
                    return res.succeeded
                        ? _supabaseSyncService.statusSummary
                        : (res.errorMessage ?? 'Cloud sync failed.');
                  }
                : null,
            currentThemeMode: widget.themeMode,
            onThemeModeChanged: widget.onThemeModeChanged,
            signedInUser: _signedInUser ?? authService?.currentUser,
            onSignInWithGoogle: authService == null
                ? null
                : () async {
                    await authService.signInWithGoogle();
                  },
            onSignOut: authService == null
                ? null
                : () async {
                    await authService.signOut();
                  },
          ),
        ),
      ),
    );
    if (mounted) {
      setState(() {
        _signedInUser = widget.authService?.currentUser;
      });
    }
  }

  Future<String?> _handleSwitchStorageMode(StorageMode targetMode) async {
    if (targetMode == StorageMode.local) {
      await widget.localRepository.setSavedStorageMode(StorageMode.local);
      if (mounted) {
        setState(() => _storageMode = StorageMode.local);
      }
      await _loadData();
      return null;
    }

    try {
      await widget.firebaseRepository.syncFromLocal(widget.localRepository);
      await widget.localRepository.setSavedStorageMode(StorageMode.firebase);
      if (mounted) {
        setState(() => _storageMode = StorageMode.firebase);
      }
      await _loadData();
      return null;
    } on FirebaseNotConfiguredException catch (e) {
      return e.message;
    } catch (e) {
      return 'Could not enable Firebase Sync: $e';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 30,
              height: 30,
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
                size: 16,
                color: colorScheme.onPrimary,
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'ScoreThis',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
          ],
        ),
        actions: [
          if (widget.authService != null)
            IconButton(
              key: const Key('home_account_button'),
              tooltip: _signedInUser != null
                  ? 'Signed in as ${_signedInUser!.displayLabel}'
                  : 'Sign in with Google (Optional)',
              onPressed: () {
                if (_signedInUser != null) {
                  _openStorageSettings();
                } else {
                  Navigator.of(context).pushNamed(AppRoutes.login);
                }
              },
              icon: Icon(
                _signedInUser != null
                    ? Icons.account_circle_rounded
                    : Icons.account_circle_outlined,
                color: _signedInUser != null
                    ? colorScheme.primary
                    : colorScheme.onSurfaceVariant,
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: IconButton(
              key: const Key('home_settings_button'),
              tooltip: widget.decisionsService.hasApiKey
                  ? 'Settings'
                  : 'Settings (API key needed)',
              onPressed: _openStorageSettings,
              icon: Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(
                    Icons.settings_outlined,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  if (!widget.decisionsService.hasApiKey)
                    Positioned(
                      right: -2,
                      top: -2,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: colorScheme.error,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: _isLoadingData
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (_errorBanner != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: colorScheme.errorContainer,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.error_outline_rounded,
                            size: 20,
                            color: colorScheme.onErrorContainer,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _errorBanner!,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onErrorContainer,
                              ),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            onPressed: () =>
                                setState(() => _errorBanner = null),
                            icon: Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: colorScheme.onErrorContainer,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                Expanded(
                  child: IndexedStack(
                    index: _currentTabIndex,
                    children: [
                      TemplatesTabView(
                        templates: _templates,
                        runCountForTemplate: _runCountForTemplate,
                        showQuickStart: _allHistory.isEmpty,
                        onRefresh: _loadData,
                        onSelectTemplate: (template) =>
                            _openRunDecision(template),
                        onEditTemplate: (template) =>
                            _openTemplateBuilder(existing: template),
                        onDeleteTemplate: _confirmDeleteTemplate,
                        onCompareRuns: _openCompareForTemplate,
                        onCreateTemplate: () => _openTemplateBuilder(),
                        onImportJson: _openJsonImportFromHome,
                      ),
                      RecentTabView(
                        history: _allHistory,
                        runCountForTemplate: _runCountForTemplate,
                        onRefresh: _loadData,
                        onOpenOutcome: _openRecentOutcome,
                        onDiscussOutcome: _openDiscussOutcome,
                        onShareOutcome: (outcome) => ShareResultSheet.show(
                          context,
                          outcome: outcome,
                          shareService: widget.shareService,
                        ),
                        onDeleteOutcome: _confirmDeleteOutcome,
                        onCompareTemplate: _openCompareFromOutcome,
                        onClearAll: _confirmClearHistory,
                        onBrowseTemplates: () =>
                            setState(() => _currentTabIndex = 0),
                      ),
                      MarketTabView(
                        savedTemplateIds: _savedTemplateIds,
                        onSaveTemplate: _saveMarketTemplate,
                        onTryTemplate: (item) => _openRunDecision(
                          item.toSavedTemplate(),
                          isMarketPreview: true,
                          marketItem: item,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentTabIndex,
        onDestinationSelected: (index) {
          setState(() => _currentTabIndex = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_customize_outlined),
            selectedIcon: Icon(Icons.dashboard_customize_rounded),
            label: 'Templates',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history_rounded),
            label: 'Recent',
          ),
          NavigationDestination(
            icon: Icon(Icons.storefront_outlined),
            selectedIcon: Icon(Icons.storefront_rounded),
            label: 'Market',
          ),
        ],
      ),
    );
  }
}
