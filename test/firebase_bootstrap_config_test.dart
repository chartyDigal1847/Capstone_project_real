import 'package:flutter_test/flutter_test.dart';
import 'package:locentra/firebase/bootstrap.dart';

void main() {
  test('debug build refuses Firebase without explicit emulator selection', () {
    expect(
      () => validateFirebaseBootstrapConfiguration(
        debugBuild: true,
        useEmulators: false,
        emulatorProjectId: 'demo-localspot',
        emulatorHost: '',
      ),
      throwsStateError,
    );
  });

  test('emulator build requires the demo project and an explicit host', () {
    expect(
      () => validateFirebaseBootstrapConfiguration(
        debugBuild: true,
        useEmulators: true,
        emulatorProjectId: 'production-project',
        emulatorHost: '192.168.1.58',
      ),
      throwsStateError,
    );
    expect(
      () => validateFirebaseBootstrapConfiguration(
        debugBuild: true,
        useEmulators: true,
        emulatorProjectId: 'demo-localspot',
        emulatorHost: '',
      ),
      throwsStateError,
    );
  });

  test('emulator configuration is rejected in release builds', () {
    expect(
      () => validateFirebaseBootstrapConfiguration(
        debugBuild: false,
        useEmulators: true,
        emulatorProjectId: 'demo-localspot',
        emulatorHost: '192.168.1.58',
        workerBackendUrl: 'https://locentra.example.workers.dev',
      ),
      throwsStateError,
    );
  });

  test('emulator ports are validated and may be overridden for local runs', () {
    expect(
      () => validateFirebaseBootstrapConfiguration(
        debugBuild: true,
        useEmulators: true,
        emulatorProjectId: 'demo-localspot',
        emulatorHost: '192.168.1.58',
        authEmulatorPort: 19099,
        firestoreEmulatorPort: 18080,
      ),
      returnsNormally,
    );
    expect(
      () => validateFirebaseBootstrapConfiguration(
        debugBuild: true,
        useEmulators: true,
        emulatorProjectId: 'demo-localspot',
        emulatorHost: '192.168.1.58',
        authEmulatorPort: 70000,
      ),
      throwsStateError,
    );
  });

  test('release without Worker URL throws', () {
    expect(
      () => validateFirebaseBootstrapConfiguration(
        debugBuild: false,
        useEmulators: false,
        emulatorProjectId: 'demo-localspot',
        emulatorHost: '',
        workerBackendUrl: '',
      ),
      throwsStateError,
    );
  });

  test('release with valid HTTPS Worker URL passes', () {
    expect(
      () => validateFirebaseBootstrapConfiguration(
        debugBuild: false,
        useEmulators: false,
        emulatorProjectId: 'demo-localspot',
        emulatorHost: '',
        workerBackendUrl: 'https://locentra.example.workers.dev',
      ),
      returnsNormally,
    );
  });

  test('release with LAN/IP URL throws', () {
    for (final url in [
      'http://locentra.example.workers.dev',
      'https://localhost.',
      'https://gateway.local',
      'https://worker.home.arpa',
      'https://192.168.1.10',
    ]) {
      expect(
        () => validateFirebaseBootstrapConfiguration(
          debugBuild: false,
          useEmulators: false,
          emulatorProjectId: 'demo-localspot',
          emulatorHost: '',
          workerBackendUrl: url,
        ),
        throwsStateError,
        reason: 'Release builds must reject $url',
      );
    }
  });
}
