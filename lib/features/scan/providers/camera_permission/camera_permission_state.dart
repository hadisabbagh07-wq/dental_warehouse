import 'package:freezed_annotation/freezed_annotation.dart';

part 'camera_permission_state.freezed.dart';

/// The camera permission as the scan screens show it.
@freezed
sealed class CameraPermissionState with _$CameraPermissionState {
  const factory checking() = CameraPermissionChecking;

  /// Before the system prompt: why the app needs the camera.
  const factory explain() = CameraPermissionExplain;

  /// The worker said no; they can try again or search by name.
  const factory denied() = CameraPermissionDenied;

  /// Only the system settings can allow it now.
  const factory blocked() = CameraPermissionBlocked;

  const factory granted() = CameraPermissionGranted;
}
