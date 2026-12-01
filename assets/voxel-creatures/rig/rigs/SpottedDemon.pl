# Spotted demon: hunched, horned brute. Long arms hang to the ground with
# clawed hands planted in front; crouched dog-like hind legs behind.
use RigKit;
mid(32);
bone('Hips', undef, [ 31.5, 26, 47 ], [ 31.5, 33, 50 ], 10, within => [ undef, [ 14, 40 ], [ 38, 62 ] ], role => 'root: pelvis');
bone('Chest', 'Hips', [ 31.5, 38, 45 ], [ 31.5, 55, 35 ], 13, within => [ [ 14, 49 ], [ 30, 74 ], [ 18, 58 ] ], role => 'spine');
bone('Head', 'Chest', [ 29, 62, 22 ], [ 29, 68, 10 ], 10, within => [ [ 12, 46 ], [ 57, 82 ], [ 0, 24 ] ], role => 'neck');
bone('LeftUpperArm', 'Chest', [ 11, 56, 32 ], [ 10, 32, 32 ], 5, within => [ [ 4, 17 ], [ 30, 60 ], [ 18, 40 ] ], role => 'shoulder');
bone('LeftForearm', 'LeftUpperArm', [ 10, 31, 32 ], [ 9.5, 6, 28 ], 5, within => [ [ 3, 17 ], [ 4, 31 ], [ 15, 40 ] ], role => 'elbow');
bone('LeftHand', 'LeftForearm', [ 9.5, 5, 28 ], [ 9, 1, 22 ], 5, within => [ [ 0, 18 ], [ 0, 4 ], [ 14, 35 ] ], role => 'wrist');
bone('RightUpperArm', 'Chest', [ 51, 56, 32 ], [ 51, 32, 32 ], 5, within => [ [ 45, 58 ], [ 30, 60 ], [ 18, 40 ] ], role => 'shoulder');
bone('RightForearm', 'RightUpperArm', [ 51, 31, 32 ], [ 51.5, 6, 28 ], 5, within => [ [ 44, 58 ], [ 4, 31 ], [ 15, 40 ] ], role => 'elbow');
bone('RightHand', 'RightForearm', [ 51.5, 5, 28 ], [ 52, 1, 22 ], 5, within => [ [ 43, 62 ], [ 0, 4 ], [ 14, 35 ] ], role => 'wrist');
sym('LeftThigh', 'Hips', [ 22, 24, 45 ], [ 22, 17, 62 ], 5, within => [ [ 16, 28 ], [ 12, 30 ], [ 38, 70 ] ], role => 'hip');
sym('LeftShin', 'LeftThigh', [ 22, 16, 64 ], [ 22, 5, 62 ], 5, within => [ [ 16, 28 ], [ 5, 16 ], [ 50, 70 ] ], role => 'knee');
sym('LeftFoot', 'LeftShin', [ 22, 5, 62 ], [ 22, 1, 58 ], 5, within => [ [ 14, 30 ], [ 0, 4 ], [ 48, 72 ] ], role => 'ankle');
rig(name => 'SpottedDemon', source => 'SpottedDemon.vox', voxel => 0.07);
