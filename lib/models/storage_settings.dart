/// Storage configuration settings for the app
class StorageSettings {
  final bool saveLocally;
  final bool uploadToFirebase;
  final bool uploadToICloud;
  final String? iCloudContainerId;

  const StorageSettings({
    this.saveLocally = true, // Always save locally
    this.uploadToFirebase = false,
    this.uploadToICloud = false,
    this.iCloudContainerId,
  });

  /// Copy with new values
  StorageSettings copyWith({
    bool? saveLocally,
    bool? uploadToFirebase,
    bool? uploadToICloud,
    String? iCloudContainerId,
  }) {
    return StorageSettings(
      saveLocally: saveLocally ?? this.saveLocally,
      uploadToFirebase: uploadToFirebase ?? this.uploadToFirebase,
      uploadToICloud: uploadToICloud ?? this.uploadToICloud,
      iCloudContainerId: iCloudContainerId ?? this.iCloudContainerId,
    );
  }

  /// Convert to map for storage
  Map<String, dynamic> toMap() {
    return {
      'saveLocally': saveLocally,
      'uploadToFirebase': uploadToFirebase,
      'uploadToICloud': uploadToICloud,
      'iCloudContainerId': iCloudContainerId,
    };
  }

  /// Create from map
  factory StorageSettings.fromMap(Map<String, dynamic> map) {
    return StorageSettings(
      saveLocally: map['saveLocally'] ?? true,
      uploadToFirebase: map['uploadToFirebase'] ?? false,
      uploadToICloud: map['uploadToICloud'] ?? false,
      iCloudContainerId: map['iCloudContainerId'],
    );
  }

  /// Default settings (local only)
  factory StorageSettings.defaultSettings() {
    return const StorageSettings(
      saveLocally: true,
      uploadToFirebase: false,
      uploadToICloud: false,
    );
  }

  /// Get active upload destinations
  List<String> get activeUploadDestinations {
    final destinations = <String>[];
    if (uploadToFirebase) destinations.add('Firebase');
    if (uploadToICloud) destinations.add('iCloud');
    return destinations;
  }

  /// Check if any cloud storage is enabled
  bool get hasCloudStorage {
    return uploadToFirebase || uploadToICloud;
  }

  /// Get storage summary for display
  String get storageSummary {
    final destinations = <String>[];
    if (saveLocally) destinations.add('Local');
    if (uploadToFirebase) destinations.add('Firebase');
    if (uploadToICloud) destinations.add('iCloud');

    if (destinations.length == 1) {
      return '${destinations.first} only';
    }
    return destinations.join(' + ');
  }

  @override
  String toString() {
    return 'StorageSettings(local: $saveLocally, firebase: $uploadToFirebase, iCloud: $uploadToICloud)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is StorageSettings &&
        other.saveLocally == saveLocally &&
        other.uploadToFirebase == uploadToFirebase &&
        other.uploadToICloud == uploadToICloud &&
        other.iCloudContainerId == iCloudContainerId;
  }

  @override
  int get hashCode {
    return saveLocally.hashCode ^
        uploadToFirebase.hashCode ^
        uploadToICloud.hashCode ^
        iCloudContainerId.hashCode;
  }
}
