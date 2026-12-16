import 'dart:async';
import 'dart:convert';
import 'package:supabase_flutter/supabase_flutter.dart';

class AiChatException implements Exception {
  final String message;
  const AiChatException(this.message);
}

class AiChatService {
  final _db = Supabase.instance.client;

  AiChatException _failure(int status, dynamic details) {
    dynamic data = details;
    if (data is String) {
      try { data = jsonDecode(data); } catch (_) { data = null; }
    }
    final code = data is Map ? (data['error'] ?? data['code']) : null;
    final message = switch (code) {
      'CONFIG_MISSING_OR_INVALID' => 'AI setup incomplete. Check Gemini secrets (503).',
      'QUOTA_CHECK_FAILED' => 'AI quota setup failed. Check Supabase SQL (503).',
      'ACCOUNT_CHECK_FAILED' => 'Unable to verify your account (503).',
      'DAILY_LIMIT_OR_ACCESS_DENIED' => 'Daily AI limit reached or access denied.',
      'GEMINI_HTTP_400' => 'Gemini rejected the request (400). Check API setup.',
      'GEMINI_HTTP_401' || 'GEMINI_HTTP_403' => 'Gemini API key or access denied.',
      'GEMINI_HTTP_404' => 'Gemini model unavailable (404). Check GEMINI_MODEL.',
      'GEMINI_HTTP_429' => 'Gemini quota exceeded (429). Try later.',
      'NO_AI_REPLY' => 'Gemini returned no text. Try another question.',
      'AI_REQUEST_FAILED' => 'AI backend request failed (502). Check function logs.',
      _ => switch (status) {
        401 => 'Session or JWT rejected (401). Sign in again.',
        403 => 'AI access denied (403). Check account status.',
        404 => 'AI function not found (404). Check deployment.',
        429 => 'AI request limit reached (429). Try later.',
        _ => 'AI request failed (HTTP $status). Check function logs.',
      },
    };
    return AiChatException(message);
  }

  Future<String> ask(List<Map<String, String>> messages) async {
    final session = _db.auth.currentSession;
    if (session == null) throw const AiChatException('Sign in to continue.');
    try {
      final response = await _db.functions.invoke('momease-ai-chat',
        body: {'messages': messages},
      ).timeout(const Duration(seconds: 65));
      final data = response.data;
      if (response.status != 200) throw _failure(response.status, data);
      if (data is! Map || data['reply'] is! String || (data['reply'] as String).trim().isEmpty) {
        throw const AiChatException('AI returned an empty response.');
      }
      if (_db.auth.currentUser?.id != session.user.id) {
        throw const AiChatException('Session changed. Sign in again.');
      }
      return (data['reply'] as String).trim();
    } on FunctionException catch (e) {
      throw _failure(e.status, e.details);
    } on TimeoutException {
      throw const AiChatException('AI request timed out. Try again.');
    }
  }
}
