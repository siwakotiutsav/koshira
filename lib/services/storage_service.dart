import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class StorageService {
  static const _kTodos = 'auraday_todos_v1';
  static const _kLists = 'auraday_lists_v1';
  static const _kEvents = 'auraday_events_v1';
  static const _kAlarms = 'auraday_alarms_v1';
  static const _kBriefing = 'auraday_briefing_v1';
  static const _kWeather = 'auraday_weather_v1';
  static const _kHabits = 'auraday_habits_v1';
  static const _kOAuth = 'auraday_oauth_v1';
  static const _kPrefs = 'auraday_prefs_v1';
  static const _kUserProfile = 'auraday_user_profile_v1';
  static const _kOnboardingDone = 'auraday_onboarding_done_v1';
  static const _kOnboardingProgress = 'auraday_onboarding_progress_v2';
  static const _kProductTourDone = 'auraday_product_tour_done_v1';
  static const _kReminders = 'auraday_reminders_v2';
  static const _kQuietHours = 'auraday_quiet_hours_v2';
  static const _kAiSettings = 'auraday_ai_settings_v2';
  static const _kCalendarColors = 'auraday_calendar_colors_v2';
  static const _kPrivacyMode = 'koshira_privacy_mode_v3';
  static const _kPermissions = 'koshira_permissions_v3';
  static const _kVoicePrefs = 'koshira_voice_prefs_v4';
  static const _kResearchMode = 'koshira_research_mode_v4';
  static const _kDetoxMode = 'koshira_detox_mode_v4';
  static const _kFocusSettings = 'auraday_focus_settings_v2';
  static const _kFocusHistory = 'auraday_focus_history_v2';
  static const _kUpdatePrefs = 'auraday_update_prefs_v2';
  static const _kIcsFeedConfig = 'koshira_ics_feed_config_v5';
  static const _kVoiceCalibration = 'koshira_voice_calibration_v5';
  static const _kDeviceCalendarConfig = 'koshira_device_calendar_v52';
  static const _kNepaliCalendarPrefs = 'koshira_nepali_calendar_prefs_v53';
  static const _kLanSyncConfig = 'koshira_lan_sync_config_v54';
  static const _kFileSyncConfig = 'koshira_file_sync_config_v54';
  static const _kSyncOnboardingPrefs = 'koshira_sync_onboarding_prefs_v54';

  SharedPreferences? _prefs;

  Future<SharedPreferences> _instance() async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs!;
  }

  Future<void> saveJson(String key, Object value) async {
    final p = await _instance();
    await p.setString(key, jsonEncode(value));
  }

  Future<dynamic> loadJson(String key) async {
    final p = await _instance();
    final raw = p.getString(key);
    if (raw == null || raw.isEmpty) return null;
    try {
      return jsonDecode(raw);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveTodos(List<Map<String, dynamic>> data) =>
      saveJson(_kTodos, data);
  Future<List<dynamic>?> loadTodos() async =>
      (await loadJson(_kTodos)) as List<dynamic>?;

  Future<void> saveLists(List<Map<String, dynamic>> data) =>
      saveJson(_kLists, data);
  Future<List<dynamic>?> loadLists() async =>
      (await loadJson(_kLists)) as List<dynamic>?;

  Future<void> saveEvents(List<Map<String, dynamic>> data) =>
      saveJson(_kEvents, data);
  Future<List<dynamic>?> loadEvents() async =>
      (await loadJson(_kEvents)) as List<dynamic>?;

  Future<void> saveAlarms(List<Map<String, dynamic>> data) =>
      saveJson(_kAlarms, data);
  Future<List<dynamic>?> loadAlarms() async =>
      (await loadJson(_kAlarms)) as List<dynamic>?;

  Future<void> saveBriefing(Map<String, dynamic> data) =>
      saveJson(_kBriefing, data);
  Future<Map<String, dynamic>?> loadBriefing() async =>
      (await loadJson(_kBriefing)) as Map<String, dynamic>?;

  Future<void> saveWeather(Map<String, dynamic> data) =>
      saveJson(_kWeather, data);
  Future<Map<String, dynamic>?> loadWeather() async =>
      (await loadJson(_kWeather)) as Map<String, dynamic>?;

  Future<void> saveHabits(List<Map<String, dynamic>> data) =>
      saveJson(_kHabits, data);
  Future<List<dynamic>?> loadHabits() async =>
      (await loadJson(_kHabits)) as List<dynamic>?;

  Future<void> saveOAuth(Map<String, dynamic> data) =>
      saveJson(_kOAuth, data);
  Future<Map<String, dynamic>?> loadOAuth() async =>
      (await loadJson(_kOAuth)) as Map<String, dynamic>?;

  Future<void> savePrefs(Map<String, dynamic> data) =>
      saveJson(_kPrefs, data);
  Future<Map<String, dynamic>?> loadPrefs() async =>
      (await loadJson(_kPrefs)) as Map<String, dynamic>?;

  Future<void> saveUserProfile(Map<String, dynamic> data) =>
      saveJson(_kUserProfile, data);
  Future<Map<String, dynamic>?> loadUserProfile() async =>
      (await loadJson(_kUserProfile)) as Map<String, dynamic>?;

  Future<void> setOnboardingDone(bool done) async {
    final p = await _instance();
    await p.setBool(_kOnboardingDone, done);
  }

  Future<bool> isOnboardingDone() async {
    final p = await _instance();
    return p.getBool(_kOnboardingDone) ?? false;
  }

  Future<void> setProductTourDone(bool done) async {
    final p = await _instance();
    await p.setBool(_kProductTourDone, done);
  }

  Future<bool> isProductTourDone() async {
    final p = await _instance();
    return p.getBool(_kProductTourDone) ?? false;
  }

  Future<void> saveOnboardingProgress(Map<String, dynamic> data) =>
      saveJson(_kOnboardingProgress, data);
  Future<Map<String, dynamic>?> loadOnboardingProgress() async =>
      (await loadJson(_kOnboardingProgress)) as Map<String, dynamic>?;

  Future<void> saveReminders(List<Map<String, dynamic>> data) =>
      saveJson(_kReminders, data);
  Future<List<dynamic>?> loadReminders() async =>
      (await loadJson(_kReminders)) as List<dynamic>?;

  Future<void> saveQuietHours(Map<String, dynamic> data) =>
      saveJson(_kQuietHours, data);
  Future<Map<String, dynamic>?> loadQuietHours() async =>
      (await loadJson(_kQuietHours)) as Map<String, dynamic>?;

  Future<void> saveAiSettings(Map<String, dynamic> data) =>
      saveJson(_kAiSettings, data);
  Future<Map<String, dynamic>?> loadAiSettings() async =>
      (await loadJson(_kAiSettings)) as Map<String, dynamic>?;

  Future<void> saveCalendarColors(Map<String, dynamic> data) =>
      saveJson(_kCalendarColors, data);
  Future<Map<String, dynamic>?> loadCalendarColors() async =>
      (await loadJson(_kCalendarColors)) as Map<String, dynamic>?;

  Future<void> savePrivacyMode(String mode) async {
    final p = await _instance();
    await p.setString(_kPrivacyMode, mode);
  }

  Future<String?> loadPrivacyMode() async {
    final p = await _instance();
    return p.getString(_kPrivacyMode);
  }

  Future<void> savePermissions(Map<String, dynamic> data) =>
      saveJson(_kPermissions, data);
  Future<Map<String, dynamic>?> loadPermissions() async =>
      (await loadJson(_kPermissions)) as Map<String, dynamic>?;

  Future<void> saveKoshiraVoice(Map<String, dynamic> data) =>
      saveJson(_kVoicePrefs, data);
  Future<Map<String, dynamic>?> loadKoshiraVoice() async =>
      (await loadJson(_kVoicePrefs)) as Map<String, dynamic>?;

  Future<void> saveResearchMode(Map<String, dynamic> data) =>
      saveJson(_kResearchMode, data);
  Future<Map<String, dynamic>?> loadResearchMode() async =>
      (await loadJson(_kResearchMode)) as Map<String, dynamic>?;

  Future<void> saveDetoxMode(Map<String, dynamic> data) =>
      saveJson(_kDetoxMode, data);
  Future<Map<String, dynamic>?> loadDetoxMode() async =>
      (await loadJson(_kDetoxMode)) as Map<String, dynamic>?;

  Future<void> saveFocusSettings(Map<String, dynamic> data) =>
      saveJson(_kFocusSettings, data);
  Future<Map<String, dynamic>?> loadFocusSettings() async =>
      (await loadJson(_kFocusSettings)) as Map<String, dynamic>?;

  Future<void> saveFocusHistory(List<Map<String, dynamic>> data) =>
      saveJson(_kFocusHistory, data);
  Future<List<dynamic>?> loadFocusHistory() async =>
      (await loadJson(_kFocusHistory)) as List<dynamic>?;

  Future<void> saveUpdatePrefs(Map<String, dynamic> data) =>
      saveJson(_kUpdatePrefs, data);
  Future<Map<String, dynamic>?> loadUpdatePrefs() async =>
      (await loadJson(_kUpdatePrefs)) as Map<String, dynamic>?;

  Future<void> saveIcsFeedConfig(Map<String, dynamic> data) =>
      saveJson(_kIcsFeedConfig, data);
  Future<Map<String, dynamic>?> loadIcsFeedConfig() async =>
      (await loadJson(_kIcsFeedConfig)) as Map<String, dynamic>?;

  Future<void> saveVoiceCalibration(Map<String, dynamic> data) =>
      saveJson(_kVoiceCalibration, data);
  Future<Map<String, dynamic>?> loadVoiceCalibration() async =>
      (await loadJson(_kVoiceCalibration)) as Map<String, dynamic>?;

  Future<void> saveDeviceCalendarConfig(Map<String, dynamic> data) =>
      saveJson(_kDeviceCalendarConfig, data);
  Future<Map<String, dynamic>?> loadDeviceCalendarConfig() async =>
      (await loadJson(_kDeviceCalendarConfig)) as Map<String, dynamic>?;

  Future<void> saveNepaliCalendarPrefs(Map<String, dynamic> data) =>
      saveJson(_kNepaliCalendarPrefs, data);
  Future<Map<String, dynamic>?> loadNepaliCalendarPrefs() async =>
      (await loadJson(_kNepaliCalendarPrefs)) as Map<String, dynamic>?;

  Future<void> saveLanSyncConfig(Map<String, dynamic> data) =>
      saveJson(_kLanSyncConfig, data);
  Future<Map<String, dynamic>?> loadLanSyncConfig() async =>
      (await loadJson(_kLanSyncConfig)) as Map<String, dynamic>?;

  Future<void> saveFileSyncConfig(Map<String, dynamic> data) =>
      saveJson(_kFileSyncConfig, data);
  Future<Map<String, dynamic>?> loadFileSyncConfig() async =>
      (await loadJson(_kFileSyncConfig)) as Map<String, dynamic>?;

  Future<void> saveSyncOnboardingPrefs(Map<String, dynamic> data) =>
      saveJson(_kSyncOnboardingPrefs, data);
  Future<Map<String, dynamic>?> loadSyncOnboardingPrefs() async =>
      (await loadJson(_kSyncOnboardingPrefs)) as Map<String, dynamic>?;
}
