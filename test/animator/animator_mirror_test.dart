// Mirrored clips: a key turned round and back; a state, a blend motion and
// an action that play their clips mirrored — read back as written, a
// mirrored state in a mirrored tree playing the clip as made; and an
// action's copy keeping its mask.
import 'package:just_game_engine_formats/just_game_engine_formats.dart';
import 'package:test/test.dart';

void main() {
  test('a clip key turns round, and back', () {
    expect(ClipRef.mirrorKey('punch'), 'punch~mirror');
    expect(ClipRef.mirrorKey('punch~mirror'), 'punch');
    expect(
      ClipRef.mirrorKey('assets/anims/a.glb#punch'),
      'assets/anims/a.glb#punch~mirror',
    );
    expect(ClipRef.isMirroredKey('punch~mirror'), isTrue);
    expect(ClipRef.parse(ClipRef.mirrorKey('punch')).mirrored, isTrue);
  });

  test('a mirrored state plays its clip mirrored; read back as written', () {
    const state = AnimatorState(name: 'Punch', clip: 'punch', mirror: true);
    expect(state.playedClip, 'punch~mirror');
    expect(state.clips, {'punch'}, reason: 'the clips as named');
    expect(state.playedClips, {'punch~mirror'});
    expect(state.neededVersion, 3);
    expect(state.toJson()['mirror'], isTrue);
    expect(AnimatorState.fromJson(state.toJson()).mirror, isTrue);
    expect(
      const AnimatorState(name: 'a').toJson().containsKey('mirror'),
      isFalse,
    );
    expect(state.copyWith(mirror: false).playedClip, 'punch');
    // A clip named mirrored already, mirrored again, plays as made.
    expect(
      const AnimatorState(
        name: 'b',
        clip: 'kick~mirror',
        mirror: true,
      ).playedClip,
      'kick',
    );
  });

  test('blend motions: mirrored by themselves, and by their state', () {
    const tree = AnimatorBlendTree(
      parameter: 'x',
      motions: [
        AnimatorBlendMotion(clip: 'strafe', threshold: -1, mirror: true),
        AnimatorBlendMotion(clip: 'idle'),
        AnimatorBlendMotion(clip: 'strafe', threshold: 1),
      ],
    );
    final back = AnimatorBlendTree.fromJson(tree.toJson());
    expect(back.motions.first.mirror, isTrue);
    expect(back.motions.last.mirror, isFalse);
    double read(String _) => 0;
    expect(tree.leaves(read, all: true).map((l) => l.clip), [
      'strafe~mirror',
      'idle',
      'strafe',
    ]);
    expect(tree.leaves(read, all: true, mirror: true).map((l) => l.clip), [
      'strafe',
      'idle~mirror',
      'strafe~mirror',
    ]);
    expect(tree.playedClips(), {'strafe~mirror', 'idle', 'strafe'});
    final graph = AnimatorGraph(
      entry: 'Move',
      states: [AnimatorState(name: 'Move', blend: tree, mirror: true)],
    );
    expect(graph.playedClips, {'strafe', 'idle~mirror', 'strafe~mirror'});
    expect(graph.clips, {'strafe', 'idle'});
  });

  test('an action plays mirrored; its copies keep their mask', () {
    const action = AnimatorAction(
      clip: 'punch',
      mirror: true,
      mask: AnimatorMask(asset: 'assets/masks/upper.bonemask.json'),
    );
    expect(action.state.playedClip, 'punch~mirror');
    final back = AnimatorAction.fromJson(action.toJson());
    expect(back.mirror, isTrue);
    final renamed = action.copyWith(name: 'Left punch');
    expect(renamed.mask.asset, 'assets/masks/upper.bonemask.json');
    expect(renamed.mirror, isTrue);
    expect(action.copyWith(mirror: false).state.playedClip, 'punch');
  });
}
