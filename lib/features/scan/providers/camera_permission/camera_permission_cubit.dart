import 'package:dental_warehouse/core/services/camera_permission/camera_permission_service.dart';
import 'package:dental_warehouse/features/scan/providers/camera_permission/camera_permission_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/features/scan/providers/camera_permission/camera_permission_state.dart';

/// Asks for the camera in context: the explanation first, the system
/// prompt only when the worker taps "السماح بالكاميرا", and a way out
/// (search by name, settings) when the answer is no.
class CameraPermissionCubit extends Cubit<CameraPermissionState> {
  new(this._service) : super(const CameraPermissionState.checking());

  final CameraPermissionService _service;

  /// On open and when the app comes back (the worker may have changed
  /// the setting). A refusal seen in this screen stays "denied".
  Future<void> check() async {
    final access = await _service.status();
    if (isClosed) return;
    emit(switch (access) {
      CameraAccess.granted => const CameraPermissionState.granted(),
      CameraAccess.blocked => const CameraPermissionState.blocked(),
      CameraAccess.askable when state is CameraPermissionDenied => state,
      CameraAccess.askable => const CameraPermissionState.explain(),
    });
  }

  Future<void> request() async {
    final access = await _service.request();
    if (isClosed) return;
    emit(switch (access) {
      CameraAccess.granted => const CameraPermissionState.granted(),
      CameraAccess.blocked => const CameraPermissionState.blocked(),
      CameraAccess.askable => const CameraPermissionState.denied(),
    });
  }

  Future<void> openSettings() => _service.openSettings();
}
