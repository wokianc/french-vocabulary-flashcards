import '../../data/api/mobile_contracts.dart';

enum LibraryUpdateDecision {
  upToDate,
  canDownload,
  requiresUserConfirmation,
  requiresLargeDownloadConfirmation,
}

final class NetworkCondition {
  const NetworkCondition({required this.isWifi, required this.isMetered});

  const NetworkCondition.wifi()
      : isWifi = true,
        isMetered = false;

  const NetworkCondition.mobile()
      : isWifi = false,
        isMetered = true;

  final bool isWifi;
  final bool isMetered;
}

final class LibraryUpdateCheck {
  const LibraryUpdateCheck({
    required this.remoteVersion,
    required this.localVersion,
    required this.hasUpdate,
    required this.decision,
  });

  final String? remoteVersion;
  final String? localVersion;
  final bool hasUpdate;
  final LibraryUpdateDecision decision;
}

final class LibraryDownloadPolicy {
  const LibraryDownloadPolicy({
    this.largeDownloadThresholdBytes = 50 * 1024 * 1024,
  });

  final int largeDownloadThresholdBytes;

  bool requiresLargeDownloadConfirmation({
    required LibraryManifest manifest,
    required NetworkCondition network,
  }) {
    final size = manifest.bundleSizeBytes;
    return size >= largeDownloadThresholdBytes &&
        (!network.isWifi || network.isMetered);
  }
}
