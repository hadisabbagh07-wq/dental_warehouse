import 'package:bloc_test/bloc_test.dart';
import 'package:dental_warehouse/core/services/camera_permission/camera_permission_service.dart';
import 'package:dental_warehouse/features/scan/providers/camera_permission/camera_permission_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/scan_fakes.dart';

void main() {
  blocTest<CameraPermissionCubit, CameraPermissionState>(
    'granted already: straight to the camera',
    build: () => CameraPermissionCubit(FakeCameraPermission()),
    act: (c) => c.check(),
    expect: () => [const CameraPermissionState.granted()],
  );

  blocTest<CameraPermissionCubit, CameraPermissionState>(
    'not asked: explain first, prompt only on request',
    build: () => CameraPermissionCubit(
      FakeCameraPermission(access: CameraAccess.askable),
    ),
    act: (c) async {
      await c.check();
      await c.request();
    },
    expect: () => [
      const CameraPermissionState.explain(),
      const CameraPermissionState.granted(),
    ],
  );

  blocTest<CameraPermissionCubit, CameraPermissionState>(
    'refused: denied, and a later check keeps saying denied',
    build: () => CameraPermissionCubit(
      FakeCameraPermission(
        access: CameraAccess.askable,
        answer: CameraAccess.askable,
      ),
    ),
    act: (c) async {
      await c.check();
      await c.request();
      await c.check();
    },
    expect: () => [
      const CameraPermissionState.explain(),
      const CameraPermissionState.denied(),
    ],
  );

  late FakeCameraPermission device;
  blocTest<CameraPermissionCubit, CameraPermissionState>(
    'refused for good: blocked; allowed in settings: granted on return',
    setUp: () => device = FakeCameraPermission(
      access: CameraAccess.askable,
      answer: CameraAccess.blocked,
    ),
    build: () => CameraPermissionCubit(device),
    act: (c) async {
      await c.check();
      await c.request();
      await c.openSettings();
      // The worker allowed it in settings and came back.
      device.access = CameraAccess.granted;
      await c.check();
    },
    expect: () => [
      const CameraPermissionState.explain(),
      const CameraPermissionState.blocked(),
      const CameraPermissionState.granted(),
    ],
    verify: (_) => expect(device.settingsOpened, 1),
  );
}
