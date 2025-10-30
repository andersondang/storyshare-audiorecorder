// Stub implementation for dart:io on web

class File {
  final String path;

  File(this.path);

  bool existsSync() => false;

  Future<void> delete() async {
    throw UnsupportedError('File operations not supported on web');
  }

  void deleteSync() {
    throw UnsupportedError('File operations not supported on web');
  }
}
