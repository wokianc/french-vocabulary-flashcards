class ServerInfo {
  const ServerInfo({
    required this.serverName,
    required this.version,
    required this.host,
    required this.port,
    required this.apiBasePath,
    required this.localUrl,
    required this.manualConnectionUrl,
    required this.mobileRegistrationAllowed,
    required this.mdnsStatus,
  });

  final String serverName;
  final String version;
  final String host;
  final int port;
  final String apiBasePath;
  final String localUrl;
  final String manualConnectionUrl;
  final bool mobileRegistrationAllowed;
  final String mdnsStatus;

  factory ServerInfo.fromJson(Map<String, Object?> json) {
    final mdns = json['mdns'];
    return ServerInfo(
      serverName: _string(json, 'server_name'),
      version: _string(json, 'version'),
      host: _string(json, 'host'),
      port: _int(json, 'port'),
      apiBasePath: _string(json, 'api_base_path'),
      localUrl: _string(json, 'local_url'),
      manualConnectionUrl: _string(json, 'manual_connection_url'),
      mobileRegistrationAllowed:
          json['allow_mobile_registration'] as bool? ?? false,
      mdnsStatus: mdns is Map<String, Object?>
          ? (mdns['status'] as String? ?? 'unknown')
          : 'unknown',
    );
  }
}

class ServerCandidate {
  const ServerCandidate({
    required this.uri,
    required this.source,
    this.name,
  });

  final Uri uri;
  final ServerCandidateSource source;
  final String? name;
}

enum ServerCandidateSource {
  mdns,
  lastKnown,
  manual,
}

class ServerConnection {
  const ServerConnection({
    required this.uri,
    required this.source,
    required this.info,
  });

  final Uri uri;
  final ServerCandidateSource source;
  final ServerInfo info;
}

class ServerConnectionFailure implements Exception {
  const ServerConnectionFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

Uri normalizeServerUri(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) {
    throw const ServerConnectionFailure('Enter a server URL.');
  }
  final withScheme = trimmed.contains('://') ? trimmed : 'http://$trimmed';
  final uri = Uri.tryParse(withScheme);
  if (uri == null || uri.host.isEmpty) {
    throw const ServerConnectionFailure('Enter a valid server URL.');
  }
  if (uri.scheme != 'http' && uri.scheme != 'https') {
    throw const ServerConnectionFailure('Use http:// or https://.');
  }
  final port = uri.hasPort ? uri.port : (uri.scheme == 'https' ? 443 : 80);
  return Uri(
    scheme: uri.scheme,
    host: uri.host,
    port: port,
  );
}

String _string(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is String) {
    return value;
  }
  throw ServerConnectionFailure('Missing server field: $key');
}

int _int(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is int) {
    return value;
  }
  throw ServerConnectionFailure('Missing server field: $key');
}
