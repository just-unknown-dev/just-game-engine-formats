// Actions (`.animaction.json`): read back as written, what they need
// checked, newer files refused, the state they play as — and slot layers.
import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

const _combo = AnimatorAction(
  clip: 'slash',
  name: 'combo',
  speed: 1.2,
  slot: 'Action',
  atlasPath: 'assets/models/hero.glb',
  tags: ['attack'],
  sections: [
    AnimatorActionSection(name: 'one', to: 0.4, next: 'two'),
    AnimatorActionSection(name: 'two', from: 0.4, to: 0.7),
    AnimatorActionSection(name: 'hold', from: 0.7, loop: true),
  ],
  events: [AnimatorEvent(name: 'whoosh', at: 0.2)],
  windows: [AnimatorWindow(name: 'hit', from: 0.25, to: 0.35)],
);

void main() {
  test('an action reads back as written', () {
    final back = AnimatorAction.parse(_combo.encode());
    expect(back.encode(), _combo.encode());
    expect(back.sectionNamed('two')!.from, 0.4);
    expect(back.sectionNamed('hold')!.loop, isTrue);
    expect(back.title, 'combo');
    expect(const AnimatorAction(clip: 'wave').title, 'wave');
    expect(const AnimatorAction(clip: 'wave').toJson(), {
      'version': 1,
      'clip': 'wave',
      'fadeIn': 0.1,
      'fadeOut': 0.15,
    });
  });

  test('it plays as a state of its clip, once through', () {
    final s = _combo.state;
    expect((s.name, s.clip, s.speed, s.loop), ('combo', 'slash', 1.2, false));
    expect(s.events.single.name, 'whoosh');
    expect(s.windows.single.name, 'hit');
    expect(s.tags, ['attack']);
    expect(AnimatorAction.isAction('a/b.animaction.json'), isTrue);
    expect(AnimatorAction.isAction('a/b.animator.json'), isFalse);
  });

  test('what is wrong with one is said', () {
    expect(_combo.validate(), isEmpty);
    final bad = _combo.copyWith(
      clip: '',
      sections: const [
        AnimatorActionSection(name: 'a', from: 0.5, to: 0.2, next: 'z'),
        AnimatorActionSection(name: 'a'),
      ],
    );
    expect(bad.validate(), [
      'The action plays no clip.',
      'Section "a" runs from 0.5 to 0.2: it needs 0 ≤ from < to ≤ 1.',
      'Two sections are called "a".',
      'Section "a" goes on to "z", which is not a section.',
    ]);
    expect(
      () => AnimatorAction.fromJson({'version': 2, 'clip': 'x'}),
      throwsA(isA<UnsupportedFormatVersionException>()),
    );
  });

  test('a slot layer reads back as one', () {
    const g = AnimatorGraph(
      entry: 'idle',
      states: [AnimatorState(name: 'idle')],
      layers: [AnimatorLayer(name: 'Action', slot: true)],
    );
    final back = AnimatorGraph.parse(g.encode());
    expect(back.layers.single.slot, isTrue);
    expect(back.layers.single.toJson()['slot'], true);
    expect(
      const AnimatorLayer(name: 'Upper').toJson(),
      isNot(contains('slot')),
    );
  });
}
