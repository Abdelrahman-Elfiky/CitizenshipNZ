import 'package:citizenshipnz/core/models/content.dart';
import 'package:citizenshipnz/core/widgets/date_field.dart';
import 'package:citizenshipnz/core/widgets/immersive_date_stage.dart';
import 'package:citizenshipnz/core/providers.dart';
import 'package:citizenshipnz/core/widgets/pages.dart';
import 'package:citizenshipnz/features/guides/widgets/guide_intro.dart';
import 'package:citizenshipnz/features/profile/services/avatar_state.dart';
import 'package:citizenshipnz/features/profile/widgets/profile_avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('nz.citizenship/avatar');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  Future<ProviderContainer> container([Map<String, Object> initial = const {}]) async {
    SharedPreferences.setMockInitialValues(initial);
    final c = ProviderContainer(overrides: [sharedPrefsProvider.overrideWithValue(await SharedPreferences.getInstance())]);
    addTearDown(c.dispose);
    return c;
  }

  group('profile picture', () {
    final calls = <MethodCall>[];
    Object? reply;
    setUp(() {
      calls.clear();
      reply = null;
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        if (call.method != 'pick') return null;
        if (reply is PlatformException) throw reply as PlatformException;
        return reply;
      });
    });
    tearDown(() => messenger.setMockMethodCallHandler(channel, null));

    test('none by default; a saved path whose file is gone falls back to the default', () async {
      expect((await container()).read(avatarProvider), isNull);
      expect((await container({avatarStoreKey: '/nowhere/avatar_1.jpg'})).read(avatarProvider), isNull);
    });

    test('picking stores only the path and prunes older copies; remove clears it', () async {
      final c = await container();
      reply = '/data/files/avatar/avatar_2.jpg';
      expect(await c.read(avatarProvider.notifier).pick(), isNull);
      expect(c.read(avatarProvider), reply);
      expect((await SharedPreferences.getInstance()).getString(avatarStoreKey), reply);
      expect(calls.last.method, 'prune');
      expect(calls.last.arguments, 'avatar_2.jpg');
      await c.read(avatarProvider.notifier).remove();
      expect(c.read(avatarProvider), isNull);
      expect((await SharedPreferences.getInstance()).getString(avatarStoreKey), isNull);
      expect(calls.last.arguments, isNull);
    });

    test('cancel changes nothing; an unreadable image reports a message and keeps the old picture', () async {
      final c = await container();
      expect(await c.read(avatarProvider.notifier).pick(), isNull);
      expect(c.read(avatarProvider), isNull);
      reply = PlatformException(code: 'unreadable');
      expect(await c.read(avatarProvider.notifier).pick(), contains("couldn't open"));
      expect(c.read(avatarProvider), isNull);
    });

    testWidgets('the default avatar shows the initial and offers to add a photo', (t) async {
      final c = await container();
      await t.pumpWidget(UncontrolledProviderScope(container: c, child: const MaterialApp(home: Scaffold(body: ProfileAvatar(name: 'sam')))));
      expect(find.text('S'), findsOneWidget);
      expect(find.byIcon(Icons.photo_camera_outlined), findsOneWidget);
      await t.tap(find.byIcon(Icons.photo_camera_outlined));
      await t.pumpAndSettle();
      expect(calls.single.method, 'pick');
    });
  });

  group('guide opening text', () {
    setUp(revealedGuides.clear);
    const block = Block(type: BlockType.p, segs: [Seg('The opening paragraph of this guide explains the requirement.')]);
    Widget host(String id) => ProviderScope(
          overrides: [contentProvider.overrideWith((ref) async => throw UnimplementedError())],
          child: MaterialApp(home: Scaffold(body: GuideIntro(key: ValueKey(id), id: id, heading: 'A guide heading', opening: block))),
        );

    testWidgets('reveals progressively without changing size, and only once per guide', (t) async {
      await t.pumpWidget(host('one'));
      final size = t.getSize(find.byType(GuideIntro));
      expect(t.hasRunningAnimations, isTrue);
      await t.pumpAndSettle();
      expect(t.getSize(find.byType(GuideIntro)), size);
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(host('one'));
      expect(t.hasRunningAnimations, isFalse, reason: 'already seen: no replay');
    });
  });

  testWidgets('date entry has nothing above its coloured component: the name is inside it', (t) async {
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(child: DateField(label: 'Left NZ', value: '2025-03-10', compact: true, onChanged: (_) {})),
      ),
    ));
    final box = t.getRect(find.byType(AnimatedContainer).first);
    final name = t.getRect(find.textContaining('LEFT NZ'));
    expect(name.top, greaterThan(box.top));
    expect(name.bottom, lessThan(box.bottom));
    expect(box.top, 0, reason: 'no external label taking space above the component');
  });

  testWidgets('the date step shows only the scroll wheel: no title, label or second date above it', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ImmersiveDateStage(
          title: 'Residency date',
          description: 'The date your resident visa was granted.',
          value: '2022-01-01',
          initial: DateTime(2022),
          min: DateTime(1990),
          max: DateTime(2026, 12, 1),
          onChanged: (_) {},
          actions: const [],
        ),
      ),
    ));
    expect(find.byType(ListWheelScrollView), findsNWidgets(3));
    expect(find.byType(CalendarDatePicker), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Residency date'), findsNothing);
    expect(find.text('01 / 01 / 2022'), findsNothing);
    final wheelTop = t.getRect(find.byKey(const ValueKey('wheel-day'))).top;
    for (final e in find.byType(Text).evaluate()) {
      expect(t.getRect(find.byElementPredicate((x) => x == e)).bottom, greaterThan(wheelTop), reason: '${(e.widget as Text).data} is above the wheel');
    }
  });

  testWidgets('tab pages keep their last item clear of a floating bar that covers the page', (t) async {
    await t.pumpWidget(const MaterialApp(
      home: Scaffold(
        extendBody: true,
        bottomNavigationBar: SizedBox(height: 64),
        body: TabPage(title: 'T', children: [SizedBox(height: 2000), Text('last item')]),
      ),
    ));
    await t.drag(find.byType(ListView), const Offset(0, -5000));
    await t.pumpAndSettle();
    expect(t.getRect(find.text('last item')).bottom, lessThan(600 - 64));
  });
}
