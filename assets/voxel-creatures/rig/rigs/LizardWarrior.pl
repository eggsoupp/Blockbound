# Lizard warrior: arms held out to the sides; the right forearm raised with
# a scimitar arcing over, the left forearm forward holding a spear across
# the front. Long snout with a jaw, a three-part tail.
use RigKit;
mid(50.5);
bone('Hips', undef, [ 50.5, 30, 35 ], [ 50.5, 25, 37 ], 9, within => [ [ 39, 62 ], [ 12, 34 ], [ 26, 46 ] ], role => 'root: pelvis');
bone('Chest', 'Hips', [ 50.5, 34, 33 ], [ 50.5, 46, 30 ], 9, within => [ [ 42, 60 ], [ 32, 52 ], [ 18, 42 ] ], role => 'spine');
bone('Head', 'Chest', [ 50.5, 52, 24 ], [ 50.5, 56, 6 ], 6, within => [ [ 44, 58 ], [ 50, 64 ], [ 0, 32 ] ], role => 'neck');
bone('Jaw', 'Head', [ 50.5, 53, 22 ], [ 50.5, 51, 6 ], 3, within => [ [ 45, 57 ], [ 49, 54 ], [ 3, 25 ] ], role => 'jaw');
bone('LeftUpperArm', 'Chest', [ 43, 47, 28 ], [ 31, 46, 27 ], 3, within => [ [ 27, 44 ], [ 42, 50 ], [ 22, 32 ] ], role => 'shoulder');
bone('LeftForearm', 'LeftUpperArm', [ 29.5, 46, 27 ], [ 29.5, 44, 10 ], 3, within => [ [ 26, 34 ], [ 36, 50 ], [ 6, 26 ] ], role => 'elbow');
bone('Spear', 'LeftForearm', [ 30, 41, 10 ], [ 59, 41, 10 ], 3, within => [ [ 30, 62 ], [ 28, 50 ], [ 0, 13 ] ], role => 'weapon', keep_pieces => 1);
bone('RightUpperArm', 'Chest', [ 58, 47, 28 ], [ 70, 46, 28 ], 3, within => [ [ 57, 75 ], [ 40, 50 ], [ 22, 32 ] ], role => 'shoulder');
bone('RightForearm', 'RightUpperArm', [ 72.5, 46, 28 ], [ 72.5, 62, 28 ], 3, within => [ [ 68, 75 ], [ 36, 65 ], [ 20, 34 ] ], role => 'elbow');
bone('Scimitar', 'RightForearm', [ 72.5, 62, 27 ], [ 72, 66, 8 ], 6, within => [ [ 66, 75 ], [ 50, 72 ], [ 0, 26 ] ], role => 'weapon', keep_pieces => 1);
bone('Tail1', 'Hips', [ 50.5, 29, 43 ], [ 50.5, 28, 60 ], 6, within => [ undef, undef, [ 43, 61 ] ], role => 'tail');
bone('Tail2', 'Tail1', [ 50.5, 28, 61.5 ], [ 50.5, 25, 80 ], 5, within => [ undef, undef, [ 62, 80 ] ], role => 'tail');
bone('Tail3', 'Tail2', [ 50.5, 24, 80.5 ], [ 50.5, 21, 98 ], 4, within => [ undef, undef, [ 81, 98 ] ], role => 'tail');
sym('LeftThigh', 'Hips', [ 38.5, 20, 36 ], [ 38.5, 12, 36 ], 3, within => [ [ 34, 43 ], [ 10, 24 ], [ 28, 45 ] ], role => 'hip');
sym('LeftShin', 'LeftThigh', [ 38.5, 11.5, 36 ], [ 38.5, 4, 36 ], 3, within => [ [ 34, 43 ], [ 4, 11 ], [ 28, 45 ] ], role => 'knee');
sym('LeftFoot', 'LeftShin', [ 38.5, 4, 36 ], [ 38.5, 1, 30 ], 3.5, within => [ [ 33, 44 ], [ 0, 3 ], undef ], role => 'ankle');
paint('Jaw', [ 45, 57 ], [ 50, 53 ], [ 3, 24 ]);
rig(name => 'LizardWarrior', source => 'LizardWarrior.vox', voxel => 0.065);
