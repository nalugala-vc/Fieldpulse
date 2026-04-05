import 'dart:async';
import 'dart:convert';

import 'package:fieldpulse/core/api/authorized_http.dart';
import 'package:fieldpulse/core/api/config.dart';
import 'package:fieldpulse/core/api/endpoints.dart';
import 'package:fieldpulse/core/api/token_keys.dart';
import 'package:fieldpulse/core/chat/models/chat_models.dart';
import 'package:fieldpulse/core/storage/secure_storage_service.dart';
import 'package:fieldpulse/core/utils/failure/app_failure.dart';
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

@lazySingleton
class ChatRepository {
  ChatRepository(this._http, this._storage);

  final AuthorizedHttp _http;
  final SecureStorageService _storage;

  Uri _uri(String path) => Uri.parse('${AppConfigs.appBaseUrl}$path');

  String _err(Map<String, dynamic> body) =>
      body['detail']?.toString() ??
      body['error']?.toString() ??
      'Request failed';

  Future<Either<AppFailure, List<ChatDirectoryUser>>> listChatDirectory() async {
    try {
      final res = await _http.get(_uri(Endpoints.chatDirectory));
      final body = jsonDecode(res.body);
      if (res.statusCode != 200) {
        return Left(AppFailure(
          body is Map<String, dynamic>
              ? _err(body)
              : 'Failed to load people',
        ));
      }
      final raw = body is List<dynamic>
          ? body
          : (body is Map<String, dynamic>
              ? body['results'] as List<dynamic>?
              : null);
      final list = raw ?? const <dynamic>[];
      return Right(list
          .whereType<Map<String, dynamic>>()
          .map(ChatDirectoryUser.fromJson)
          .toList());
    } catch (e) {
      return Left(AppFailure(e.toString()));
    }
  }

  Future<Either<AppFailure, List<Conversation>>> listConversations() async {
    try {
      final res = await _http.get(_uri(Endpoints.conversations));
      final body = jsonDecode(res.body);
      if (res.statusCode != 200) {
        return Left(AppFailure(
          body is Map<String, dynamic> ? _err(body) : 'Failed to load chats',
        ));
      }
      final results =
          (body is Map ? body['results'] : body) as List<dynamic>? ?? [];
      return Right(results
          .whereType<Map<String, dynamic>>()
          .map(Conversation.fromJson)
          .toList());
    } catch (e) {
      return Left(AppFailure(e.toString()));
    }
  }

  Future<Either<AppFailure, Conversation>> createConversation(
      int participantId) async {
    try {
      final res = await _http.post(
        _uri(Endpoints.conversations),
        body: jsonEncode({'participant_ids': [participantId]}),
        headers: {'Content-Type': 'application/json'},
      );
      final body = jsonDecode(res.body);
      if (res.statusCode != 200 && res.statusCode != 201) {
        return Left(AppFailure(
          body is Map<String, dynamic>
              ? _err(body)
              : 'Failed to create conversation',
        ));
      }
      return Right(Conversation.fromJson(body as Map<String, dynamic>));
    } catch (e) {
      return Left(AppFailure(e.toString()));
    }
  }

  Future<Either<AppFailure, List<ChatMessage>>> listMessages(
      int conversationId) async {
    try {
      final res = await _http
          .get(_uri(Endpoints.conversationMessages(conversationId)));
      final body = jsonDecode(res.body);
      if (res.statusCode != 200) {
        return Left(AppFailure(
          body is Map<String, dynamic>
              ? _err(body)
              : 'Failed to load messages',
        ));
      }
      final results =
          (body is Map ? body['results'] : body) as List<dynamic>? ?? [];
      return Right(results
          .whereType<Map<String, dynamic>>()
          .map(ChatMessage.fromJson)
          .toList());
    } catch (e) {
      return Left(AppFailure(e.toString()));
    }
  }

  Future<Either<AppFailure, ChatMessage>> sendMessage(
      int conversationId, String content) async {
    try {
      final res = await _http.post(
        _uri(Endpoints.conversationMessages(conversationId)),
        body: jsonEncode({'content': content}),
        headers: {'Content-Type': 'application/json'},
      );
      final body = jsonDecode(res.body);
      if (res.statusCode != 200 && res.statusCode != 201) {
        return Left(AppFailure(
          body is Map<String, dynamic> ? _err(body) : 'Failed to send message',
        ));
      }
      return Right(ChatMessage.fromJson(body as Map<String, dynamic>));
    } catch (e) {
      return Left(AppFailure(e.toString()));
    }
  }

  Future<WebSocketChannel?> openChatSocket(int conversationId) async {
    try {
      final token = await _storage.read(TokenKeys.access);
      if (token == null || token.isEmpty) return null;
      final wsUrl = AppConfigs.chatWsUrl(conversationId, token);
      return WebSocketChannel.connect(Uri.parse(wsUrl));
    } catch (_) {
      return null;
    }
  }

  void sendWsMessage(WebSocketChannel channel, String content) {
    channel.sink.add(jsonEncode({
      'type': 'chat_message',
      'content': content,
    }));
  }
}
