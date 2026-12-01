# Wingless bat mutant: pot-bellied bat brute with huge ears (each its own
# part), clawed arms, crouched legs.
use RigKit;
mid(51.5);
bone('Hips', undef, [ 51.5, 22, 22 ], [ 51.5, 28, 24 ], 9, within => [ [ 38, 65 ], [ 14, 32 ], undef ], role => 'root: pelvis');
bone('Chest', 'Hips', [ 51.5, 30, 18 ], [ 51.5, 42, 15 ], 11, within => [ [ 40, 63 ], [ 28, 47 ], undef ], role => 'spine');
bone('Head', 'Chest', [ 51.5, 46, 12 ], [ 51.5, 53, 8 ], 9, within => [ undef, [ 45, 70 ], undef ], role => 'neck');
sym('LeftEar', 'Head', [ 41, 60, 14 ], [ 39, 68, 14 ], 3.5, within => [ [ 36, 46 ], [ 59, 70 ], undef ], role => 'ear');
sym('LeftUpperArm', 'Chest', [ 40, 43, 18 ], [ 36, 35, 18 ], 4, within => [ [ 32, 42 ], [ 33, 46 ], undef ], role => 'shoulder');
sym('LeftForearm', 'LeftUpperArm', [ 36, 34, 18 ], [ 34, 20, 16 ], 4, within => [ [ 31, 41 ], [ 16, 34 ], undef ], role => 'elbow');
sym('LeftThigh', 'Hips', [ 43, 22, 25 ], [ 43, 14, 28 ], 4.5, within => [ [ 38, 48 ], [ 13, 30 ], [ 16, 34 ] ], role => 'hip');
sym('LeftShin', 'LeftThigh', [ 43, 13.5, 28 ], [ 43, 3, 29 ], 4, within => [ [ 38, 48 ], [ 3, 13 ], [ 16, 34 ] ], role => 'knee');
sym('LeftFoot', 'LeftShin', [ 43, 3, 28 ], [ 43, 0, 24 ], 4, within => [ [ 36, 48 ], [ 0, 2 ], undef ], role => 'ankle');
rig(name => 'BatMutant', source => 'BatMutant.vox', voxel => 0.06);
