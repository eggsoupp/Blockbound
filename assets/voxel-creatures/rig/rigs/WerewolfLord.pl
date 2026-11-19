# Werewolf lord: wolf knight on digitigrade legs (knee back), a long sword
# held point-forward in the right hand, a cloak behind in two parts.
use RigKit;
mid(39);
bone('Hips', undef, [ 39, 27, 63 ], [ 39, 33, 63 ], 8, within => [ [ 26, 52 ], [ 22, 40 ], [ 50, 70 ] ], role => 'root: pelvis');
bone('Chest', 'Hips', [ 39, 38, 63 ], [ 39, 58, 63 ], 10, within => [ [ 26, 52 ], [ 37, 66 ], [ 50, 70 ] ], role => 'spine');
bone('Head', 'Chest', [ 39, 63, 62 ], [ 39, 69, 58 ], 7, within => [ undef, [ 63, 75 ], undef ], role => 'neck');
sym('LeftUpperArm', 'Chest', [ 23, 58, 62 ], [ 22, 45, 62 ], 3.5, within => [ [ 16, 27 ], [ 42, 62 ], [ 52, 70 ] ], role => 'shoulder');
sym('LeftForearm', 'LeftUpperArm', [ 22, 44, 62 ], [ 22, 30, 61 ], 3.5, within => [ [ 16, 27 ], [ 26, 44 ], [ 50, 70 ] ], role => 'elbow');
bone('Sword', 'RightForearm', [ 57, 33, 57 ], [ 57, 33, 0 ], 2.5, within => [ [ 50, 62 ], [ 26, 40 ], [ 0, 56 ] ], role => 'weapon', keep_pieces => 1);
bone('Cape1', 'Chest', [ 39, 62, 70 ], [ 39, 42, 72 ], 10, within => [ undef, [ 41, 68 ], [ 69, 74 ] ], role => 'cape');
bone('Cape2', 'Cape1', [ 39, 41, 72 ], [ 39, 16, 72 ], 10, within => [ undef, [ 14, 40 ], [ 69, 74 ] ], role => 'cape');
sym('LeftThigh', 'Hips', [ 32, 25, 59 ], [ 32, 15, 66 ], 4, within => [ [ 26, 37 ], [ 14, 28 ], [ 50, 70 ] ], role => 'hip');
sym('LeftShin', 'LeftThigh', [ 32, 14.5, 66 ], [ 32, 3, 66 ], 4, within => [ [ 26, 37 ], [ 3, 14 ], [ 55, 72 ] ], role => 'knee (back)');
sym('LeftFoot', 'LeftShin', [ 32, 3, 66 ], [ 32, 0, 60 ], 4, within => [ [ 24, 38 ], [ 0, 3 ], undef ], role => 'ankle');
paint('Sword', [ 50, 62 ], [ 26, 40 ], [ 0, 55 ]);
rig(name => 'WerewolfLord', source => 'WerewolfLord.vox', voxel => 0.075);
