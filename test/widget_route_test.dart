import 'package:citizenshipnz/features/widget/widget_sync.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('nz.citizenship/widget');

  group('handleWidgetCall (iOS warm-start push)', () {
    test('accepts the two known routes and reports them handled', () async {
      final got = <String>[];
      expect(await handleWidgetCall(const MethodCall('openRoute', '/dashboard'), got.add), true);
      expect(await handleWidgetCall(const MethodCall('openRoute', '/residency'), got.add), true);
      expect(got, ['/dashboard', '/residency']);
    });

    test('rejects unknown, malformed or missing routes without navigating, so native keeps them pending', () async {
      final got = <String>[];
      expect(await handleWidgetCall(const MethodCall('openRoute', '/admin'), got.add), false);
      expect(await handleWidgetCall(const MethodCall('openRoute', 42), got.add), false);
      expect(await handleWidgetCall(const MethodCall('openRoute'), got.add), false);
      expect(got, isEmpty);
    });

    test('an unknown method is reported as not implemented', () async {
      expect(() => handleWidgetCall(const MethodCall('other', '/dashboard'), (_) {}), throwsA(isA<MissingPluginException>()));
    });
  });

  group('WidgetBridge.listenForRoutes platform guard', () {
    Future<Object?> pushFromNative(String route) async {
      Object? decoded;
      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.handlePlatformMessage(
        channel.name,
        const StandardMethodCodec().encodeMethodCall(MethodCall('openRoute', route)),
        (data) {
          if (data != null) decoded = const StandardMethodCodec().decodeEnvelope(data);
        },
      );
      return decoded;
    }

    tearDown(() {
      debugDefaultTargetPlatformOverride = null;
      channel.setMethodCallHandler(null);
    });

    test('on iOS a native push reaches the callback', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final got = <String>[];
      const WidgetBridge().listenForRoutes(got.add);
      expect(await pushFromNative('/residency'), true);
      expect(got, ['/residency']);
    });

    test('on Android no handler is installed: nothing changes there', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final got = <String>[];
      const WidgetBridge().listenForRoutes(got.add);
      expect(await pushFromNative('/residency'), isNull);
      expect(got, isEmpty);
    });
  });
}
