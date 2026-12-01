# Goat shaman: robed goat elder on goat legs (knee forward, hock back), a
# long crook held level in the right hand, a beard that swings.
use RigKit;
mid(47.5);
bone('Hips', undef, [ 47.5, 24, 42 ], [ 47.5, 30, 43 ], 9, within => [ [ 34, 62 ], [ 18, 34 ], [ 33, 56 ] ], role => 'root: pelvis');
bone('Chest', 'Hips', [ 47.5, 34, 43 ], [ 47.5, 50, 45 ], 10, within => [ [ 33, 63 ], [ 33, 56 ], [ 35, 56 ] ], role => 'spine');
bone('Head', 'Chest', [ 47.5, 55, 44 ], [ 47.5, 60, 40 ], 7, within => [ undef, [ 54, 69 ], [ 30, 52 ] ], role => 'neck');
bone('Beard', 'Head', [ 47.5, 54, 35 ], [ 47.5, 38, 32 ], 3, within => [ [ 42, 54 ], [ 36, 55 ], [ 29, 37 ] ], role => 'beard');
sym('LeftUpperArm', 'Chest', [ 37, 50, 45 ], [ 33, 38, 44 ], 4, within => [ [ 27, 40 ], [ 34, 53 ], [ 35, 56 ] ], role => 'shoulder');
sym('LeftForearm', 'LeftUpperArm', [ 33, 37, 44 ], [ 30, 27, 42 ], 3.5, within => [ [ 27, 38 ], [ 20, 37 ], [ 33, 56 ] ], role => 'elbow');
bone('Staff', 'RightForearm', [ 61, 26.5, 46 ], [ 61, 26.5, 81 ], 2, within => [ [ 57, 69 ], [ 17, 35 ], [ 0, 81 ] ], role => 'weapon', keep_pieces => 1);
sym('LeftThigh', 'Hips', [ 38.5, 20, 41 ], [ 38.5, 13, 38 ], 3.5, within => [ [ 34, 43 ], [ 12, 21 ], [ 33, 52 ] ], role => 'hip');
sym('LeftShin', 'LeftThigh', [ 38.5, 13, 38 ], [ 38.5, 8, 48 ], 3, within => [ [ 34, 43 ], [ 7, 12 ], [ 33, 52 ] ], role => 'knee');
sym('LeftFoot', 'LeftShin', [ 38.5, 8, 48 ], [ 38.5, 0, 45 ], 3, within => [ [ 33, 44 ], [ 0, 7 ], undef ], role => 'hock');
paint('Staff', [ 57, 69 ], [ 17, 35 ], [ 0, 38 ]);
paint('Staff', [ 57, 69 ], [ 24, 30 ], [ 53, 81 ]);
rig(name => 'GoatShaman', source => 'GoatShaman.vox', voxel => 0.075);
