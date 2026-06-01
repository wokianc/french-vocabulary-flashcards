enum LibraryImportFailureKind {
  network,
  unauthorized,
  noActiveLibrary,
  confirmationRequired,
  largeDownloadConfirmationRequired,
  invalidBundle,
  checksumMismatch,
  server,
}

final class LibraryImportFailure implements Exception {
  const LibraryImportFailure(this.kind, this.message);

  final LibraryImportFailureKind kind;
  final String message;

  @override
  String toString() => 'LibraryImportFailure($kind): $message';
}
