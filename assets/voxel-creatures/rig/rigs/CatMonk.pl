# Cat monk: robed cat with long sleeves, a bo staff held level in the left
# hand along its body (pointing forward and back).
use RigKit;
mid(33);
bone('Hips', undef, [ 33, 24, 37 ], [ 33, 30, 37 ], 8, within => [ [ 24, 42 ], [ 16, 36 ], [ 28, 46 ] ], role => 'root: pelvis');
bone('Chest', 'Hips', [ 33, 34, 37 ], [ 33, 54, 37 ], 10, within => [ [ 23, 43 ], [ 33, 60 ], [ 28, 46 ] ], role => 'spine');
bone('Head', 'Chest', [ 33, 60, 36 ], [ 33, 66, 34 ], 7, within => [ undef, [ 60, 74 ], undef ], role => 'neck');
sym('LeftUpperArm', 'Chest', [ 24, 55, 37 ], [ 21, 42, 37 ], 3.5, within => [ [ 18, 26 ], [ 38, 59 ], [ 28, 46 ] ], role => 'shoulder');
sym('LeftForearm', 'LeftUpperArm', [ 21, 41, 37 ], [ 20.5, 29, 35 ], 3.5, within => [ [ 18, 26 ], [ 24, 41 ], [ 28, 46 ] ], role => 'elbow');
bone('Staff', 'LeftForearm', [ 20.5, 26.5, 34 ], [ 20.5, 26.5, 0 ], 2, within => [ [ 19, 22 ], [ 25, 28 ], [ 0, 70 ] ], role => 'weapon', keep_pieces => 1);
sym('LeftThigh', 'Hips', [ 26.5, 22, 37 ], [ 26.5, 12, 37 ], 4, within => [ [ 22, 31 ], [ 11, 24 ], [ 28, 46 ] ], role => 'hip');
sym('LeftShin', 'LeftThigh', [ 26, 11.5, 37 ], [ 25.5, 3, 37 ], 4, within => [ [ 22, 31 ], [ 3, 11 ], [ 28, 46 ] ], role => 'knee');
sym('LeftFoot', 'LeftShin', [ 25.5, 3, 36 ], [ 25, 0, 30 ], 4, within => [ [ 21, 31 ], [ 0, 2 ], undef ], role => 'ankle');
bone('Cape1', 'Chest', [ 33, 58, 41 ], [ 33, 34, 43 ], 10, within => [ undef, [ 31, 60 ], [ 40, 46 ] ], role => 'cloak');
bone('Cape2', 'Cape1', [ 33, 31, 43 ], [ 33, 6, 44 ], 10, within => [ undef, [ 4, 30 ], [ 40, 46 ] ], role => 'cloak');
paint('Cape1', undef, [ 31, 60 ], [ 40, 46 ], 108);
paint('Cape2', undef, [ 4, 30 ], [ 40, 46 ], 108);
paint('Cape2', [ 18, 23 ], [ 4, 26 ], undef, 108);
paint('Cape2', [ 43, 48 ], [ 4, 26 ], undef, 108);
paint('Staff', [ 19, 22 ], [ 25, 28 ], [ 0, 30 ]);
paint('Staff', [ 19, 22 ], [ 25, 28 ], [ 39, 70 ]);
rig(name => 'CatMonk', source => 'CatMonk.vox', voxel => 0.065);
