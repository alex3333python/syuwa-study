import 'dart:convert';
import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_router/shelf_router.dart';

import 'package:marela_gemini_proxy/gemini_backend.dart';

Future<void> main() async {
  final apiKey = Platform.environment['GEMINI_API_KEY'] ?? '';
  final model = Platform.environment['GEMINI_MODEL'] ?? 'gemini-2.5-flash';
  final port = int.tryParse(Platform.environment['PORT'] ?? '') ?? 8787;
  final backend = GeminiBackend(apiKey: apiKey, model: model);

  final router = Router()
    ..get('/health', (Request request) {
      return Response.ok(
        jsonEncode({
          'ok': true,
          'hasApiKey': apiKey.isNotEmpty,
          'model': model,
        }),
        headers: _jsonHeaders,
      );
    })
    ..post('/v1/analyze', (Request request) => _handle(request, backend.analyze))
    ..post('/v1/generate', (Request request) {
      return _handle(request, backend.generate);
    })
    ..post('/v1/convert', (Request request) async {
      try {
        final payload = await _readJson(request);
        final image = payload['imageBase64']?.toString() ?? '';
        final mime = payload['mimeType']?.toString() ?? 'image/png';
        if (image.isEmpty) {
          return _error(400, 'imageBase64 がありません。');
        }
        final result = await backend.convert(
          payload: payload,
          mimeType: mime,
          imageBase64: image,
        );
        return Response.ok(jsonEncode(result), headers: _jsonHeaders);
      } on GeminiBackendException catch (error) {
        return _error(502, error.message);
      } catch (error) {
        return _error(400, error.toString());
      }
    });

  final handler = const Pipeline()
      .addMiddleware(_cors())
      .addMiddleware(logRequests())
      .addHandler(router.call);

  final server = await shelf_io.serve(handler, InternetAddress.anyIPv4, port);
  stdout.writeln(
    'Marela teacher Gemini proxy listening on http://127.0.0.1:${server.port}',
  );
  if (apiKey.isEmpty) {
    stdout.writeln('WARNING: GEMINI_API_KEY is empty. Set it before demo use.');
  }
}

Future<Response> _handle(
  Request request,
  Future<Map<String, dynamic>> Function(Map<String, dynamic> payload) action,
) async {
  try {
    final payload = await _readJson(request);
    final result = await action(payload);
    return Response.ok(jsonEncode(result), headers: _jsonHeaders);
  } on GeminiBackendException catch (error) {
    return _error(502, error.message);
  } catch (error) {
    return _error(400, error.toString());
  }
}

Future<Map<String, dynamic>> _readJson(Request request) async {
  final raw = await request.readAsString();
  final decoded = jsonDecode(raw);
  if (decoded is Map<String, dynamic>) return decoded;
  if (decoded is Map) return Map<String, dynamic>.from(decoded);
  throw const FormatException('JSON object required');
}

Response _error(int status, String message) {
  return Response(
    status,
    body: jsonEncode({'error': message}),
    headers: _jsonHeaders,
  );
}

Middleware _cors() {
  const headers = {
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
    'Access-Control-Allow-Headers': 'Origin, Content-Type',
  };
  return (Handler inner) {
    return (Request request) async {
      if (request.method == 'OPTIONS') {
        return Response.ok('', headers: headers);
      }
      final response = await inner(request);
      return response.change(headers: headers);
    };
  };
}

const _jsonHeaders = {
  'Content-Type': 'application/json; charset=utf-8',
};
