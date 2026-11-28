import 'permission_disclosure.dart';

/// Location disclosure, kept for existing callers. See [PermissionDisclosure].
class LocationDisclosure {
  /// Returns true only when the rider accepts. Callers must not request the
  /// runtime permission otherwise.
  static Future<bool> show() =>
      PermissionDisclosure.show(DisclosureKind.location);
}
