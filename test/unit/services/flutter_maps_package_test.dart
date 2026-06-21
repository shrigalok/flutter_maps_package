import 'package:test/test.dart';

import '../../../lib/src/exceptions/exceptions.dart';
import '../../../lib/src/flutter_maps_package_init.dart';

void main() {
  // Always reset between tests so tests are independent
  tearDown(() => FlutterMapsPackage.reset());

  group('FlutterMapsPackage — getters before initialize()', () {
    test('controller throws InitializationException with "initialized" in message',
        () {
      expect(
        () => FlutterMapsPackage.controller,
        throwsA(isA<InitializationException>().having(
          (e) => e.message.toLowerCase(),
          'message contains "initialized"',
          contains('initialized'),
        )),
      );
    });

    test('places throws InitializationException', () {
      expect(
        () => FlutterMapsPackage.places,
        throwsA(isA<InitializationException>()),
      );
    });

    test('routing throws InitializationException', () {
      expect(
        () => FlutterMapsPackage.routing,
        throwsA(isA<InitializationException>()),
      );
    });

    test('adminBoundaries throws InitializationException', () {
      expect(
        () => FlutterMapsPackage.adminBoundaries,
        throwsA(isA<InitializationException>()),
      );
    });
  });

  group('FlutterMapsPackage.reset()', () {
    test('after reset, controller throws InitializationException again', () {
      // Verify reset works — package starts uninitialized after setUp
      FlutterMapsPackage.reset(); // explicit reset (already done in tearDown)
      expect(
        () => FlutterMapsPackage.controller,
        throwsA(isA<InitializationException>()),
      );
    });
  });
}
