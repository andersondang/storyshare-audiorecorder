// Stub implementation for permission_handler on web

enum PermissionStatus {
  denied,
  granted,
  restricted,
  limited,
  permanentlyDenied,
}

extension PermissionStatusGetters on PermissionStatus {
  bool get isGranted => this == PermissionStatus.granted;
  bool get isDenied => this == PermissionStatus.denied;
  bool get isRestricted => this == PermissionStatus.restricted;
  bool get isLimited => this == PermissionStatus.limited;
  bool get isPermanentlyDenied => this == PermissionStatus.permanentlyDenied;
}

class PermissionActions {
  Future<PermissionStatus> request() async {
    // On web, we'll assume permissions are granted
    return PermissionStatus.granted;
  }

  Future<bool> get isGranted async => true;

  // Add the missing status getter
  Future<PermissionStatus> get status async => PermissionStatus.granted;
}

class Permission {
  static PermissionActions microphone = PermissionActions();
  static PermissionActions storage = PermissionActions();
  static PermissionActions camera = PermissionActions();
}
