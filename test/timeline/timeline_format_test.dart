// The timeline format: versions, its two steps (v1 → v2: rotation became
// three angles; v2 → v3: renamed components and fields), refusing newer
// files, and a package's renames applied whatever the version.

import 'dart:convert';

import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

List<String> _keyed(Map<String, dynamic> timeline) => [
  for (final t in timeline['tracks'] as List)
    if ((t as Map)['component'] != null) '${t['component']}.${t['field']}',
];

void main() {
  test('a file without formatVersion is v1, and comes out current', () {
    final v1 = <String, dynamic>{'name': 't', 'tracks': <dynamic>[]};
    expect(TimelineFormat.versionOf(v1), 1);
    final out = TimelineFormat.migrate(v1);
    expect(out['formatVersion'], TimelineFormat.current);
    expect(v1.containsKey('formatVersion'), isFalse);
  });

  test('a timeline from a newer engine is refused', () {
    expect(
      () =>
          TimelineFormat.migrate({'formatVersion': TimelineFormat.current + 1}),
      throwsA(isA<UnsupportedFormatVersionException>()),
    );
  });

  test('v1 rotation tracks key the right channels; offsets are dropped', () {
    final v1 = <String, dynamic>{
      'tracks': [
        {
          'kind': 'property',
          'component': 'TransformComponent',
          'field': 'rotationX',
        },
        {
          'kind': 'property',
          'component': 'TransformComponent',
          'field': 'rotationY',
        },
        {
          'kind': 'property',
          'component': 'TransformComponent',
          'field': 'rotation',
        },
        {
          'kind': 'property',
          'component': 'ParentComponent',
          'field': 'localOffset',
          'channel': 'dx',
        },
        {'kind': 'event', 'events': []},
      ],
    };
    final copy = jsonDecode(jsonEncode(v1));
    final out = TimelineFormat.migrate(v1);
    expect(v1, copy, reason: 'the input is never changed');
    expect(out['formatVersion'], TimelineFormat.current);
    final tracks = (out['tracks'] as List).cast<Map>();
    expect(tracks, hasLength(4));
    expect([tracks[0]['field'], tracks[0]['channel']], ['rotation', 'x']);
    expect([tracks[1]['field'], tracks[1]['channel']], ['rotation', 'y']);
    expect([tracks[2]['field'], tracks[2]['channel']], ['rotation', 'z']);
    expect(tracks[3]['kind'], 'event');
  });

  test("a package's v1 track rule runs after the engine's", () {
    final hooks = MigrationHooks();
    hooks.perTrack.add(
      (track) => track['field'] == 'gone' ? null : (track..['seen'] = true),
    );
    final out = TimelineFormat.migrate({
      'formatVersion': 1,
      'tracks': [
        {'kind': 'property', 'component': 'KitComponent', 'field': 'gone'},
        {'kind': 'property', 'component': 'KitComponent', 'field': 'kept'},
      ],
    }, hooks: hooks);
    expect(out['tracks'], [
      {
        'kind': 'property',
        'component': 'KitComponent',
        'field': 'kept',
        'seen': true,
      },
    ]);
  });

  test('a v2 timeline keys a renamed component by its new name', () {
    final hooks = MigrationHooks()
      ..renamedTypes['KitThing'] = 'KitThingComponent';
    final out = TimelineFormat.migrate({
      'formatVersion': 2,
      'tracks': [
        {'kind': 'property', 'component': 'Light2D', 'field': 'intensity'},
        {'kind': 'property', 'component': 'KitThing', 'field': 'speed'},
        {
          'kind': 'property',
          'component': 'TransformComponent',
          'field': 'position',
        },
      ],
    }, hooks: hooks);
    expect(out['formatVersion'], 3);
    expect(
      [for (final t in out['tracks'] as List) (t as Map)['component']],
      ['Light2DComponent', 'KitThingComponent', 'TransformComponent'],
    );
  });

  test('a v2 timeline keys a renamed field by its new name', () {
    final out = TimelineFormat.migrate({
      'formatVersion': 2,
      'tracks': [
        {'kind': 'property', 'component': 'Light2D', 'field': 'colour'},
        {
          'kind': 'property',
          'component': 'Light2DComponent',
          'field': 'castsShadows',
        },
        {
          'kind': 'property',
          'component': 'AudioSourceComponent',
          'field': 'is3d',
        },
        {'kind': 'property', 'component': 'Light2D', 'field': 'radius'},
      ],
    });
    expect(
      [for (final t in out['tracks'] as List) (t as Map)['field']],
      ['color', 'castShadows', 'is3D', 'radius'],
    );
  });

  group("a package's renames, whatever the version", () {
    final hooks = MigrationHooks()
      ..renamedTypes.addAll({
        'CollectibleComponent': 'Pickup2DComponent',
        'Pickup2DComponent': 'Pickup2DComponent',
        'CoinComponent': 'CollectibleComponent',
      })
      ..renamedFields['Pickup2DComponent'] = {'value': 'points'};

    test('a current timeline keying an old name takes the newest', () {
      final now = <String, dynamic>{
        'formatVersion': TimelineFormat.current,
        'tracks': [
          {
            'kind': 'property',
            'component': 'CoinComponent',
            'field': 'value',
            'keys': <Object>[],
          },
          {
            'kind': 'property',
            'component': 'CollectibleComponent',
            'field': 'spin',
          },
          {'kind': 'event', 'events': <Object>[]},
        ],
      };
      final before = jsonEncode(now);
      final out = TimelineFormat.migrate(now, hooks: hooks);
      expect(jsonEncode(now), before, reason: 'the input is never changed');
      expect(out['formatVersion'], TimelineFormat.current);
      expect(_keyed(out), [
        'Pickup2DComponent.points',
        'Pickup2DComponent.spin',
      ]);
      // What comes out is a decoded file's, to edit in place.
      ((out['tracks'] as List).first as Map)['component'] = 'X';
    });

    test('a current timeline naming none of them is returned as it is', () {
      final now = <String, dynamic>{
        'formatVersion': TimelineFormat.current,
        'tracks': [
          {
            'kind': 'property',
            'component': 'TransformComponent',
            'field': 'rotation',
          },
        ],
      };
      expect(identical(TimelineFormat.migrate(now, hooks: hooks), now), isTrue);
      expect(identical(TimelineFormat.migrate(now), now), isTrue);
    });

    test('an older timeline takes them after its steps', () {
      final out = TimelineFormat.migrate({
        'formatVersion': 1,
        'tracks': [
          {'kind': 'property', 'component': 'CoinComponent', 'field': 'value'},
        ],
      }, hooks: hooks);
      expect(_keyed(out), ['Pickup2DComponent.points']);
    });

    test('renames that loop are a StateError', () {
      final looping = MigrationHooks()
        ..renamedTypes.addAll({'A': 'B', 'B': 'A'});
      expect(
        () => TimelineFormat.migrate({
          'formatVersion': TimelineFormat.current,
          'tracks': <Object>[],
        }, hooks: looping),
        throwsStateError,
      );
    });
  });
}
