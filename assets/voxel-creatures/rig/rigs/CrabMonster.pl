# Crab monster: a crab-man on two legs. Upper arms reach forward to big
# claws, each with its own moving finger for the pinch; a shell body, a
# helmed head and a tail curled under behind.
use RigKit;
mid(60);
bone('Hips', undef, [ 60, 26, 38 ], [ 60, 32, 38 ], 12, within => [ [ 35, 85 ], [ 18, 36 ], undef ], role => 'root: pelvis');
bone('Chest', 'Hips', [ 60, 34, 38 ], [ 60, 58, 35 ], 16, within => [ [ 33, 87 ], [ 33, 74 ], [ 5, 60 ] ], role => 'spine');
bone('Head', 'Chest', [ 60, 70, 26 ], [ 60, 78, 25 ], 7, within => [ [ 48, 72 ], [ 70, 84 ], undef ], role => 'neck');
bone('Tail', 'Hips', [ 60, 32, 56 ], [ 60, 26, 68 ], 5, within => [ undef, [ 20, 38 ], [ 53, 72 ] ], role => 'tail');
sym('LeftArm', 'Chest', [ 40, 55, 45 ], [ 37, 48, 34 ], 4, within => [ [ 30, 46 ], [ 40, 58 ], [ 30, 50 ] ], role => 'shoulder');
sym('LeftClaw', 'LeftArm', [ 36, 47, 33 ], [ 30, 47, 5 ], 7, within => [ [ 24, 44 ], [ 38, 56 ], [ 0, 33 ] ], role => 'wrist');
sym('LeftPincer', 'LeftClaw', [ 39, 47, 17 ], [ 39, 47, 7 ], 3, within => [ [ 36, 42 ], [ 38, 56 ], [ 5, 18 ] ], role => 'pincer');
sym('LeftThigh', 'Hips', [ 47, 24, 38 ], [ 47, 14, 38 ], 5, within => [ [ 38, 56 ], [ 13, 26 ], undef ], role => 'hip');
sym('LeftShin', 'LeftThigh', [ 47, 13, 38 ], [ 47, 6, 38 ], 5, within => [ [ 38, 56 ], [ 6, 12 ], undef ], role => 'knee');
sym('LeftFoot', 'LeftShin', [ 47, 6, 38 ], [ 47, 1, 32 ], 5, within => [ [ 36, 58 ], [ 0, 5 ], undef ], role => 'ankle');
rig(name => 'CrabMonster', source => 'CrabMonster.vox', voxel => 0.07);
