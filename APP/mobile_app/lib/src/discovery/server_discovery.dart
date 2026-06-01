import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:multicast_dns/multicast_dns.dart';

import '../auth/auth_models.dart';
import '../auth/session_store.dart';
import 'server_models.dart';

abstract interface class ServerDiscoveryService {
  Future<ServerConnection?> discover();
}

class ServerHealthClient {
  const ServerHealthClient(
    this._httpClient, {
    this.timeout = const Duration(seconds: 4),
  });

  final http.Client _httpClient;
  final Duration timeout;

  Future<ServerInfo> fetchServerInfo(Uri uri) async {
    try {
      final response =
          await _httpClient.get(_mobileInfoUri(uri)).timeout(timeout);
      if (response.statusCode != 200) {
        throw ServerConnectionFailure(
            'Server returned ${response.statusCode}.');
      }
      return ServerInfo.fromJson(decodeObject(response.body));
    } on TimeoutException {
      throw const ServerConnectionFailure('Server did not respond.');
    } on http.ClientException catch (error) {
      throw ServerConnectionFailure(error.message);
    } on AuthFailure catch (error) {
      throw ServerConnectionFailure(error.message);
    }
  }

  Uri _mobileInfoUri(Uri serverBaseUri) {
    return serverBaseUri.replace(
      path: '/api/mobile/server/info',
      query: null,
      fragment: null,
    );
  }
}

class CompositeServerDiscoveryService implements ServerDiscoveryService {
  const CompositeServerDiscoveryService({
    required MdnsServerDiscoveryService mdnsDiscovery,
    required ServerSettingsStore settingsStore,
    required ServerHealthClient healthClient,
  })  : _mdnsDiscovery = mdnsDiscovery,
        _settingsStore = settingsStore,
        _healthClient = healthClient;

  final MdnsServerDiscoveryService _mdnsDiscovery;
  final ServerSettingsStore _settingsStore;
  final ServerHealthClient _healthClient;

  @override
  Future<ServerConnection?> discover() async {
    final candidates = <ServerCandidate>[
      ...await _mdnsDiscovery.findCandidates(),
    ];
    final lastKnown = await _settingsStore.readLastServerUri();
    if (lastKnown != null) {
      candidates.add(
        ServerCandidate(
          uri: lastKnown,
          source: ServerCandidateSource.lastKnown,
        ),
      );
    }

    for (final candidate in candidates) {
      final connection = await tryConnect(candidate);
      if (connection != null) {
        return connection;
      }
    }
    return null;
  }

  Future<ServerConnection?> tryConnect(ServerCandidate candidate) async {
    try {
      final info = await _healthClient.fetchServerInfo(candidate.uri);
      await _settingsStore.saveLastServerUri(candidate.uri);
      return ServerConnection(
        uri: candidate.uri,
        source: candidate.source,
        info: info,
      );
    } on ServerConnectionFailure {
      return null;
    }
  }
}

class MdnsServerDiscoveryService {
  const MdnsServerDiscoveryService({
    this.serviceType = '_french_vocab_server._tcp.local.',
    this.timeout = const Duration(seconds: 3),
  });

  final String serviceType;
  final Duration timeout;

  Future<List<ServerCandidate>> findCandidates() async {
    final client = MDnsClient();
    final candidates = <ServerCandidate>[];
    try {
      await client.start();
      await for (final ptr in client
          .lookup<PtrResourceRecord>(
            ResourceRecordQuery.serverPointer(serviceType),
          )
          .timeout(timeout)) {
        final records = await _resolveService(client, ptr.domainName);
        candidates.addAll(records);
      }
    } on Object {
      return candidates;
    } finally {
      client.stop();
    }
    return _dedupe(candidates);
  }

  Future<List<ServerCandidate>> _resolveService(
    MDnsClient client,
    String domainName,
  ) async {
    final resolved = <ServerCandidate>[];
    try {
      await for (final srv in client
          .lookup<SrvResourceRecord>(
            ResourceRecordQuery.service(domainName),
          )
          .timeout(timeout)) {
        final hosts = await _resolveHost(client, srv.target);
        for (final host in hosts) {
          resolved.add(
            ServerCandidate(
              uri: Uri(scheme: 'http', host: host, port: srv.port),
              source: ServerCandidateSource.mdns,
              name: domainName,
            ),
          );
        }
      }
    } on TimeoutException {
      return resolved;
    }
    return resolved;
  }

  Future<List<String>> _resolveHost(MDnsClient client, String host) async {
    final hosts = <String>[];
    try {
      await for (final record in client
          .lookup<IPAddressResourceRecord>(
            ResourceRecordQuery.addressIPv4(host),
          )
          .timeout(timeout)) {
        hosts.add(record.address.address);
      }
    } on TimeoutException {
      return [host];
    }
    if (hosts.isNotEmpty) {
      return hosts;
    }
    return [host];
  }

  List<ServerCandidate> _dedupe(List<ServerCandidate> candidates) {
    final seen = <String>{};
    return [
      for (final candidate in candidates)
        if (seen.add(candidate.uri.toString())) candidate,
    ];
  }
}
