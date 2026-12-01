# Lava golem: hulking stone brute. Hips and chest, a small head sunk
# between the shoulders, long two-part arms to the knees, legs with feet.
use RigKit;
mid(24);
bone('Hips', undef, [ 24, 27, 15 ], [ 24, 32, 15 ], 9, within => [ [ 8, 40 ], [ 16, 34 ], undef ], role => 'root: pelvis');
bone('Chest', 'Hips', [ 24, 34, 15 ], [ 24, 56, 15 ], 11, within => [ [ 8, 41 ], [ 33, 72 ], undef ], role => 'spine');
bone('Head', 'Chest', [ 24, 56, 10 ], [ 24, 63, 4 ], 5, within => [ [ 15, 33 ], [ 53, 69 ], [ 0, 12 ] ], role => 'neck');
sym('LeftUpperArm', 'Chest', [ 5, 66, 15 ], [ 4, 50, 14 ], 4.5, within => [ [ 0, 9 ], [ 47, 72 ], undef ], role => 'shoulder');
sym('LeftForearm', 'LeftUpperArm', [ 4, 47, 14 ], [ 4, 30, 13 ], 4.5, within => [ [ 0, 9 ], [ 24, 47 ], undef ], role => 'elbow');
sym('LeftThigh', 'Hips', [ 14, 24, 15 ], [ 14, 13, 15 ], 5, within => [ [ 7, 21 ], [ 12, 26 ], undef ], role => 'hip');
sym('LeftShin', 'LeftThigh', [ 14, 12.5, 15 ], [ 14, 7, 15 ], 5, within => [ [ 7, 21 ], [ 6, 12 ], undef ], role => 'knee');
sym('LeftFoot', 'LeftShin', [ 14, 6, 15 ], [ 14, 2, 10 ], 5, within => [ [ 7, 21 ], [ 0, 6 ], undef ], role => 'ankle');
rig(name => 'LavaGolem', source => 'LavaGolem.vox', voxel => 0.09);
