import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Device-local UI preferences, namespaced per signed-in user. Nothing here is
/// written to the business database or synchronization outbox.
class AssistantLocalPreferences extends ChangeNotifier {
  AssistantLocalPreferences._();
  static final instance = AssistantLocalPreferences._();

  String _scope = 'anonymous';
  String? _loadedUserId;
  int _loadGeneration = 0;
  bool _loaded = false;
  bool _launcherVisible = true;
  bool _launcherMotion = true;
  bool _localHelpEnabled = true;
  bool _contextualSuggestions = true;
  bool _conversationPersistenceEnabled = true;
  bool _showFavorites = true;
  bool _showRecent = true;
  bool _hoverExpansion = true;
  bool _reducedMotion = false;
  double _sidebarWidth = 270;
  bool _compact = false;
  List<String> _favorites = [];
  List<String> _recent = [];
  List<String> _expandedGroups = [];
  List<String> _collapsedGroups = [];

  bool get loaded => _loaded;
  bool get launcherVisible => _launcherVisible;
  bool get launcherMotion => _launcherMotion && !_reducedMotion;
  bool get localHelpEnabled => _localHelpEnabled;
  bool get contextualSuggestions => _contextualSuggestions;
  bool get conversationPersistenceEnabled => _conversationPersistenceEnabled;
  bool get showFavorites => _showFavorites;
  bool get showRecent => _showRecent;
  bool get hoverExpansion => _hoverExpansion;
  bool get reducedMotion => _reducedMotion;
  double get sidebarWidth => _sidebarWidth;
  bool get compact => _compact;
  List<String> get favorites => List.unmodifiable(_favorites);
  List<String> get recent => List.unmodifiable(_recent);
  List<String> get expandedGroups => List.unmodifiable(_expandedGroups);
  List<String> get collapsedGroups => List.unmodifiable(_collapsedGroups);
  bool isGroupExpanded(String groupId) => !_collapsedGroups.contains(groupId);

  String _key(String suffix) => 'logic_fit_assistant_${_scope}_$suffix';

  Future<void> load({
    required String userId,
    bool reducedMotion = false,
  }) async {
    final normalized = userId.trim().isEmpty ? 'anonymous' : userId.trim();
    if (_loaded &&
        _loadedUserId == normalized &&
        _reducedMotion == reducedMotion) {
      return;
    }
    final generation = ++_loadGeneration;
    _loaded = false;
    _launcherVisible = true;
    _launcherMotion = true;
    _localHelpEnabled = true;
    _contextualSuggestions = true;
    _conversationPersistenceEnabled = true;
    _showFavorites = true;
    _showRecent = true;
    _hoverExpansion = true;
    _compact = false;
    _sidebarWidth = 270;
    _favorites = [];
    _recent = [];
    _expandedGroups = [];
    _collapsedGroups = [];
    _loadedUserId = normalized;
    _scope = base64Url.encode(utf8.encode(normalized)).replaceAll('=', '');
    _reducedMotion = reducedMotion;
    notifyListeners();
    try {
      final preferences = await SharedPreferences.getInstance();
      if (generation != _loadGeneration || _loadedUserId != normalized) return;
      _launcherVisible = preferences.getBool(_key('launcher')) ?? true;
      _launcherMotion = preferences.getBool(_key('motion')) ?? true;
      _localHelpEnabled = preferences.getBool(_key('help')) ?? true;
      _contextualSuggestions = preferences.getBool(_key('suggestions')) ?? true;
      _conversationPersistenceEnabled =
          preferences.getBool(_key('conversation_persistence')) ?? true;
      _showFavorites = preferences.getBool(_key('show_favorites')) ?? true;
      _showRecent = preferences.getBool(_key('show_recent')) ?? true;
      _hoverExpansion = preferences.getBool(_key('hover')) ?? true;
      _compact = preferences.getBool(_key('compact')) ?? false;
      _sidebarWidth = preferences.getDouble(_key('width')) ?? 270;
      _favorites = _readList(preferences.getString(_key('favorites')));
      _recent = _readList(preferences.getString(_key('recent')));
      _expandedGroups = _readList(preferences.getString(_key('groups')));
      _collapsedGroups = _readList(
        preferences.getString(_key('collapsed_groups')),
      );
    } on Object {
      // Core navigation remains usable if local preferences cannot be read.
    }
    if (generation != _loadGeneration || _loadedUserId != normalized) return;
    _loaded = true;
    notifyListeners();
  }

  List<String> _readList(String? raw) {
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List).whereType<String>().toList();
    } on Object {
      return [];
    }
  }

  Future<void> _persist(String suffix, Object value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (value is bool) {
        await prefs.setBool(_key(suffix), value);
      } else if (value is double) {
        await prefs.setDouble(_key(suffix), value);
      } else if (value is List<String>) {
        await prefs.setString(_key(suffix), jsonEncode(value));
      }
    } on Object {
      // UI preferences are best-effort; they never block a business operation.
    }
  }

  Future<void> setLauncherVisible(bool value) async {
    _launcherVisible = value;
    notifyListeners();
    await _persist('launcher', value);
  }

  Future<void> setLauncherMotion(bool value) async {
    _launcherMotion = value;
    notifyListeners();
    await _persist('motion', value);
  }

  Future<void> setLocalHelpEnabled(bool value) async {
    _localHelpEnabled = value;
    notifyListeners();
    await _persist('help', value);
  }

  Future<void> setContextualSuggestions(bool value) async {
    _contextualSuggestions = value;
    notifyListeners();
    await _persist('suggestions', value);
  }

  Future<void> setConversationPersistenceEnabled(bool value) async {
    _conversationPersistenceEnabled = value;
    notifyListeners();
    await _persist('conversation_persistence', value);
  }

  Future<void> setShowFavorites(bool value) async {
    _showFavorites = value;
    notifyListeners();
    await _persist('show_favorites', value);
  }

  Future<void> setShowRecent(bool value) async {
    _showRecent = value;
    notifyListeners();
    await _persist('show_recent', value);
  }

  Future<void> setHoverExpansion(bool value) async {
    _hoverExpansion = value;
    notifyListeners();
    await _persist('hover', value);
  }

  Future<void> setCompact(bool value) async {
    _compact = value;
    notifyListeners();
    await _persist('compact', value);
  }

  Future<void> setSidebarWidth(double value) async {
    _sidebarWidth = value.clamp(240, 340);
    notifyListeners();
    await _persist('width', _sidebarWidth);
  }

  Future<void> toggleFavorite(String routeId) async {
    final next = [..._favorites];
    if (!next.remove(routeId)) next.insert(0, routeId);
    _favorites = next;
    notifyListeners();
    await _persist('favorites', next);
  }

  Future<void> reorderFavorites(int oldIndex, int newIndex) async {
    if (oldIndex < 0 || oldIndex >= _favorites.length) return;
    if (newIndex < 0 || newIndex >= _favorites.length) return;
    final next = [..._favorites];
    final item = next.removeAt(oldIndex);
    next.insert(newIndex, item);
    _favorites = next;
    notifyListeners();
    await _persist('favorites', next);
  }

  Future<void> recordVisit(String routeId) async {
    final next = [
      routeId,
      ..._recent.where((item) => item != routeId),
    ].take(10).toList(growable: false);
    _recent = next;
    notifyListeners();
    await _persist('recent', next);
  }

  Future<void> clearRecent() async {
    _recent = [];
    notifyListeners();
    await _persist('recent', _recent);
  }

  Future<void> setGroupExpanded(String groupId, bool expanded) async {
    final next = [..._collapsedGroups];
    if (expanded) {
      next.remove(groupId);
    } else if (!next.contains(groupId)) {
      next.add(groupId);
    }
    if (next.length == _collapsedGroups.length &&
        next.every(_collapsedGroups.contains)) {
      return;
    }
    _collapsedGroups = next;
    notifyListeners();
    await _persist('collapsed_groups', next);
  }
}
