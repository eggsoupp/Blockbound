# Rabbic cleric: round rabbit priest with great floppy ears (each its own
# part, for the bounce), a crook held level in the right hand and a little
# censer in the left.
use RigKit;
mid(50.5);
bone('Hips', undef, [ 50.5, 18, 40 ], [ 50.5, 24, 40 ], 10, within => [ [ 36, 66 ], [ 12, 26 ], undef ], role => 'root: pelvis');
bone('Chest', 'Hips', [ 50.5, 26, 40 ], [ 50.5, 38, 38 ], 12, within => [ [ 34, 67 ], [ 25, 44 ], undef ], role => 'spine');
bone('Head', 'Chest', [ 50.5, 43, 38 ], [ 50.5, 52, 36 ], 9, within => [ [ 39, 62 ], [ 43, 63 ], undef ], role => 'neck');
sym('LeftEar', 'Head', [ 44, 61, 38 ], [ 24, 63, 38 ], 5, within => [ [ 18, 45 ], [ 58, 68 ], undef ], role => 'ear');
sym('LeftUpperArm', 'Chest', [ 38, 40, 40 ], [ 33, 31, 40 ], 4, within => [ [ 27, 40 ], [ 28, 43 ], undef ], role => 'shoulder');
sym('LeftForearm', 'LeftUpperArm', [ 33, 30, 40 ], [ 31, 19, 38 ], 4, within => [ [ 27, 38 ], [ 14, 30 ], undef ], role => 'elbow');
bone('Staff', 'RightForearm', [ 69.5, 18.5, 40 ], [ 69.5, 18.5, 66 ], 2, within => [ [ 66, 74 ], [ 10, 27 ], [ 0, 66 ] ], role => 'weapon', keep_pieces => 1);
sym('LeftThigh', 'Hips', [ 41.5, 15, 42 ], [ 41.5, 8, 44 ], 4, within => [ [ 37, 47 ], [ 7, 16 ], [ 30, 56 ] ], role => 'hip');
sym('LeftShin', 'LeftThigh', [ 41.5, 7.5, 44 ], [ 41.5, 4, 44 ], 4, within => [ [ 37, 47 ], [ 4, 6 ], [ 30, 56 ] ], role => 'knee');
sym('LeftFoot', 'LeftShin', [ 41.5, 4, 44 ], [ 41.5, 1, 36 ], 4, within => [ [ 36, 48 ], [ 0, 3 ], undef ], role => 'ankle');
paint('Staff', [ 66, 74 ], [ 10, 27 ], [ 0, 30 ]);
paint('Staff', [ 66, 74 ], [ 17, 20 ], [ 48, 66 ]);
rig(name => 'RabbicCleric', source => 'RabbicCleric.vox', voxel => 0.08);
