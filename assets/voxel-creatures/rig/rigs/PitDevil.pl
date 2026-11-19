# Pit devil: horned imp holding a halberd crossways at the waist, the blade
# out to its right. Goat legs (knee back), a two-joint tail. The halberd is
# its own part on the right hand.
use RigKit;
mid(67.5);
bone('Hips', undef, [ 67.5, 24, 22 ], [ 67.5, 22, 22 ], 7, within => [ [ 59, 76 ], [ 17, 30 ], [ 12, 32 ] ], role => 'root: pelvis');
bone('Chest', 'Hips', [ 67.5, 29, 20 ], [ 67.5, 44, 16 ], 9, within => [ [ 57, 78 ], [ 28, 51 ], undef ], role => 'spine');
bone('Head', 'Chest', [ 67.5, 50, 10 ], [ 67.5, 55, 6 ], 6, within => [ [ 55, 80 ], [ 50, 65 ], undef ], role => 'neck');
sym('LeftUpperArm', 'Chest', [ 55, 47, 16 ], [ 52, 33, 16 ], 3.5, within => [ [ 43, 58 ], [ 31, 51 ], undef ], role => 'shoulder');
sym('LeftForearm', 'LeftUpperArm', [ 52, 33, 16 ], [ 48, 16, 13 ], 3.5, within => [ [ 42, 57 ], [ 12, 33 ], undef ], role => 'elbow');
bone('Halberd', 'RightForearm', [ 86, 16, 13 ], [ 18, 16, 13 ], 2, within => [ undef, [ 0, 24 ], [ 8, 16 ] ], role => 'weapon', keep_pieces => 1);
bone('Tail1', 'Hips', [ 67.5, 19, 28 ], [ 67.5, 18, 36 ], 2.5, within => [ [ 62, 73 ], [ 14, 22 ], [ 27, 36 ] ], role => 'tail');
bone('Tail2', 'Tail1', [ 67.5, 18, 36.5 ], [ 67.5, 19, 43 ], 2.5, within => [ [ 62, 73 ], [ 14, 22 ], [ 37, 43 ] ], role => 'tail');
sym('LeftThigh', 'Hips', [ 61, 20, 20 ], [ 61, 14, 26 ], 3, within => [ [ 56, 66 ], [ 12, 22 ], [ 14, 32 ] ], role => 'hip');
sym('LeftShin', 'LeftThigh', [ 61, 13.5, 26 ], [ 61, 6, 18 ], 3, within => [ [ 56, 66 ], [ 5, 13 ], [ 12, 32 ] ], role => 'knee (back)');
sym('LeftFoot', 'LeftShin', [ 60, 5.5, 18 ], [ 60, 1, 14 ], 4, within => [ [ 54, 66 ], [ 0, 5 ], undef ], role => 'ankle');
paint('Halberd', [ 95, 114 ], [ 0, 24 ], undef);
paint('Halberd', [ 18, 42 ], [ 13, 18 ], undef);
rig(name => 'PitDevil', source => 'PitDevil.vox', voxel => 0.085);
