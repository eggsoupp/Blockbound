# Lemurian warrior: ring-tailed lemur with a sword held point-up in the
# right hand and a dagger in the left; the long striped tail curls up
# behind in three parts.
use RigKit;
mid(11.5);
bone('Hips', undef, [ 11.5, 22, 15 ], [ 11.5, 26, 15 ], 6, within => [ [ 3, 20 ], [ 16, 29 ], [ 6, 22 ] ], role => 'root: pelvis');
bone('Chest', 'Hips', [ 11.5, 28, 14 ], [ 11.5, 45, 14 ], 7, within => [ [ 5, 18 ], [ 27, 52 ], [ 6, 22 ] ], role => 'spine');
bone('Head', 'Chest', [ 11.5, 50, 13 ], [ 11.5, 58, 11 ], 7, within => [ undef, [ 50, 69 ], [ 2, 22 ] ], role => 'neck');
sym('LeftUpperArm', 'Chest', [ 5, 47, 14 ], [ 3, 38, 14 ], 3, within => [ [ 0, 7 ], [ 36, 50 ], [ 6, 22 ] ], role => 'shoulder');
sym('LeftForearm', 'LeftUpperArm', [ 3, 37, 14 ], [ 2, 27, 12 ], 3, within => [ [ 0, 7 ], [ 24, 37 ], [ 4, 22 ] ], role => 'elbow');
bone('Dagger', 'LeftForearm', [ 2, 25, 8 ], [ 2, 15, 4 ], 3, within => [ [ 0, 6 ], [ 13, 24 ], [ 0, 10 ] ], role => 'weapon', keep_pieces => 1);
bone('Sword', 'RightForearm', [ 20, 30, 5 ], [ 20, 58, 5 ], 3, within => [ [ 17, 23 ], [ 26, 60 ], [ 0, 9 ] ], role => 'weapon', keep_pieces => 1);
bone('Tail1', 'Hips', [ 11.5, 22, 22 ], [ 11.5, 30, 32 ], 4, within => [ [ 3, 20 ], [ 19, 34 ], [ 21, 38 ] ], role => 'tail');
bone('Tail2', 'Tail1', [ 11.5, 35, 33 ], [ 11.5, 50, 33 ], 4, within => [ [ 3, 20 ], [ 35, 50 ], [ 21, 38 ] ], role => 'tail');
bone('Tail3', 'Tail2', [ 11.5, 51, 32 ], [ 11.5, 68, 30 ], 4, within => [ [ 3, 20 ], [ 51, 69 ], [ 21, 38 ] ], role => 'tail');
sym('LeftThigh', 'Hips', [ 6, 17, 13 ], [ 6, 10, 13 ], 3, within => [ [ 2, 10 ], [ 8, 18 ], [ 6, 19 ] ], role => 'hip');
sym('LeftShin', 'LeftThigh', [ 6, 8, 13 ], [ 6, 3, 13 ], 3, within => [ [ 2, 10 ], [ 3, 7 ], [ 6, 19 ] ], role => 'knee');
sym('LeftFoot', 'LeftShin', [ 6, 3, 13 ], [ 5, 1, 7 ], 3, within => [ [ 0, 11 ], [ 0, 2 ], undef ], role => 'ankle');
rig(name => 'LemurianWarrior', source => 'LemurianWarrior.vox', voxel => 0.07);
