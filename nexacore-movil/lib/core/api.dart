import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'models.dart';

/// Error devuelto por la API (mensaje listo para mostrar al usuario).
class ApiError implements Exception {
  final int status;
  final String message;
  const ApiError(this.status, this.message);
  @override
  String toString() => message;
}

/// Cliente HTTP de la API de NexaCore (la misma que usa la web).
/// La URL se puede cambiar al compilar: --dart-define=API_URL=http://10.0.2.2:4000
class Api {
  static const base = String.fromEnvironment('API_URL',
      defaultValue: 'https://nexacore-qllh.onrender.com');

  /// El plan gratuito de Render "duerme" el servidor: el primer llamado puede tardar cerca de un minuto.
  static const _timeout = Duration(seconds: 90);

  String? token;

  /// Se llama cuando el servidor rechaza el token (sesión vencida).
  void Function()? onUnauthorized;

  /// URL absoluta de un recurso del servidor (/uploads/..., /Products/...).
  static String url(String path) =>
      path.startsWith('http') ? path : '$base${path.startsWith('/') ? '' : '/'}$path';

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  Map<String, String> get authHeaders =>
      {if (token != null) 'Authorization': 'Bearer $token'};

  Future<dynamic> get(String path) => _send('GET', path);
  Future<dynamic> post(String path, [Object? body]) =>
      _send('POST', path, body);
  Future<dynamic> put(String path, [Object? body]) => _send('PUT', path, body);
  Future<dynamic> patch(String path, [Object? body]) =>
      _send('PATCH', path, body);
  Future<dynamic> delete(String path) => _send('DELETE', path);

  Future<dynamic> _send(String method, String path, [Object? body]) async {
    final req = http.Request(method, Uri.parse('$base/api$path'))
      ..headers.addAll(_headers);
    if (body != null) req.body = jsonEncode(body);
    return _run(() => req.send());
  }

  /// Envía un archivo (multipart) en el campo [campo].
  Future<dynamic> upload(String path, String campo, ArchivoLocal archivo,
      {Map<String, String> fields = const {}}) {
    final req = http.MultipartRequest('POST', Uri.parse('$base/api$path'))
      ..headers.addAll(authHeaders)
      ..fields.addAll(fields)
      ..files.add(http.MultipartFile.fromBytes(campo, archivo.bytes,
          filename: archivo.nombre,
          // Sin el tipo, el archivo viaja como application/octet-stream.
          contentType: MediaType.parse(archivo.mime)));
    return _run(() => req.send());
  }

  /// Descarga un archivo protegido (comprobantes de pago).
  Future<List<int>> bytes(String path) async {
    try {
      final r = await http
          .get(Uri.parse('$base/api$path'), headers: authHeaders)
          .timeout(_timeout);
      if (r.statusCode >= 400) throw _error(r.statusCode, r.body);
      return r.bodyBytes;
    } on ApiError {
      rethrow;
    } catch (e) {
      throw _red(e);
    }
  }

  Future<dynamic> _run(Future<http.StreamedResponse> Function() send) async {
    try {
      final r = await http.Response.fromStream(await send().timeout(_timeout));
      if (r.statusCode >= 400) throw _error(r.statusCode, r.body);
      if (r.body.isEmpty) return null;
      return jsonDecode(utf8.decode(r.bodyBytes));
    } on ApiError {
      rethrow;
    } catch (e) {
      throw _red(e);
    }
  }

  ApiError _error(int status, String body) {
    String msg;
    try {
      msg = (jsonDecode(body) as Map)['error']?.toString() ??
          'Error $status del servidor.';
    } catch (_) {
      msg = 'Error $status del servidor.';
    }
    if (status == 401 && token != null) onUnauthorized?.call();
    return ApiError(status, msg);
  }

  ApiError _red(Object e) {
    if (e is TimeoutException) {
      return const ApiError(0,
          'El servidor tardó demasiado en responder. Intenta de nuevo en unos segundos.');
    }
    if (e is SocketException || e is http.ClientException) {
      return const ApiError(0,
          'Sin conexión con el servidor. Revisa tu conexión a internet.');
    }
    return ApiError(0, 'Error inesperado: $e');
  }
}
