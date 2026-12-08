import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../navigation/app_route_registry.dart';
import '../navigation/assistant_action_registry.dart';
import '../navigation/assistant_conversation_store.dart';
import '../navigation/assistant_local_preferences.dart';
import '../navigation/navigation_service.dart';
import '../navigation/system_knowledge_registry.dart';
import '../navigation/guided_workflow_engine.dart';
import '../localization/top_gym_text.dart';

typedef AssistantNavigate = void Function(AppRouteId destination);
typedef AssistantRecordOpen = void Function(AssistantRecordResult record);

Future<void> showAssistantWorkspace({
  required BuildContext context,
  required String userId,
  String workspaceId = 'default',
  required ValueListenable<AppRouteId> currentRoute,
  required Set<String> permissions,
  required AssistantNavigate onNavigate,
  AssistantRecordOpen? onOpenRecord,
  required List<AssistantQuickAction> quickActions,
  AssistantRecordSearch? recordSearch,
  required AssistantLocalPreferences preferences,
  required GuidedWorkflowSession workflowSession,
  GuideTargetRegistration? explainTarget,
  bool commandMode = false,
  AssistantConversationStore conversationStore =
      AssistantConversationStore.instance,
}) => showDialog<void>(
  context: context,
  barrierColor: Colors.black.withValues(alpha: .28),
  builder: (_) => AssistantWorkspaceDialog(
    userId: userId,
    workspaceId: workspaceId,
    currentRoute: currentRoute,
    permissions: permissions,
    onNavigate: onNavigate,
    onOpenRecord: onOpenRecord,
    quickActions: quickActions,
    recordSearch: recordSearch,
    preferences: preferences,
    workflowSession: workflowSession,
    explainTarget: explainTarget,
    commandMode: commandMode,
    conversationStore: conversationStore,
  ),
);

class AssistantWorkspaceDialog extends StatefulWidget {
  const AssistantWorkspaceDialog({
    required this.userId,
    this.workspaceId = 'default',
    required this.currentRoute,
    required this.permissions,
    required this.onNavigate,
    this.onOpenRecord,
    required this.quickActions,
    this.recordSearch,
    required this.preferences,
    required this.workflowSession,
    this.explainTarget,
    this.commandMode = false,
    this.conversationStore = AssistantConversationStore.instance,
    super.key,
  });

  final ValueListenable<AppRouteId> currentRoute;
  final String userId;
  final String workspaceId;
  final Set<String> permissions;
  final AssistantNavigate onNavigate;
  final AssistantRecordOpen? onOpenRecord;
  final List<AssistantQuickAction> quickActions;
  final AssistantRecordSearch? recordSearch;
  final AssistantLocalPreferences preferences;
  final GuidedWorkflowSession workflowSession;
  final GuideTargetRegistration? explainTarget;
  final bool commandMode;
  final AssistantConversationStore conversationStore;

  @override
  State<AssistantWorkspaceDialog> createState() =>
      _AssistantWorkspaceDialogState();
}

class _AssistantWorkspaceDialogState extends State<AssistantWorkspaceDialog> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  final _navigationService = const NavigationService();
  late final _AssistantConversationSession _conversationSession =
      _AssistantConversationMemory.forScope(
        widget.userId,
        widget.workspaceId,
        widget.conversationStore.permissionScope(widget.permissions),
      );
  List<AssistantConversationMessage> get _messages =>
      _conversationSession.active.messages;
  List<NavigationResult> _results = [];
  List<AssistantQuickAction> _actionResults = [];
  List<AssistantRecordResult> _recordResults = [];
  Timer? _recordSearchTimer;
  int _recordSearchGeneration = 0;
  bool _recordSearchBusy = false;
  bool _recordSearchFailed = false;
  String _commandFilter = 'all';
  bool _welcomeInitialized = false;
  bool _conversationStorageError = false;
  bool _skipConversationSaveUntilUserPrompt = false;
  Timer? _conversationSaveTimer;

  bool get _english => topGymIsEnglish(context);
  String _text(String ar, String en) => _english ? en : ar;
  List<NavigationResult> get _visibleRouteResults => switch (_commandFilter) {
    'actions' => const [],
    'records' => const [],
    'reports' =>
      _results
          .where(
            (result) =>
                result.route.id == AppRouteId.reports ||
                result.route.id == AppRouteId.storeReports,
          )
          .toList(growable: false),
    'settings' =>
      _results
          .where((result) => result.route.id == AppRouteId.settings)
          .toList(growable: false),
    'help' =>
      _results
          .where(
            (result) =>
                SystemKnowledgeRegistry.forRoute(result.route.id) != null,
          )
          .toList(growable: false),
    _ => _results,
  };
  List<AssistantQuickAction> get _visibleActionResults =>
      _commandFilter == 'screens' ||
          _commandFilter == 'records' ||
          _commandFilter == 'reports' ||
          _commandFilter == 'settings' ||
          _commandFilter == 'help'
      ? const []
      : _actionResults;
  List<AssistantRecordResult> get _visibleRecordResults =>
      _commandFilter == 'all' || _commandFilter == 'records'
      ? _recordResults
      : const [];

  @override
  void initState() {
    super.initState();
    widget.currentRoute.addListener(_routeChanged);
    widget.preferences.addListener(_preferencesChanged);
    _restoreConversationHistory();
    if (widget.commandMode) _focusNode.requestFocus();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_welcomeInitialized) return;
    _welcomeInitialized = true;
    if (_messages.isEmpty) {
      _addWelcomeMessage();
      _scheduleConversationSave();
    }
    final target = widget.explainTarget;
    if (target != null) {
      _appendMessage(
        _english
            ? (target.explanationEn ??
                  'No verified explanation is registered for this control yet.')
            : (target.explanationAr ??
                  'لا يوجد شرح موثّق لهذا العنصر حتى الآن.'),
        false,
      );
    }
  }

  void _addWelcomeMessage() => _appendMessage(
    _text(
      'مرحبًا! أستطيع شرح الشاشات المسجلة ومساعدتك في الوصول إلى وجهة مسموح بها. يعمل هذا الإصدار محليًا ولا يتصل بمزوّد AI سحابي.',
      'Hello! I can explain registered screens and help you reach an authorized destination. This version works locally and does not connect to a cloud AI provider.',
    ),
    false,
  );

  void _routeChanged() {
    if (mounted) {
      setState(() {
        _results = _navigationService.search(
          _controller.text,
          widget.permissions,
          currentRoute: widget.currentRoute.value,
        );
        _actionResults = _searchActions(_controller.text);
      });
    }
  }

  void _preferencesChanged() {
    if (mounted) {
      setState(() {});
      if (!widget.preferences.conversationPersistenceEnabled) {
        _conversationSaveTimer?.cancel();
        unawaited(_clearPersistedAssistantState());
      }
    }
  }

  Future<void> _clearPersistedAssistantState() async {
    try {
      await widget.conversationStore.clear(
        userId: widget.userId,
        workspaceId: widget.workspaceId,
      );
      if (mounted && _conversationStorageError) {
        setState(() => _conversationStorageError = false);
      }
    } on Object {
      if (mounted) setState(() => _conversationStorageError = true);
    }
  }

  void _resumeSavedWorkflow() {
    final session = widget.workflowSession;
    final workflow = session.workflow;
    final step = session.step;
    if (!session.paused ||
        workflow == null ||
        step == null ||
        !widget.permissions.containsAll(workflow.requiredPermissions) ||
        !_navigationService.canOpen(
          AppRouteRegistry.of(step.route),
          widget.permissions,
        )) {
      session.cancel();
      return;
    }
    session.resume();
    Navigator.of(context).pop();
    widget.onNavigate(step.route);
  }

  Future<void> _restoreConversationHistory() async {
    if (widget.commandMode ||
        !widget.preferences.conversationPersistenceEnabled) {
      return;
    }
    try {
      final saved = await widget.conversationStore.load(
        userId: widget.userId,
        workspaceId: widget.workspaceId,
        permissions: widget.permissions,
      );
      if (!mounted || saved.isEmpty) return;
      setState(() {
        _conversationSession.restore(saved);
        _conversationStorageError = false;
      });
    } on Object {
      if (mounted) setState(() => _conversationStorageError = true);
    }
  }

  void _appendMessage(String text, bool fromUser) {
    if (fromUser) _skipConversationSaveUntilUserPrompt = false;
    _messages.add(AssistantConversationMessage(text, fromUser));
    final conversation = _conversationSession.active;
    conversation.updatedAt = DateTime.now().toUtc();
    if (fromUser && conversation.title == 'New conversation') {
      final title = text.trim().replaceAll(RegExp(r'\s+'), ' ');
      conversation.title = title.length > 52
          ? '${title.substring(0, 49)}…'
          : title;
    }
    if (!_skipConversationSaveUntilUserPrompt) _scheduleConversationSave();
  }

  void _scheduleConversationSave() {
    if (widget.commandMode ||
        !widget.preferences.conversationPersistenceEnabled ||
        _skipConversationSaveUntilUserPrompt) {
      return;
    }
    _conversationSaveTimer?.cancel();
    _conversationSaveTimer = Timer(
      const Duration(milliseconds: 350),
      _saveConversations,
    );
  }

  Future<void> _saveConversations() async {
    if (widget.commandMode ||
        !widget.preferences.conversationPersistenceEnabled ||
        _skipConversationSaveUntilUserPrompt) {
      return;
    }
    try {
      await widget.conversationStore.save(
        userId: widget.userId,
        workspaceId: widget.workspaceId,
        permissions: widget.permissions,
        conversations: _conversationSession.conversations,
      );
      if (mounted && _conversationStorageError) {
        setState(() => _conversationStorageError = false);
      }
    } on Object {
      if (mounted && !_conversationStorageError) {
        setState(() => _conversationStorageError = true);
      }
    }
  }

  Future<void> _showConversationHistory() async {
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const ValueKey('assistant-history-dialog'),
        title: Text(_text('سجل المحادثات', 'Conversation history')),
        content: SizedBox(
          width: 420,
          height: 360,
          child: _conversationSession.conversations.isEmpty
              ? Center(
                  child: Text(
                    _text('لا توجد محادثات محفوظة.', 'No conversations yet.'),
                  ),
                )
              : ListView.builder(
                  itemCount: _conversationSession.conversations.length,
                  itemBuilder: (context, index) {
                    final conversation =
                        _conversationSession.conversations[index];
                    return ListTile(
                      key: ValueKey('assistant-history-${conversation.id}'),
                      leading: const Icon(Icons.chat_bubble_outline_rounded),
                      title: Text(
                        conversation.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${conversation.messages.length} ${_text('رسالة', 'messages')}',
                      ),
                      trailing: IconButton(
                        key: ValueKey(
                          'assistant-delete-history-${conversation.id}',
                        ),
                        tooltip: _text('حذف المحادثة', 'Delete conversation'),
                        onPressed: () => Navigator.of(
                          dialogContext,
                        ).pop('delete:${conversation.id}'),
                        icon: const Icon(Icons.delete_outline_rounded),
                      ),
                      onTap: () =>
                          Navigator.of(dialogContext).pop(conversation.id),
                    );
                  },
                ),
        ),
        actions: [
          TextButton(
            key: const ValueKey('assistant-clear-all-history'),
            onPressed: _conversationSession.conversations.isEmpty
                ? null
                : () => Navigator.of(dialogContext).pop('clear-all'),
            child: Text(_text('مسح السجل', 'Clear history')),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(_text('إغلاق', 'Close')),
          ),
        ],
      ),
    );
    if (!mounted || result == null) return;
    if (result == 'clear-all') {
      setState(() {
        _conversationSession.clear();
        _conversationSession.startNew();
        _skipConversationSaveUntilUserPrompt = true;
        _addWelcomeMessage();
      });
      _conversationSaveTimer?.cancel();
      try {
        await widget.conversationStore.clear(
          userId: widget.userId,
          workspaceId: widget.workspaceId,
        );
        _conversationStorageError = false;
      } on Object {
        _conversationStorageError = true;
      }
      if (mounted) setState(() {});
      return;
    }
    if (result.startsWith('delete:')) {
      final id = result.substring('delete:'.length);
      setState(() {
        final wasActive = _conversationSession.active.id == id;
        _conversationSession.remove(id);
        if (_conversationSession.conversations.isEmpty) {
          _conversationSession.startNew();
          _addWelcomeMessage();
        } else if (wasActive) {
          _conversationSession.activate(
            _conversationSession.conversations.first.id,
          );
        }
      });
      _scheduleConversationSave();
      return;
    }
    setState(() => _conversationSession.activate(result));
  }

  void _startNewConversation() {
    setState(() {
      _conversationSession.startNew();
      _addWelcomeMessage();
    });
    _scheduleConversationSave();
  }

  @override
  void dispose() {
    widget.currentRoute.removeListener(_routeChanged);
    widget.preferences.removeListener(_preferencesChanged);
    _recordSearchTimer?.cancel();
    _conversationSaveTimer?.cancel();
    if (!widget.commandMode &&
        widget.preferences.conversationPersistenceEnabled) {
      unawaited(_saveConversations());
    }
    _recordSearchGeneration++;
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _searchChanged(String value) {
    setState(() {
      _results = _navigationService.search(
        value,
        widget.permissions,
        currentRoute: widget.currentRoute.value,
      );
      _actionResults = _searchActions(value);
    });
    _scheduleRecordSearch(value);
  }

  void _scheduleRecordSearch(String query) {
    _recordSearchTimer?.cancel();
    final generation = ++_recordSearchGeneration;
    final normalized = NavigationService.normalize(query);
    if (!widget.commandMode ||
        widget.recordSearch == null ||
        normalized.length < 2) {
      if (_recordResults.isNotEmpty ||
          _recordSearchBusy ||
          _recordSearchFailed) {
        setState(() {
          _recordResults = const [];
          _recordSearchBusy = false;
          _recordSearchFailed = false;
        });
      }
      return;
    }
    setState(() {
      _recordResults = const [];
      _recordSearchBusy = true;
      _recordSearchFailed = false;
    });
    _recordSearchTimer = Timer(const Duration(milliseconds: 250), () async {
      if (!mounted || generation != _recordSearchGeneration) return;
      setState(() {
        _recordSearchBusy = true;
        _recordSearchFailed = false;
      });
      try {
        final results = await widget.recordSearch!(query.trim());
        if (!mounted || generation != _recordSearchGeneration) return;
        setState(() {
          _recordResults = results.take(10).toList(growable: false);
          _recordSearchBusy = false;
        });
      } on Object {
        if (!mounted || generation != _recordSearchGeneration) return;
        setState(() {
          _recordResults = const [];
          _recordSearchBusy = false;
          _recordSearchFailed = true;
        });
      }
    });
  }

  List<AssistantQuickAction> _searchActions(String query) {
    final term = NavigationService.normalize(query);
    if (term.isEmpty) return const [];
    return widget.quickActions
        .where((action) {
          final candidates = [
            action.id.replaceAll('.', ' '),
            action.labelAr,
            action.labelEn,
            ...action.aliasesAr,
            ...action.aliasesEn,
          ].map(NavigationService.normalize);
          return candidates.any(
            (candidate) =>
                candidate == term ||
                candidate.contains(term) ||
                term.contains(candidate),
          );
        })
        .toList(growable: false);
  }

  void _submit() {
    final input = _controller.text.trim();
    if (input.isEmpty) return;
    if (widget.commandMode) {
      if (_visibleActionResults.isNotEmpty) {
        _runAction(_visibleActionResults.first);
        return;
      }
      if (_visibleRecordResults.isNotEmpty) {
        _selectRecord(_visibleRecordResults.first);
        return;
      }
      if (_visibleRouteResults.isNotEmpty) {
        _selectRoute(_visibleRouteResults.first.route);
        return;
      }
    }
    final intent = _navigationService.classify(input);
    final requestedWorkflow = GuidedWorkflowRegistry.matchRequest(
      input,
      widget.permissions,
    );
    setState(() {
      _appendMessage(input, true);
      _controller.clear();
      _results = _navigationService.search(
        input,
        widget.permissions,
        currentRoute: widget.currentRoute.value,
      );
      _actionResults = _searchActions(input);
      final response = requestedWorkflow == null
          ? _responseFor(input, intent)
          : _text(
              'سأرشدك خطوة بخطوة في ${requestedWorkflow.titleAr}. ستظل كل عملية حفظ خاضعة للتحقق والصلاحيات الحالية.',
              'I will guide you through ${requestedWorkflow.titleEn}. Every save remains subject to the existing validation and permissions.',
            );
      _appendMessage(response, false);
    });
    if (requestedWorkflow != null) {
      _startWorkflow(requestedWorkflow.id);
    } else if (intent == AssistantIntentKind.createMember) {
      _startWorkflow('member.registration');
    } else if (intent == AssistantIntentKind.createExpense) {
      _startWorkflow('expense.registration');
    } else if (intent == AssistantIntentKind.recordAttendance) {
      _startWorkflow('attendance.checkin');
    } else if (intent == AssistantIntentKind.recordCheckout) {
      _startWorkflow('attendance.checkout');
    } else if (intent == AssistantIntentKind.createSession) {
      _startWorkflow('session.registration');
    }
  }

  void _selectRoute(AppRouteDefinition route) {
    widget.onNavigate(route.id);
    widget.preferences.recordVisit(route.id.name);
    if (widget.commandMode && mounted) Navigator.of(context).pop();
  }

  void _selectRecord(AssistantRecordResult result) {
    final route = AppRouteRegistry.of(result.destination);
    // Re-check the current effective permission at activation time. Search
    // results are hints and can become stale if the session changes.
    if (!widget.permissions.contains(route.permissionCode)) return;
    final recordOpener = widget.onOpenRecord;
    if (recordOpener != null) {
      recordOpener(result);
    } else {
      widget.onNavigate(route.id);
    }
    widget.preferences.recordVisit(route.id.name);
    if (widget.commandMode && mounted) Navigator.of(context).pop();
  }

  String _responseFor(String query, AssistantIntentKind intent) {
    final route = AppRouteRegistry.of(widget.currentRoute.value);
    final knowledge = SystemKnowledgeRegistry.forRoute(route.id);
    switch (intent) {
      case AssistantIntentKind.explainScreen:
        return knowledge == null
            ? _text(
                'لا توجد معلومات موثقة لهذه الشاشة بعد.',
                'Verified help for this screen is not available yet.',
              )
            : _text(
                knowledge.explanation(english: false),
                knowledge.explanation(english: true),
              );
      case AssistantIntentKind.explainField:
        return _text(
          'أستطيع حاليًا شرح الشاشة والوجهات المسجلة. شرح الحقول الفردية يحتاج تسجيل عنصر الواجهة وقواعده أولًا؛ لم أخمّن وظيفة الحقل.',
          'I can explain registered screens and destinations. Individual field help requires a registered UI target and verified rules; I will not guess a fieldâ€™s purpose.',
        );
      case AssistantIntentKind.diagnoseError:
        if (query.contains('2067') ||
            query.contains('sync_outbox') ||
            query.contains('sequence')) {
          return _text(
            'هذا يشير إلى تعارض في الرقم التسلسلي لعملية محلية داخل Outbox، وليس خطأً في بيانات العضو. لا تعِد المحاولة تلقائيًا ولا تمسح العمليات المعلقة. تحقّق أولًا هل تأكد الحفظ محليًا؛ وإذا كانت الرسالة نفسها ظاهرة، يلزم فحص تقني آمن لقاعدة البيانات.',
            'This points to a local Outbox sequence collision, not invalid member data. Do not retry blindly or clear pending operations. First verify whether the local save was confirmed; if the error remains, the database needs a safe technical review.',
          );
        }
        return _text(
          'أرسل رمز الخطأ أو نص الرسالة الظاهر. سأشرح فقط الأخطاء المعروفة، ولن أعرض SQL أو بيانات داخلية.',
          'Share the visible error code or message. I can explain verified error patterns and will not expose SQL or internal data.',
        );
      case AssistantIntentKind.createMember:
        return _text(
          'يمكنني فتح نموذج تسجيل العضو إذا كانت صلاحية الإنشاء متاحة. لن أحفظ شيئًا دون إدخال البيانات وموافقتك على الحفظ داخل النموذج.',
          'I can open the member registration form if you have create permission. Nothing is saved until you enter the data and confirm in the form.',
        );
      case AssistantIntentKind.createExpense:
        return _text(
          'يمكنني فتح شاشة المصروفات إذا كانت صلاحيتك تسمح. تسجيل المصروف نفسه يبقى عبر النموذج والتحقق الموجودين.',
          'I can open Expenses if your permission allows it. Recording the expense still uses the existing form and validation.',
        );
      case AssistantIntentKind.recordAttendance:
        return _text(
          '\u0633\u0623\u0631\u0634\u062f\u0643 \u0641\u064a \u0628\u062d\u062b \u0627\u0644\u0639\u0636\u0648 \u0648\u0645\u0631\u0627\u062c\u0639\u0629 \u0627\u0644\u062d\u0627\u0644\u0629\u060c \u0648\u0633\u064a\u062a\u0645 \u062a\u0623\u0643\u064a\u062f \u0627\u0644\u0625\u0631\u0634\u0627\u062f \u0628\u0639\u062f \u062a\u0633\u062c\u064a\u0644 \u0627\u0644\u0632\u064a\u0627\u0631\u0629 \u0628\u0646\u062c\u0627\u062d.',
          'I will guide you through finding the member and checking eligibility. Guidance completes only after the visit is actually recorded.',
        );
      case AssistantIntentKind.recordCheckout:
        return _text(
          '\u0633\u0623\u0631\u0634\u062f\u0643 \u0641\u064a \u0627\u0644\u0628\u062d\u062b \u0639\u0646 \u0627\u0644\u0632\u064a\u0627\u0631\u0629 \u0648\u062a\u0633\u062c\u064a\u0644 \u0627\u0644\u0627\u0646\u0635\u0631\u0627\u0641. \u0644\u0627 \u064a\u0643\u062a\u0645\u0644 \u0627\u0644\u0625\u0631\u0634\u0627\u062f \u0625\u0644\u0627 \u0628\u0639\u062f \u0625\u063a\u0644\u0627\u0642 \u0627\u0644\u0632\u064a\u0627\u0631\u0629 \u0628\u0646\u062c\u0627\u062d.',
          'I will guide you through finding the open visit and recording check-out. Guidance completes only after the visit is actually closed.',
        );
      case AssistantIntentKind.createSession:
        return _text(
          '\u0633\u0623\u0631\u0634\u062f\u0643 \u0641\u064a \u0627\u0644\u0646\u0645\u0648\u0630\u062c \u0627\u0644\u0645\u0648\u062c\u0648\u062f \u0644\u062a\u0633\u062c\u064a\u0644 \u0627\u0644\u062d\u0635\u0629. \u0644\u0627 \u064a\u0643\u062a\u0645\u0644 \u0627\u0644\u0625\u0631\u0634\u0627\u062f \u0625\u0644\u0627 \u0628\u0639\u062f \u062a\u0623\u0643\u064a\u062f \u0646\u062c\u0627\u062d \u0627\u0644\u062d\u0641\u0638.',
          'I will guide you through the existing session form. Guidance completes only after the session is saved successfully.',
        );
      case AssistantIntentKind.navigate:
      case AssistantIntentKind.unknown:
        if (_results.isEmpty) {
          return _text(
            'لم أجد وجهة مطابقة ضمن الشاشات المسموح بها. جرّب اسم الشاشة أو الإجراء بكلمات أخرى.',
            'I could not find a match among destinations available to you. Try another screen or action name.',
          );
        }
        final first = _results.first.route;
        return _text(
          'وجدت ${first.label}. اختر نتيجة من القائمة للانتقال إليها؛ لن أغيّر البيانات بمجرد البحث.',
          'I found ${first.label}. Choose a result to navigate; searching alone does not change data.',
        );
    }
  }

  Future<void> _runAction(AssistantQuickAction action) async {
    if (widget.commandMode && mounted) Navigator.of(context).pop();
    var opened = true;
    try {
      await action.onRun();
    } on Object {
      opened = false;
    }
    if (mounted) {
      setState(
        () => _appendMessage(
          !opened
              ? _text(
                  'تعذّر فتح الإجراء المسجّل. لم يُنفّذ المساعد أي تغيير على البيانات.',
                  'The registered action could not be opened. The assistant did not change any data.',
                )
              : _text(
                  'أُغلق الإجراء المسجّل. راجع رسالة نجاح التطبيق أو السجل قبل اعتبار العملية مكتملة.',
                  'The registered form has closed. Check the application confirmation or record before treating the operation as complete.',
                ),
          false,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final width = size.width < 560 ? size.width - 24 : 520.0;
    final height = size.height < 720 ? size.height - 24 : 680.0;
    final route = AppRouteRegistry.of(widget.currentRoute.value);
    final knowledge = SystemKnowledgeRegistry.forRoute(route.id);
    final recentIds = widget.preferences.recent;
    final favorites = widget.preferences.favorites;
    return Dialog(
      key: const ValueKey('logic-fit-assistant-dialog'),
      insetPadding: const EdgeInsets.all(12),
      child: SizedBox(
        width: width,
        height: height,
        child: Column(
          children: [
            _header(context),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: TextField(
                key: const ValueKey('assistant-search-input'),
                controller: _controller,
                focusNode: _focusNode,
                textInputAction: TextInputAction.search,
                onChanged: _searchChanged,
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search_rounded),
                  hintText: _text(
                    'اسأل أو ابحث عن شاشة أو إجراء…',
                    'Ask or search for a screen or actionâ€¦',
                  ),
                  suffixIcon: IconButton(
                    tooltip: _text('إرسال', 'Send'),
                    onPressed: _submit,
                    icon: const Icon(Icons.arrow_upward_rounded),
                  ),
                ),
              ),
            ),
            if (widget.commandMode)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsetsDirectional.fromSTEB(12, 6, 12, 4),
                child: Row(
                  children: [
                    for (final (id, labelAr, labelEn)
                        in <(String, String, String)>[
                          ('all', 'الكل', 'All'),
                          ('screens', 'الشاشات', 'Screens'),
                          ('actions', 'الإجراءات', 'Actions'),
                          (
                            'records',
                            '\u0627\u0644\u0633\u062c\u0644\u0627\u062a',
                            'Records',
                          ),
                          ('reports', 'التقارير', 'Reports'),
                          ('settings', 'الإعدادات', 'Settings'),
                          ('help', 'المساعدة', 'Help'),
                        ])
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 6),
                        child: ChoiceChip(
                          label: Text(_text(labelAr, labelEn)),
                          selected: _commandFilter == id,
                          onSelected: (_) =>
                              setState(() => _commandFilter = id),
                        ),
                      ),
                  ],
                ),
              ),
            if (_commandFilter != 'actions' && _visibleRouteResults.isNotEmpty)
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 176),
                child: ListView.builder(
                  key: const ValueKey('assistant-navigation-results'),
                  shrinkWrap: true,
                  itemCount: _visibleRouteResults.take(6).length,
                  itemBuilder: (context, index) {
                    final item = _visibleRouteResults[index];
                    final favorite = favorites.contains(item.route.id.name);
                    final note = SystemKnowledgeRegistry.forRoute(
                      item.route.id,
                    );
                    return ListTile(
                      dense: true,
                      leading: Icon(item.route.icon),
                      title: Text(
                        topGymRouteLabel(context, item.route.sidebarKey),
                      ),
                      subtitle: Text(
                        note == null
                            ? item.route.routeName
                            : (_english ? note.purposeEn : note.purposeAr),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: IconButton(
                        tooltip: favorite
                            ? _text('إزالة من المفضلة', 'Remove favorite')
                            : _text('إضافة للمفضلة', 'Add favorite'),
                        onPressed: () => widget.preferences.toggleFavorite(
                          item.route.id.name,
                        ),
                        icon: Icon(
                          favorite
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                        ),
                      ),
                      onTap: () {
                        _selectRoute(item.route);
                        setState(
                          () => _appendMessage(
                            _text(
                              'تم طلب فتح ${item.route.label}.',
                              'Requested ${item.route.label}.',
                            ),
                            false,
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            if (_visibleRecordResults.isNotEmpty)
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 208),
                child: ListView.builder(
                  key: const ValueKey('assistant-record-results'),
                  shrinkWrap: true,
                  itemCount: _visibleRecordResults.length,
                  itemBuilder: (context, index) {
                    final record = _visibleRecordResults[index];
                    return ListTile(
                      key: ValueKey(
                        'assistant-record-${record.destination.name}-${record.id}',
                      ),
                      dense: true,
                      leading: const Icon(Icons.person_search_outlined),
                      title: Text(record.title),
                      subtitle: Text(
                        '${record.subtitle} Â· ${_text(record.categoryAr, record.categoryEn)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: const Icon(Icons.arrow_outward_rounded),
                      onTap: () => _selectRecord(record),
                    );
                  },
                ),
              ),
            if (_recordSearchBusy &&
                widget.commandMode &&
                (_commandFilter == 'all' || _commandFilter == 'records'))
              const LinearProgressIndicator(
                key: ValueKey('assistant-record-search-loading'),
                minHeight: 2,
              ),
            if (_recordSearchFailed &&
                widget.commandMode &&
                (_commandFilter == 'all' || _commandFilter == 'records'))
              ListTile(
                key: const ValueKey('assistant-record-search-error'),
                leading: const Icon(Icons.error_outline_rounded),
                title: Text(
                  _text(
                    '\u062a\u0639\u0630\u0631 \u0627\u0644\u0628\u062d\u062b \u0641\u064a \u0627\u0644\u0633\u062c\u0644\u0627\u062a. \u062d\u0627\u0648\u0644 \u0645\u0631\u0629 \u0623\u062e\u0631\u0649.',
                    'Record search failed. Try again.',
                  ),
                ),
              ),
            if (_visibleActionResults.isNotEmpty)
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 120),
                child: ListView.builder(
                  key: const ValueKey('assistant-action-results'),
                  shrinkWrap: true,
                  itemCount: _visibleActionResults.length,
                  itemBuilder: (context, index) {
                    final action = _visibleActionResults[index];
                    return ListTile(
                      dense: true,
                      leading: Icon(action.icon),
                      title: Text(action.label(context)),
                      subtitle: Text(
                        _text(
                          'إجراء مسجّل ومتاح بصلاحياتك',
                          'Registered action available to your permissions',
                        ),
                      ),
                      onTap: () => _runAction(action),
                    );
                  },
                ),
              ),
            if (!widget.commandMode &&
                widget.preferences.contextualSuggestions &&
                _results.isEmpty &&
                _actionResults.isEmpty &&
                _messages.length == 1)
              _contextTools(context, route, knowledge, recentIds, favorites),
            const Divider(height: 1),
            Expanded(
              child: widget.commandMode
                  ? _commandSuggestions(context, recentIds, favorites)
                  : ListView.builder(
                      key: const ValueKey('assistant-conversation'),
                      padding: const EdgeInsets.all(16),
                      itemCount: _messages.length,
                      itemBuilder: (context, index) => _MessageBubble(
                        message: _messages[index],
                        onCopy: () => Clipboard.setData(
                          ClipboardData(text: _messages[index].text),
                        ),
                      ),
                    ),
            ),
            _quickActions(context),
            _footer(context),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
    child: Row(
      children: [
        CircleAvatar(
          radius: 17,
          backgroundColor: Theme.of(context).colorScheme.primaryContainer,
          child: Icon(
            Icons.auto_awesome_rounded,
            size: 18,
            color: Theme.of(context).colorScheme.onPrimaryContainer,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _text('مساعد Logic Fit', 'Logic Fit Assistant'),
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              Text(
                _text('مساعدة محلية موثقة', 'Verified local help'),
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: _text('شرح الشاشة الحالية', 'Explain current screen'),
          onPressed: _explainScreen,
          icon: const Icon(Icons.help_outline_rounded),
        ),
        IconButton(
          tooltip: _text('اشرح عنصرًا', 'Explain an element'),
          onPressed: () {
            GuideTargetRegistry.instance.setExplainMode(true);
            Navigator.of(context).pop();
          },
          icon: Icon(
            GuideTargetRegistry.instance.explainMode
                ? Icons.ads_click_rounded
                : Icons.touch_app_outlined,
          ),
        ),
        IconButton(
          tooltip: _text('إغلاق', 'Close'),
          onPressed: () => Navigator.of(context).pop(),
          key: const ValueKey('assistant-close-button'),
          icon: const Icon(Icons.close_rounded),
        ),
        IconButton(
          key: const ValueKey('assistant-history-button'),
          tooltip: _text('سجل المحادثات', 'Conversation history'),
          onPressed: _showConversationHistory,
          icon: const Icon(Icons.history_rounded),
        ),
        IconButton(
          key: const ValueKey('assistant-new-conversation-button'),
          tooltip: _text('محادثة جديدة', 'New conversation'),
          onPressed: _startNewConversation,
          icon: const Icon(Icons.add_comment_outlined),
        ),
      ],
    ),
  );

  Widget _contextTools(
    BuildContext context,
    AppRouteDefinition route,
    ScreenKnowledge? knowledge,
    List<String> recent,
    List<String> favorites,
  ) {
    final shownFavorites = widget.preferences.showFavorites
        ? _routesInPreferenceOrder(favorites)
        : const <AppRouteDefinition>[];
    final shownRecent = widget.preferences.showRecent
        ? _routesInPreferenceOrder(recent).take(4).toList()
        : const <AppRouteDefinition>[];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.workflowSession.paused &&
              widget.workflowSession.workflow != null &&
              widget.workflowSession.step != null)
            Card(
              key: const ValueKey('assistant-resumable-workflow-card'),
              margin: EdgeInsets.zero,
              child: ListTile(
                leading: const Icon(Icons.play_circle_outline_rounded),
                title: Text(
                  _text('إرشاد محفوظ', 'Saved guidance'),
                  maxLines: 1,
                ),
                subtitle: Text(
                  _english
                      ? widget.workflowSession.workflow!.titleEn
                      : widget.workflowSession.workflow!.titleAr,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: FilledButton.tonal(
                  key: const ValueKey('assistant-resume-saved-workflow'),
                  onPressed: _resumeSavedWorkflow,
                  child: Text(_text('استئناف', 'Resume')),
                ),
              ),
            ),
          Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              dense: true,
              leading: Icon(
                route.icon,
                color: Theme.of(context).colorScheme.primary,
              ),
              title: Text(topGymRouteLabel(context, route.sidebarKey)),
              subtitle: Text(
                knowledge == null
                    ? _text(
                        'لا توجد معلومات موثقة بعد.',
                        'No verified screen note yet.',
                      )
                    : _text(knowledge.purposeAr, knowledge.purposeEn),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          if (GuideTargetRegistry.instance.explainMode)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _text(
                  'اضغط على عنصر محاط بإطار لعرض شرحه. العناصر المسجلة للإرشاد فقط متاحة حاليًا.',
                  'Tap an outlined item to explain it. Only registered guidance targets are available so far.',
                ),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          if (shownFavorites.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              _text('المفضلة', 'Favorites'),
              style: Theme.of(context).textTheme.labelMedium,
            ),
            SizedBox(
              height: 42,
              child: ReorderableListView.builder(
                key: const ValueKey('assistant-favorites-reorder'),
                scrollDirection: Axis.horizontal,
                itemCount: shownFavorites.length,
                onReorderItem: widget.preferences.reorderFavorites,
                itemBuilder: (context, index) {
                  final item = shownFavorites[index];
                  return Padding(
                    key: ValueKey('assistant-favorite-${item.id.name}'),
                    padding: const EdgeInsetsDirectional.only(end: 6),
                    child: ReorderableDragStartListener(
                      index: index,
                      child: ActionChip(
                        avatar: Icon(item.icon, size: 16),
                        label: Text(topGymRouteLabel(context, item.sidebarKey)),
                        onPressed: () {
                          widget.onNavigate(item.id);
                          widget.preferences.recordVisit(item.id.name);
                        },
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
          if (shownRecent.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              _text('الأخيرة', 'Recent'),
              style: Theme.of(context).textTheme.labelMedium,
            ),
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    children: [
                      for (final item in shownRecent)
                        ActionChip(
                          avatar: Icon(item.icon, size: 16),
                          label: Text(
                            topGymRouteLabel(context, item.sidebarKey),
                          ),
                          onPressed: () {
                            widget.onNavigate(item.id);
                            widget.preferences.recordVisit(item.id.name);
                          },
                        ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: _text('مسح السجل', 'Clear recent'),
                  onPressed: widget.preferences.clearRecent,
                  icon: const Icon(Icons.history_toggle_off_rounded, size: 18),
                ),
              ],
            ),
          ],
          if (knowledge?.relatedWorkflow != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: FilledButton.tonalIcon(
                  key: ValueKey(
                    'assistant-start-guide-${knowledge!.relatedWorkflow}',
                  ),
                  onPressed: () => _startWorkflow(knowledge.relatedWorkflow!),
                  icon: const Icon(Icons.assistant_outlined),
                  label: Text(_text('ابدأ الإرشاد', 'Start guided help')),
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _startWorkflow(String workflowId) {
    GuidedWorkflowDefinition? workflow;
    for (final candidate in GuidedWorkflowRegistry.workflows) {
      if (candidate.id == workflowId) workflow = candidate;
    }
    if (workflow == null ||
        !widget.permissions.containsAll(workflow.requiredPermissions) ||
        workflow.steps.isEmpty ||
        !_navigationService.canOpen(
          AppRouteRegistry.of(workflow.steps.first.route),
          widget.permissions,
        )) {
      setState(
        () => _appendMessage(
          _text(
            'الإرشاد التفاعلي الموثق لهذا المسار غير متاح أو غير مصرح به.',
            'Verified interactive guidance for this workflow is unavailable or not authorized.',
          ),
          false,
        ),
      );
      return;
    }
    widget.workflowSession.start(workflow);
    Navigator.of(context).pop();
    widget.onNavigate(workflow.steps.first.route);
  }

  List<AppRouteDefinition> _routesInPreferenceOrder(List<String> ids) => [
    for (final id in ids)
      for (final route in AppRouteRegistry.routes)
        if (route.id.name == id &&
            _navigationService.canOpen(route, widget.permissions))
          route,
  ];

  Widget _commandSuggestions(
    BuildContext context,
    List<String> recent,
    List<String> favorites,
  ) {
    final recentRoutes = _routesInPreferenceOrder(recent).take(6).toList();
    final favoriteRoutes = _routesInPreferenceOrder(favorites).take(6).toList();
    final routes = recentRoutes.isNotEmpty ? recentRoutes : favoriteRoutes;
    if (routes.isEmpty) {
      return Center(
        child: Text(
          _text(
            'اكتب اسم الشاشة أو الإجراء للبحث.',
            'Type a screen or action to search.',
          ),
        ),
      );
    }
    final title = recentRoutes.isNotEmpty
        ? _text('تمت زيارتها مؤخرًا', 'Recently visited')
        : _text('المفضلة', 'Favorites');
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 6, 16, 4),
          child: Text(title, style: Theme.of(context).textTheme.labelLarge),
        ),
        for (final item in routes)
          ListTile(
            leading: Icon(item.icon),
            title: Text(topGymRouteLabel(context, item.sidebarKey)),
            onTap: () => _selectRoute(item),
          ),
      ],
    );
  }

  Widget _quickActions(BuildContext context) => SizedBox(
    height: 54,
    child: ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      scrollDirection: Axis.horizontal,
      itemCount: widget.quickActions.length,
      separatorBuilder: (_, _) => const SizedBox(width: 6),
      itemBuilder: (context, index) {
        final action = widget.quickActions[index];
        return ActionChip(
          avatar: Icon(action.icon, size: 17),
          label: Text(action.label(context)),
          onPressed: () => _runAction(action),
        );
      },
    ),
  );

  Widget _footer(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
    child: Row(
      children: [
        Expanded(
          child: Text(
            _conversationStorageError
                ? _text(
                    'تعذر حفظ سجل المحادثات الآمن.',
                    'Secure conversation history could not be saved.',
                  )
                : widget.preferences.conversationPersistenceEnabled
                ? _text(
                    'محلي فقط • محفوظ في التخزين الآمن',
                    'Local only • saved in secure storage',
                  )
                : _text(
                    'محلي فقط • لن يُحفظ سجل المحادثة',
                    'Local only • history is not retained',
                  ),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        TextButton.icon(
          key: const ValueKey('assistant-clear-conversation'),
          onPressed: () => setState(() {
            _messages.clear();
            _conversationSession.active.title = 'New conversation';
            _addWelcomeMessage();
          }),
          icon: const Icon(Icons.delete_sweep_outlined, size: 18),
          label: Text(_text('مسح المحادثة', 'Clear')),
        ),
      ],
    ),
  );

  void _explainScreen() {
    final route = AppRouteRegistry.of(widget.currentRoute.value);
    final knowledge = SystemKnowledgeRegistry.forRoute(route.id);
    setState(
      () => _appendMessage(
        knowledge == null
            ? _text(
                'لم تُسجّل معلومات موثقة عن هذه الشاشة بعد.',
                'Verified information for this screen is not registered yet.',
              )
            : _text(
                knowledge.explanation(english: false),
                knowledge.explanation(english: true),
              ),
        false,
      ),
    );
  }
}

class _AssistantConversationSession {
  _AssistantConversationSession(this.permissionScope) {
    startNew();
  }

  final String permissionScope;
  final List<AssistantConversation> conversations = [];
  String? _activeId;
  static int _nextId = 0;

  AssistantConversation get active => conversations.firstWhere(
    (conversation) => conversation.id == _activeId,
    orElse: () {
      startNew();
      return conversations.first;
    },
  );

  void startNew() {
    final conversation = AssistantConversation(
      id: 'local-${DateTime.now().microsecondsSinceEpoch}-${_nextId++}',
      title: 'New conversation',
      updatedAt: DateTime.now().toUtc(),
      permissionScope: permissionScope,
      messages: <AssistantConversationMessage>[],
    );
    conversations.insert(0, conversation);
    _activeId = conversation.id;
    if (conversations.length > AssistantConversationStore.maxConversations) {
      conversations.removeLast();
    }
  }

  void activate(String id) {
    if (conversations.any((conversation) => conversation.id == id)) {
      _activeId = id;
    }
  }

  void remove(String id) {
    conversations.removeWhere((conversation) => conversation.id == id);
    if (_activeId == id) _activeId = null;
  }

  void clear() {
    conversations.clear();
    _activeId = null;
  }

  void restore(List<AssistantConversation> restored) {
    final activeHasUserContent = active.messages.any(
      (message) => message.fromUser,
    );
    for (final conversation in restored) {
      final index = conversations.indexWhere(
        (item) => item.id == conversation.id,
      );
      if (index < 0) {
        conversations.add(conversation);
      } else if (conversation.id != _activeId) {
        conversations[index] = conversation;
      }
    }
    conversations.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    if (!activeHasUserContent && restored.isNotEmpty) {
      _activeId = restored.first.id;
    }
    if (conversations.length > AssistantConversationStore.maxConversations) {
      conversations.removeRange(
        AssistantConversationStore.maxConversations,
        conversations.length,
      );
    }
  }
}

abstract final class _AssistantConversationMemory {
  static final Map<String, _AssistantConversationSession> _byScope = {};

  static _AssistantConversationSession forScope(
    String userId,
    String workspaceId,
    String permissionScope,
  ) {
    final key = '$userId\u0000$workspaceId\u0000$permissionScope';
    return _byScope.putIfAbsent(
      key,
      () => _AssistantConversationSession(permissionScope),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message, required this.onCopy});
  final AssistantConversationMessage message;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Align(
      alignment: message.fromUser
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 390),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
        decoration: BoxDecoration(
          color: message.fromUser
              ? colors.primaryContainer
              : colors.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Flexible(
              child: Text(
                message.text,
                style: TextStyle(
                  color: message.fromUser
                      ? colors.onPrimaryContainer
                      : colors.onSurface,
                ),
              ),
            ),
            const SizedBox(width: 4),
            IconButton(
              tooltip: topGymIsEnglish(context)
                  ? 'Copy message'
                  : 'نسخ الرسالة',
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints.tightFor(width: 28, height: 28),
              padding: EdgeInsets.zero,
              onPressed: onCopy,
              icon: const Icon(Icons.copy_rounded, size: 14),
            ),
          ],
        ),
      ),
    );
  }
}
