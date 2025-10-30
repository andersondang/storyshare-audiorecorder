// Stub implementation for path_provider on web

// Mock Directory class for web
class Directory {
  final String path;
  Directory(this.path);

  bool existsSync() => false;
  Future<void> delete() async =>
      throw UnsupportedError('File operations not supported on web');
}

Future<Directory> getApplicationDocumentsDirectory() async {
  throw UnsupportedError(
    'getApplicationDocumentsDirectory is not supported on web',
  );
}
