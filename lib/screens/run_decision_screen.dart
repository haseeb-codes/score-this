import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/decision_outcome.dart';
import '../models/decision_template.dart';
import '../repositories/decision_repository.dart';
import '../services/gemini_chat_service.dart';
import '../services/gemini_decisions_service.dart';
import '../services/image_input_service.dart';
import '../services/supabase_auth_service.dart';
import '../services/supabase_sync_service.dart';
import '../widgets/media_mode_selector.dart';
import '../widgets/question_detail_dialog.dart';
import 'auth_screen.dart';
import 'batch_result_screen.dart';
import 'compare_responses_screen.dart';
import 'image_crop_screen.dart';
import 'result_screen.dart';
import 'template_builder_screen.dart';

class RunDecisionScreen extends StatefulWidget {
  final DecisionTemplate template;
  final DecisionRepository repository;
  final GeminiDecisionsService decisionsService;
  final GeminiChatService? chatService;
  final ImageInputService imageInputService;
  final SupabaseAuthService? authService;
  final SupabaseSyncService? supabaseSyncService;
  final List<DecisionOutcome> initialTemplateHistory;
  final Future<void> Function() onOpenApiSettings;
  final ValueChanged<DecisionTemplate>? onTemplateUpdated;
  final ValueChanged<String>? onTemplateDeleted;
  final ValueChanged<DecisionOutcome>? onOutcomeSaved;
  final ValueChanged<DecisionOutcome>? onOutcomeDeleted;
  final bool isMarketPreview;
  final bool isMarketSaved;
  final Future<void> Function()? onSaveMarketTemplate;

  const RunDecisionScreen({
    super.key,
    required this.template,
    required this.repository,
    required this.decisionsService,
    this.chatService,
    required this.imageInputService,
    this.authService,
    this.supabaseSyncService,
    this.initialTemplateHistory = const <DecisionOutcome>[],
    required this.onOpenApiSettings,
    this.onTemplateUpdated,
    this.onTemplateDeleted,
    this.onOutcomeSaved,
    this.onOutcomeDeleted,
    this.isMarketPreview = false,
    this.isMarketSaved = false,
    this.onSaveMarketTemplate,
  });

  @override
  State<RunDecisionScreen> createState() => _RunDecisionScreenState();
}

class _RunDecisionScreenState extends State<RunDecisionScreen> {
  final TextEditingController _textController = TextEditingController();

  late final SupabaseAuthService _authService;
  StreamSubscription<SupabaseAuthUser?>? _authSubscription;
  SupabaseAuthUser? _signedInUser;

  late DecisionTemplate _template;
  late MediaType _activeMediaType;
  late List<DecisionOutcome> _templateHistory;
  late bool _isMarketSaved;

  final List<PickedImageData> _pickedImages = <PickedImageData>[];
  int _activeImageIndex = 0;
  bool _isDeciding = false;
  int _decidingImageIndex = 0;
  int _decidingTotalImages = 0;
  String? _errorBanner;
  bool _errorNeedsApiKey = false;

  bool get _isSignedIn => _signedInUser != null || _authService.isAuthenticated;

  bool get _canDecide {
    if (_isDeciding) return false;
    if (_activeMediaType == MediaType.image) {
      return _pickedImages.isNotEmpty;
    }
    return _textController.text.trim().isNotEmpty;
  }

  @override
  void initState() {
    super.initState();
    _authService = widget.authService ?? SupabaseAuthService();
    _signedInUser = _authService.currentUser;
    _authSubscription = _authService.authStateChanges.listen((user) {
      if (!mounted) return;
      setState(() => _signedInUser = user);
    });
    _template = widget.template;
    _activeMediaType =
        _template.mediaType.isAvailable ? _template.mediaType : MediaType.text;
    _templateHistory = List<DecisionOutcome>.from(widget.initialTemplateHistory);
    _isMarketSaved = widget.isMarketSaved;
    _textController.addListener(_onInputChanged);
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _textController.removeListener(_onInputChanged);
    _textController.dispose();
    super.dispose();
  }

  void _onInputChanged() {
    if (mounted) {
      setState(() {
        if (_errorBanner != null) _errorBanner = null;
      });
    }
  }

  Future<void> _openEditTemplate() async {
    final result = await Navigator.push<TemplateBuilderResult>(
      context,
      MaterialPageRoute<TemplateBuilderResult>(
        builder: (_) => TemplateBuilderScreen(existingTemplate: _template),
      ),
    );

    if (result == null || !mounted) return;

    if (result.deletedTemplateId != null) {
      await widget.repository.deleteTemplate(result.deletedTemplateId!);
      final sync = widget.supabaseSyncService;
      if (sync != null && sync.isConfigured) {
        unawaited(sync.deleteTemplate(result.deletedTemplateId!));
      }
      widget.onTemplateDeleted?.call(result.deletedTemplateId!);
      if (mounted) {
        Navigator.pop(context);
      }
      return;
    }

    final saved = result.savedTemplate;
    if (saved != null) {
      await widget.repository.saveTemplate(saved);
      final sync = widget.supabaseSyncService;
      if (sync != null && sync.isConfigured) {
        unawaited(sync.syncTemplate(saved));
      }
      widget.onTemplateUpdated?.call(saved);
      if (!mounted) return;
      setState(() {
        _template = saved;
        _activeMediaType =
            saved.mediaType.isAvailable ? saved.mediaType : MediaType.text;
      });
    }
  }

  Future<void> _confirmDeleteTemplate() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Template?'),
        content: Text(
          'Remove "${_template.name}" from your saved templates? Existing decision history will stay intact.',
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
    await widget.repository.deleteTemplate(_template.id);
    final sync = widget.supabaseSyncService;
    if (sync != null && sync.isConfigured) {
      unawaited(sync.deleteTemplate(_template.id));
    }
    widget.onTemplateDeleted?.call(_template.id);
    if (mounted) {
      Navigator.pop(context);
    }
  }

  Future<void> _openQuestionDetail(
    int questionIndex, {
    bool startInEditMode = false,
  }) async {
    if (questionIndex < 0 || questionIndex >= _template.questions.length) {
      return;
    }
    final originalTemplate = _template;
    final originalQuestion = _template.questions[questionIndex];

    final result = await QuestionDetailDialog.show(
      context,
      question: originalQuestion,
      questionIndex: questionIndex,
      totalQuestions: _template.questions.length,
      startInEditMode: startInEditMode,
    );

    if (result == null || !mounted) return;

    try {
      if (result.deleted) {
        if (_template.questions.length <= 1) return;
        final updatedQuestions =
            List<DecisionQuestion>.from(_template.questions)
              ..removeAt(questionIndex);
        final updatedTemplate =
            _template.copyWith(questions: updatedQuestions);
        if (!widget.isMarketPreview || _isMarketSaved) {
          await widget.repository.saveTemplate(updatedTemplate);
          final sync = widget.supabaseSyncService;
          if (sync != null && sync.isConfigured) {
            unawaited(sync.syncTemplate(updatedTemplate));
          }
          widget.onTemplateUpdated?.call(updatedTemplate);
        }
        if (!mounted) return;
        setState(() => _template = updatedTemplate);

        final messenger = ScaffoldMessenger.of(context);
        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(
          SnackBar(
            content: Text('Deleted "${originalQuestion.title}".'),
            action: SnackBarAction(
              label: 'Undo',
              onPressed: () async {
                try {
                  if (!widget.isMarketPreview || _isMarketSaved) {
                    await widget.repository.saveTemplate(originalTemplate);
                    final sync = widget.supabaseSyncService;
                    if (sync != null && sync.isConfigured) {
                      unawaited(sync.syncTemplate(originalTemplate));
                    }
                    widget.onTemplateUpdated?.call(originalTemplate);
                  }
                  if (!mounted) return;
                  setState(() => _template = originalTemplate);
                } catch (e) {
                  if (!mounted) return;
                  setState(() {
                    _errorBanner = 'Could not restore question: $e';
                  });
                }
              },
            ),
          ),
        );
        return;
      }

      final updatedQuestion = result.updatedQuestion;
      if (updatedQuestion != null) {
        final updatedQuestions =
            List<DecisionQuestion>.from(_template.questions);
        updatedQuestions[questionIndex] = updatedQuestion;
        final updatedTemplate =
            _template.copyWith(questions: updatedQuestions);
        if (!widget.isMarketPreview || _isMarketSaved) {
          await widget.repository.saveTemplate(updatedTemplate);
          final sync = widget.supabaseSyncService;
          if (sync != null && sync.isConfigured) {
            unawaited(sync.syncTemplate(updatedTemplate));
          }
          widget.onTemplateUpdated?.call(updatedTemplate);
        }
        if (!mounted) return;
        setState(() => _template = updatedTemplate);

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Updated "${updatedQuestion.title}".')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorBanner = 'Could not update template question: $e';
      });
    }
  }

  void _openCompare() {
    if (_templateHistory.length < 2) return;
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => CompareResponsesScreen(
          templateName: _template.name,
          prompt: _template.prompt,
          outcomes: _templateHistory,
        ),
      ),
    );
  }

  Future<void> _showMultipleImagesPopup(int imageCount) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: Icon(
          Icons.photo_library_rounded,
          color: Theme.of(dialogContext).colorScheme.primary,
        ),
        title: const Text('Multiple Images Selected'),
        content: Text(
          'You selected $imageCount images. The model will run separately for each image and save an individual result for every photo.',
        ),
        actions: [
          FilledButton(
            key: const Key('multi_image_notice_ok_button'),
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  Future<bool> _ensureSignedInForDevicePhotos({
    required String sourceLabel,
  }) async {
    if (_isSignedIn) return true;

    final hasSamples = _template.sampleImageAssets.isNotEmpty;
    final message = hasSamples
        ? 'Sign in with your Gmail account to use photos from $sourceLabel. Without signing in, you can still run decisions on sample images.'
        : 'Sign in with your Gmail account to run image decisions using photos from $sourceLabel.';

    final signedIn = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(
        settings: const RouteSettings(name: '/login-photo-gate'),
        builder: (authContext) => AuthScreen(
          authService: _authService,
          redirectMessage: message,
          onAuthenticated: () {
            if (authContext.mounted && Navigator.of(authContext).canPop()) {
              Navigator.of(authContext).pop(true);
            }
          },
          onContinueWithoutSignIn: () {
            if (authContext.mounted && Navigator.of(authContext).canPop()) {
              Navigator.of(authContext).pop(false);
            }
          },
        ),
      ),
    );

    if (!mounted) return false;
    final refreshedUser = _authService.currentUser;
    if (refreshedUser != _signedInUser) {
      setState(() => _signedInUser = refreshedUser);
    }
    return signedIn == true || _isSignedIn;
  }

  Future<void> _pickImage({required bool fromCamera}) async {
    final allowed = await _ensureSignedInForDevicePhotos(
      sourceLabel: fromCamera ? 'Camera' : 'Gallery',
    );
    if (!allowed || !mounted) return;

    try {
      if (fromCamera) {
        final picked = await widget.imageInputService.captureFromCamera();
        if (picked == null || !mounted) return;
        await _openTrimFlow(picked);
        return;
      }

      final pickedList = await widget.imageInputService.pickMultipleFromGallery();
      if (pickedList.isEmpty || !mounted) return;

      if (pickedList.length == 1 && _pickedImages.isEmpty) {
        await _openTrimFlow(pickedList.first);
        return;
      }

      final firstNewIndex = _pickedImages.length;
      setState(() {
        _pickedImages.addAll(pickedList);
        _activeImageIndex = firstNewIndex;
        _errorBanner = null;
      });

      if (_pickedImages.length > 1) {
        await _showMultipleImagesPopup(_pickedImages.length);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorBanner = 'Unable to access image: $e';
      });
    }
  }

  Future<void> _openTrimFlow(
    PickedImageData source, {
    int? replaceIndex,
  }) async {
    final resultBytes = await Navigator.push<Uint8List>(
      context,
      MaterialPageRoute<Uint8List>(
        builder: (_) => ImageTrimScreen(
          imageBytes: source.bytes,
          fileName: source.fileName,
        ),
      ),
    );

    if (resultBytes == null || !mounted) return;

    final PickedImageData finalImage;
    if (identical(resultBytes, source.bytes)) {
      finalImage = source;
    } else {
      finalImage = await widget.imageInputService.compressBytes(
        bytes: resultBytes,
        fileName: source.fileName,
        isSample: source.isSample,
      );
    }

    if (!mounted) return;
    final previousCount = _pickedImages.length;
    setState(() {
      if (replaceIndex != null &&
          replaceIndex >= 0 &&
          replaceIndex < _pickedImages.length) {
        _pickedImages[replaceIndex] = finalImage;
        _activeImageIndex = replaceIndex;
      } else {
        _pickedImages.add(finalImage);
        _activeImageIndex = _pickedImages.length - 1;
      }
      _errorBanner = null;
    });

    if (replaceIndex == null &&
        _pickedImages.length > 1 &&
        _pickedImages.length != previousCount) {
      await _showMultipleImagesPopup(_pickedImages.length);
    }
  }

  void _removeImageAt(int index) {
    if (index < 0 || index >= _pickedImages.length) return;
    setState(() {
      _pickedImages.removeAt(index);
      if (_pickedImages.isEmpty) {
        _activeImageIndex = 0;
      } else if (_activeImageIndex >= _pickedImages.length) {
        _activeImageIndex = _pickedImages.length - 1;
      }
    });
  }

  void _clearAllImages() {
    setState(() {
      _pickedImages.clear();
      _activeImageIndex = 0;
    });
  }

  Future<void> _runDecision() async {
    if (!_canDecide) return;

    if (_activeMediaType == MediaType.image &&
        _pickedImages.any((image) => !image.isSample) &&
        !_isSignedIn) {
      final allowed = await _ensureSignedInForDevicePhotos(
        sourceLabel: 'Camera or Gallery',
      );
      if (!allowed || !mounted) return;
    }

    FocusScope.of(context).unfocus();
    final isBatchImages =
        _activeMediaType == MediaType.image && _pickedImages.length > 1;

    setState(() {
      _isDeciding = true;
      _decidingImageIndex = isBatchImages ? 1 : 0;
      _decidingTotalImages = isBatchImages ? _pickedImages.length : 0;
      _errorBanner = null;
      _errorNeedsApiKey = false;
    });

    final effectiveTemplate = _template.mediaType == _activeMediaType
        ? _template
        : _template.copyWith(mediaType: _activeMediaType);

    if (isBatchImages) {
      await _runBatchImageDecisions(effectiveTemplate);
      return;
    }

    try {
      final pickedBytes = _activeMediaType == MediaType.image &&
              _pickedImages.isNotEmpty
          ? _pickedImages.first.bytes
          : null;
      final outcome = await widget.decisionsService.evaluate(
        template: effectiveTemplate,
        textInput: _textController.text,
        imageBytes: pickedBytes,
      );

      DecisionOutcome outcomeToSave = outcome;
      if (pickedBytes != null && pickedBytes.isNotEmpty) {
        final previewBytes =
            await widget.imageInputService.createHistoryPreviewBytes(
          pickedBytes,
        );
        outcomeToSave = outcome.copyWith(
          imageBase64: base64Encode(previewBytes),
        );
      }

      await widget.repository.saveOutcome(outcomeToSave);
      widget.onOutcomeSaved?.call(outcomeToSave);

      final sync = widget.supabaseSyncService;
      String? syncWarning;
      if (sync != null && sync.isConfigured) {
        final syncResult = await sync.syncDecisionResult(
          template: effectiveTemplate,
          outcome: outcomeToSave,
          textInput: _textController.text,
          imageBytes: pickedBytes,
          apiModel: widget.decisionsService.activeModelName,
          apiEndpoint: widget.decisionsService.activeEndpointUrl,
        );
        if (!syncResult.succeeded) {
          syncWarning = syncResult.errorMessage ??
              'Could not sync result to Supabase database.';
        }
      }

      final nextHistory = <DecisionOutcome>[
        outcomeToSave,
        ..._templateHistory.where((o) => o.id != outcomeToSave.id),
      ];

      if (!mounted) return;
      setState(() {
        _isDeciding = false;
        _decidingImageIndex = 0;
        _decidingTotalImages = 0;
        _templateHistory = nextHistory;
      });

      if (syncWarning != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Saved locally. Cloud sync warning: $syncWarning'),
            duration: const Duration(seconds: 5),
          ),
        );
      }

      final action = await Navigator.push<ResultAction>(
        context,
        MaterialPageRoute<ResultAction>(
          builder: (_) => ResultScreen(
            outcome: outcomeToSave,
            imagePreviewBytes: pickedBytes,
            templateHistory: nextHistory,
            allowDelete: true,
            chatService: widget.chatService,
            onOpenApiSettings: widget.onOpenApiSettings,
          ),
        ),
      );

      if (!mounted) return;
      if (action == ResultAction.delete) {
        await widget.repository.deleteOutcome(outcomeToSave.id);
        final sync = widget.supabaseSyncService;
        if (sync != null && sync.isConfigured) {
          unawaited(sync.deleteOutcome(outcomeToSave.id));
        }
        widget.onOutcomeDeleted?.call(outcomeToSave);
        setState(() {
          _templateHistory =
              _templateHistory.where((o) => o.id != outcomeToSave.id).toList();
        });
      } else if (action == ResultAction.done) {
        setState(() {
          _textController.clear();
          _pickedImages.clear();
          _activeImageIndex = 0;
        });
      }
    } on GeminiDecisionException catch (e) {
      if (!mounted) return;
      setState(() {
        _isDeciding = false;
        _decidingImageIndex = 0;
        _decidingTotalImages = 0;
        _errorBanner = e.message;
        _errorNeedsApiKey = e.isMissingApiKey;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isDeciding = false;
        _decidingImageIndex = 0;
        _decidingTotalImages = 0;
        _errorBanner = 'Unexpected error while deciding: $e';
        _errorNeedsApiKey = false;
      });
    }
  }

  Future<void> _runBatchImageDecisions(
    DecisionTemplate effectiveTemplate,
  ) async {
    final imagesToRun = List<PickedImageData>.from(_pickedImages);
    final batchResults = <BatchImageResult>[];
    var nextHistory = List<DecisionOutcome>.from(_templateHistory);
    String? batchSyncWarning;

    for (var i = 0; i < imagesToRun.length; i++) {
      if (!mounted) return;
      setState(() {
        _decidingImageIndex = i + 1;
        _decidingTotalImages = imagesToRun.length;
      });

      final image = imagesToRun[i];
      try {
        final outcome = await widget.decisionsService.evaluate(
          template: effectiveTemplate,
          textInput: _textController.text,
          imageBytes: image.bytes,
        );

        final previewBytes =
            await widget.imageInputService.createHistoryPreviewBytes(
          image.bytes,
        );
        final outcomeToSave = outcome.copyWith(
          imageBase64: base64Encode(previewBytes),
        );

        await widget.repository.saveOutcome(outcomeToSave);
        widget.onOutcomeSaved?.call(outcomeToSave);

        final sync = widget.supabaseSyncService;
        if (sync != null && sync.isConfigured) {
          final syncResult = await sync.syncDecisionResult(
            template: effectiveTemplate,
            outcome: outcomeToSave,
            textInput: _textController.text,
            imageBytes: image.bytes,
            apiModel: widget.decisionsService.activeModelName,
            apiEndpoint: widget.decisionsService.activeEndpointUrl,
          );
          if (!syncResult.succeeded && batchSyncWarning == null) {
            batchSyncWarning = syncResult.errorMessage ??
                'Could not sync one or more results to Supabase.';
          }
        }

        nextHistory = <DecisionOutcome>[
          outcomeToSave,
          ...nextHistory.where((o) => o.id != outcomeToSave.id),
        ];

        batchResults.add(
          BatchImageResult(
            imageNumber: i + 1,
            imageBytes: image.bytes,
            outcome: outcomeToSave,
          ),
        );
      } on GeminiDecisionException catch (e) {
        if (e.isMissingApiKey) {
          if (!mounted) return;
          setState(() {
            _isDeciding = false;
            _decidingImageIndex = 0;
            _decidingTotalImages = 0;
            _errorBanner = e.message;
            _errorNeedsApiKey = true;
          });
          return;
        }
        batchResults.add(
          BatchImageResult(
            imageNumber: i + 1,
            imageBytes: image.bytes,
            errorMessage: e.message,
          ),
        );
      } catch (e) {
        batchResults.add(
          BatchImageResult(
            imageNumber: i + 1,
            imageBytes: image.bytes,
            errorMessage: 'Unexpected error while deciding: $e',
          ),
        );
      }
    }

    if (!mounted) return;
    final hasAnySuccess = batchResults.any((r) => r.isSuccess);
    setState(() {
      _isDeciding = false;
      _decidingImageIndex = 0;
      _decidingTotalImages = 0;
      _templateHistory = nextHistory;
      if (!hasAnySuccess && batchResults.isNotEmpty) {
        _errorBanner = batchResults.first.errorMessage ??
            'Could not score any of the selected images.';
      }
    });

    if (!hasAnySuccess) return;

    if (batchSyncWarning != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Saved locally. Cloud sync warning: $batchSyncWarning'),
          duration: const Duration(seconds: 5),
        ),
      );
    }

    final action = await Navigator.push<ResultAction>(
      context,
      MaterialPageRoute<ResultAction>(
        builder: (_) => BatchResultScreen(
          templateName: effectiveTemplate.name,
          results: batchResults,
          templateHistory: nextHistory,
          chatService: widget.chatService,
          onOpenApiSettings: widget.onOpenApiSettings,
          onDeleteOutcome: (outcome) async {
            await widget.repository.deleteOutcome(outcome.id);
            final sync = widget.supabaseSyncService;
            if (sync != null && sync.isConfigured) {
              unawaited(sync.deleteOutcome(outcome.id));
            }
            widget.onOutcomeDeleted?.call(outcome);
            if (mounted) {
              setState(() {
                _templateHistory = _templateHistory
                    .where((o) => o.id != outcome.id)
                    .toList();
              });
            }
          },
        ),
      ),
    );

    if (!mounted) return;
    if (action == ResultAction.done) {
      setState(() {
        _textController.clear();
        _pickedImages.clear();
        _activeImageIndex = 0;
      });
    }
  }

  Future<void> _loadSampleImageAsset(String assetPath) async {
    try {
      final data = await rootBundle.load(assetPath);
      final bytes = data.buffer.asUint8List();
      final fileName = assetPath.split('/').last;
      if (!mounted) return;
      setState(() {
        _pickedImages
          ..clear()
          ..add(
            PickedImageData(
              bytes: bytes,
              fileName: fileName,
              isSample: true,
            ),
          );
        _activeImageIndex = 0;
        _errorBanner = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorBanner = 'Could not load sample image.';
      });
    }
  }

  Future<void> _handleSaveMarket() async {
    if (widget.onSaveMarketTemplate == null || _isMarketSaved) return;
    await widget.onSaveMarketTemplate!();
    if (!mounted) return;
    setState(() => _isMarketSaved = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Saved "${_template.name}" to your Templates.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _template.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          if (widget.isMarketPreview && widget.onSaveMarketTemplate != null)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilledButton.tonalIcon(
                onPressed: _isMarketSaved ? null : _handleSaveMarket,
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                icon: Icon(
                  _isMarketSaved
                      ? Icons.check_rounded
                      : Icons.bookmark_add_outlined,
                  size: 16,
                ),
                label: Text(_isMarketSaved ? 'Saved' : 'Save'),
              ),
            )
          else
            PopupMenuButton<String>(
              key: const Key('run_decision_more_menu'),
              tooltip: 'Template options',
              icon: const Icon(Icons.more_vert_rounded),
              onSelected: (value) {
                switch (value) {
                  case 'edit':
                    _openEditTemplate();
                    break;
                  case 'compare':
                    _openCompare();
                    break;
                  case 'delete':
                    _confirmDeleteTemplate();
                    break;
                }
              },
              itemBuilder: (_) => <PopupMenuEntry<String>>[
                const PopupMenuItem<String>(
                  value: 'edit',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.tune_rounded, size: 19),
                    title: Text('Edit template'),
                  ),
                ),
                if (_templateHistory.length >= 2)
                  PopupMenuItem<String>(
                    value: 'compare',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading:
                          const Icon(Icons.compare_arrows_rounded, size: 19),
                      title: Text('Compare (${_templateHistory.length} runs)'),
                    ),
                  ),
                PopupMenuItem<String>(
                  value: 'delete',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.delete_outline_rounded,
                      size: 19,
                      color: colorScheme.error,
                    ),
                    title: Text(
                      'Delete template',
                      style: TextStyle(color: colorScheme.error),
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
        children: [
          if (!_template.isMultiQuestion) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
              child: Text(
                _template.prompt,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  height: 1.3,
                ),
              ),
            ),
          ],
          if (_template.mediaType != MediaType.image) ...[
            MediaModeSelector(
              selected: _activeMediaType,
              onChanged: (next) {
                setState(() {
                  _activeMediaType = next;
                  _errorBanner = null;
                });
              },
              compact: true,
            ),
            const SizedBox(height: 14),
          ],
          _DecisionInputCard(
            mediaType: _activeMediaType,
            textController: _textController,
            pickedImages: _pickedImages,
            activeImageIndex: _activeImageIndex,
            sampleImageAssets: _template.sampleImageAssets,
            isSignedIn: _isSignedIn,
            onSignInPressed: () => _ensureSignedInForDevicePhotos(
              sourceLabel: 'Camera or Gallery',
            ),
            onSelectSampleAsset: _loadSampleImageAsset,
            onSelectImageIndex: (index) =>
                setState(() => _activeImageIndex = index),
            onTakePhoto: () => _pickImage(fromCamera: true),
            onPickGallery: () => _pickImage(fromCamera: false),
            onTrimActiveImage: _pickedImages.isNotEmpty
                ? () => _openTrimFlow(
                      _pickedImages[_activeImageIndex],
                      replaceIndex: _activeImageIndex,
                    )
                : null,
            onRemoveActiveImage: _pickedImages.isNotEmpty
                ? () => _removeImageAt(_activeImageIndex)
                : null,
            onClearAllImages:
                _pickedImages.length > 1 ? _clearAllImages : null,
          ),
          const SizedBox(height: 16),
          _TemplateSummaryCard(
            template: _template,
            savedRunCount: _templateHistory.length,
            onCompareRuns: _openCompare,
            onTapQuestion: (index) => _openQuestionDetail(index),
          ),
          if (_errorBanner != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colorScheme.errorContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    size: 20,
                    color: colorScheme.onErrorContainer,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _errorBanner!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onErrorContainer,
                          ),
                        ),
                        if (_errorNeedsApiKey) ...[
                          const SizedBox(height: 8),
                          FilledButton.tonalIcon(
                            onPressed: () async {
                              await widget.onOpenApiSettings();
                              if (mounted &&
                                  widget.decisionsService.hasApiKey) {
                                setState(() {
                                  _errorBanner = null;
                                  _errorNeedsApiKey = false;
                                });
                              }
                            },
                            style: FilledButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: const Icon(Icons.key_rounded, size: 16),
                            label: const Text('Set API Key'),
                          ),
                        ],
                      ],
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: () => setState(() {
                      _errorBanner = null;
                      _errorNeedsApiKey = false;
                    }),
                    icon: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: colorScheme.onErrorContainer,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          decoration: BoxDecoration(
            color: colorScheme.surface,
            border: Border(
              top: BorderSide(color: colorScheme.outlineVariant),
            ),
          ),
          child: FilledButton(
            onPressed: _canDecide ? _runDecision : null,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: _isDeciding
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: colorScheme.onPrimary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        _decidingTotalImages > 1
                            ? 'Scoring image $_decidingImageIndex of $_decidingTotalImages...'
                            : 'Scoring options...',
                      ),
                    ],
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.auto_awesome_rounded),
                      const SizedBox(width: 8),
                      Text(
                        _activeMediaType == MediaType.image &&
                                _pickedImages.length > 1
                            ? 'Decide Separately (${_pickedImages.length} images)'
                            : 'Score It',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _TemplateSummaryCard extends StatelessWidget {
  final DecisionTemplate template;
  final int savedRunCount;
  final VoidCallback onCompareRuns;
  final ValueChanged<int> onTapQuestion;

  const _TemplateSummaryCard({
    required this.template,
    required this.savedRunCount,
    required this.onCompareRuns,
    required this.onTapQuestion,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isLight = theme.brightness == Brightness.light;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isLight ? Colors.white : colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: template.isMultiQuestion
                      ? null
                      : () => onTapQuestion(0),
                  borderRadius: BorderRadius.circular(8),
                  child: Text(
                    template.isMultiQuestion
                        ? '${template.name} (${template.questions.length} questions)'
                        : 'Scoring Options & Criteria',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              if (savedRunCount >= 2)
                FilledButton.tonalIcon(
                  onPressed: onCompareRuns,
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  icon: const Icon(Icons.compare_arrows_rounded, size: 16),
                  label: Text('Compare ($savedRunCount)'),
                ),
            ],
          ),
          if (template.description != null &&
              template.description!.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              template.description!.trim(),
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
          ],
          if (template.isMultiQuestion) ...[
            const SizedBox(height: 10),
            ...List<Widget>.generate(template.questions.length, (i) {
              final q = template.questions[i];
              final previewOptions = q.effectiveOptions;
              return Padding(
                padding: EdgeInsets.only(
                  bottom: i < template.questions.length - 1 ? 8 : 0,
                ),
                child: Material(
                  color: colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    onTap: () => onTapQuestion(i),
                    borderRadius: BorderRadius.circular(14),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Container(
                            width: 24,
                            height: 24,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: colorScheme.primaryContainer,
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              '${i + 1}',
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: colorScheme.onPrimaryContainer,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        q.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.labelLarge
                                            ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      q.questionType == QuestionType.trueFalse
                                          ? 'Yes / No'
                                          : '${q.questionType.shortLabel} • ${previewOptions.length}',
                                      style:
                                          theme.textTheme.labelSmall?.copyWith(
                                        color: colorScheme.onSurfaceVariant,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  q.prompt,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                if (q.questionType !=
                                        QuestionType.trueFalse &&
                                    previewOptions.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 4,
                                    runSpacing: 4,
                                    children: [
                                      ...previewOptions.take(3).map(
                                            (opt) => Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: colorScheme.surface,
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                              child: Text(
                                                opt,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: theme
                                                    .textTheme.labelSmall
                                                    ?.copyWith(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          ),
                                      if (previewOptions.length > 3)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color:
                                                colorScheme.secondaryContainer,
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                          child: Text(
                                            '+${previewOptions.length - 3} more',
                                            style: theme.textTheme.labelSmall
                                                ?.copyWith(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              color: colorScheme
                                                  .onSecondaryContainer,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          ] else ...[
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => onTapQuestion(0),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (template.rubric != null &&
                          template.rubric!.trim().isNotEmpty) ...[
                        Text(
                          template.rubric!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          ...template.effectiveOptions.take(12).map(
                                (opt) => Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colorScheme.surfaceContainerLow,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    opt,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                          if (template.effectiveOptions.length > 12)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: colorScheme.secondaryContainer,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '+${template.effectiveOptions.length - 12} more',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: colorScheme.onSecondaryContainer,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DecisionInputCard extends StatelessWidget {
  final MediaType mediaType;
  final TextEditingController textController;
  final List<PickedImageData> pickedImages;
  final int activeImageIndex;
  final List<String> sampleImageAssets;
  final bool isSignedIn;
  final VoidCallback? onSignInPressed;
  final ValueChanged<String>? onSelectSampleAsset;
  final ValueChanged<int> onSelectImageIndex;
  final VoidCallback onTakePhoto;
  final VoidCallback onPickGallery;
  final VoidCallback? onTrimActiveImage;
  final VoidCallback? onRemoveActiveImage;
  final VoidCallback? onClearAllImages;

  const _DecisionInputCard({
    required this.mediaType,
    required this.textController,
    required this.pickedImages,
    required this.activeImageIndex,
    this.sampleImageAssets = const <String>[],
    this.isSignedIn = false,
    this.onSignInPressed,
    this.onSelectSampleAsset,
    required this.onSelectImageIndex,
    required this.onTakePhoto,
    required this.onPickGallery,
    required this.onTrimActiveImage,
    required this.onRemoveActiveImage,
    required this.onClearAllImages,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final isLight = theme.brightness == Brightness.light;
    if (mediaType == MediaType.text) {
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: isLight ? Colors.white : colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'What is the situation?',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: textController,
              maxLines: 6,
              minLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText:
                    'Add details, constraints, or how you feel right now...',
              ),
            ),
          ],
        ),
      );
    }

    final safeIndex = pickedImages.isEmpty
        ? 0
        : activeImageIndex.clamp(0, pickedImages.length - 1);
    final activeImage = pickedImages.isEmpty ? null : pickedImages[safeIndex];
    final isMulti = pickedImages.length > 1;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isLight ? Colors.white : colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                isMulti
                    ? 'Attached Photos (${pickedImages.length})'
                    : 'Add a Photo',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              if (onClearAllImages != null)
                TextButton(
                  onPressed: onClearAllImages,
                  style: TextButton.styleFrom(
                    foregroundColor: colorScheme.error,
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: const Text('Clear All'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (activeImage == null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      Icons.add_a_photo_outlined,
                      size: 26,
                      color: colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    isSignedIn
                        ? 'Take a photo or choose one or more from your gallery'
                        : sampleImageAssets.isNotEmpty
                            ? 'Try a sample photo below, or sign in with Gmail to use Camera or Gallery'
                            : 'Sign in with Gmail to take a photo or choose from your gallery',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      FilledButton.icon(
                        key: const Key('decision_camera_button'),
                        onPressed: onTakePhoto,
                        icon: const Icon(Icons.photo_camera_outlined, size: 18),
                        label: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('Camera'),
                            if (!isSignedIn) ...[
                              const SizedBox(width: 5),
                              const Icon(Icons.lock_outline_rounded, size: 14),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      FilledButton.tonalIcon(
                        key: const Key('decision_gallery_button'),
                        onPressed: onPickGallery,
                        icon:
                            const Icon(Icons.photo_library_outlined, size: 18),
                        label: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('Gallery'),
                            if (!isSignedIn) ...[
                              const SizedBox(width: 5),
                              const Icon(Icons.lock_outline_rounded, size: 14),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (!isSignedIn) ...[
                    const SizedBox(height: 10),
                    InkWell(
                      key: const Key('decision_photo_signin_hint'),
                      onTap: onSignInPressed,
                      borderRadius: BorderRadius.circular(999),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.lock_outline_rounded,
                              size: 14,
                              color: colorScheme.primary,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'Sign in with Gmail to unlock Camera & Gallery',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colorScheme.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (sampleImageAssets.isNotEmpty &&
                      onSelectSampleAsset != null) ...[
                    const SizedBox(height: 18),
                    Text(
                      isSignedIn
                          ? (sampleImageAssets.length == 1
                              ? 'Or try the built-in sample photo'
                              : 'Or try a built-in sample photo')
                          : (sampleImageAssets.length == 1
                              ? 'Try the built-in sample photo (no sign-in needed)'
                              : 'Try a built-in sample photo (no sign-in needed)'),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      alignment: WrapAlignment.center,
                      children: List<Widget>.generate(
                        sampleImageAssets.length,
                        (index) {
                          final assetPath = sampleImageAssets[index];
                          return InkWell(
                            key: Key('sample_photo_option_$index'),
                            onTap: () => onSelectSampleAsset!(assetPath),
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: colorScheme.surface,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: colorScheme.outlineVariant,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(9),
                                    child: Image.asset(
                                      assetPath,
                                      width: 44,
                                      height: 44,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) => Container(
                                        width: 44,
                                        height: 44,
                                        color: colorScheme.primaryContainer,
                                        child: Icon(
                                          Icons.image_outlined,
                                          size: 20,
                                          color: colorScheme.onPrimaryContainer,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: Text(
                                      sampleImageAssets.length == 1
                                          ? 'Use Sample'
                                          : 'Sample ${index + 1}',
                                      style:
                                          theme.textTheme.labelLarge?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: colorScheme.primary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  children: [
                    Container(
                      height: 210,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: colorScheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: colorScheme.outlineVariant),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Image.memory(
                        activeImage.bytes,
                        key: const Key('run_decision_picked_image'),
                        height: 210,
                        width: double.infinity,
                        fit: BoxFit.contain,
                        gaplessPlayback: true,
                      ),
                    ),
                    if (isMulti)
                      Positioned(
                        top: 8,
                        left: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.68),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${safeIndex + 1} / ${pickedImages.length}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: IconButton.filledTonal(
                        tooltip: 'Remove picture',
                        onPressed: onRemoveActiveImage,
                        icon: const Icon(Icons.close_rounded, size: 18),
                      ),
                    ),
                    Positioned(
                      bottom: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          activeImage.isSample
                              ? 'Sample • JPEG • ${activeImage.formattedSize}'
                              : 'JPEG • ${activeImage.formattedSize}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (isMulti) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 60,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: pickedImages.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final selected = index == safeIndex;
                        return InkWell(
                          key: Key('picked_image_thumb_$index'),
                          onTap: () => onSelectImageIndex(index),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              color: colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: selected
                                    ? colorScheme.primary
                                    : colorScheme.outlineVariant,
                                width: selected ? 2.2 : 1,
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Image.memory(
                                  pickedImages[index].bytes,
                                  fit: BoxFit.contain,
                                  gaplessPlayback: true,
                                ),
                                Positioned(
                                  left: 3,
                                  top: 3,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? colorScheme.primary
                                          : Colors.black.withValues(alpha: 0.65),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      '${index + 1}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.secondaryContainer.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 16,
                          color: colorScheme.onSecondaryContainer,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Model will run separately for each of the ${pickedImages.length} images.',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSecondaryContainer,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    if (onTrimActiveImage != null)
                      TextButton.icon(
                        onPressed: onTrimActiveImage,
                        icon: const Icon(Icons.crop_rounded, size: 18),
                        label: const Text('Trim'),
                      ),
                    TextButton.icon(
                      key: const Key('decision_add_camera_button'),
                      onPressed: onTakePhoto,
                      icon: const Icon(Icons.photo_camera_outlined, size: 18),
                      label: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('Add Camera'),
                          if (!isSignedIn) ...[
                            const SizedBox(width: 4),
                            const Icon(Icons.lock_outline_rounded, size: 14),
                          ],
                        ],
                      ),
                    ),
                    TextButton.icon(
                      key: const Key('decision_add_gallery_button'),
                      onPressed: onPickGallery,
                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                      label: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('Add Gallery'),
                          if (!isSignedIn) ...[
                            const SizedBox(width: 4),
                            const Icon(Icons.lock_outline_rounded, size: 14),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          const SizedBox(height: 12),
          TextField(
            controller: textController,
            maxLines: 3,
            minLines: 1,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Add a quick note (optional)',
              hintText: 'e.g., Prefer casual, under \$40',
            ),
          ),
        ],
      ),
    );
  }
}
