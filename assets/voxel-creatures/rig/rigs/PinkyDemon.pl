# Pinky demon: a hulking head-body with a fanged mouth, gorilla arms to the
# ground and short thick legs. The lower jaw is its own part.
use RigKit;
mid(72.5);
bone('Hips', undef, [ 72.5, 22, 40 ], [ 72.5, 26, 44 ], 14, within => [ [ 48, 97 ], [ 14, 30 ], undef ], role => 'root: pelvis');
bone('Body', 'Hips', [ 72.5, 30, 38 ], [ 72.5, 60, 30 ], 22, within => [ [ 48, 97 ], [ 26, 88 ], undef ], role => 'spine: head-body');
bone('Jaw', 'Body', [ 72.5, 37, 18 ], [ 72.5, 30, 6 ], 7, within => [ [ 56, 89 ], [ 24, 37 ], [ 0, 20 ] ], role => 'jaw');
sym('LeftUpperArm', 'Body', [ 45, 70, 32 ], [ 40, 48, 22 ], 9, within => [ [ 28, 54 ], [ 45, 82 ], undef ], role => 'shoulder');
sym('LeftForearm', 'LeftUpperArm', [ 40, 47, 22 ], [ 37, 20, 12 ], 8, within => [ [ 28, 52 ], [ 13, 46 ], undef ], role => 'elbow');
sym('LeftThigh', 'Hips', [ 56, 20, 45 ], [ 56, 10, 47 ], 8, within => [ [ 46, 68 ], [ 8, 24 ], [ 28, 62 ] ], role => 'hip');
sym('LeftShin', 'LeftThigh', [ 56, 9.5, 47 ], [ 56, 0, 45 ], 8, within => [ [ 44, 70 ], [ 0, 9 ], undef ], role => 'knee');
rig(name => 'PinkyDemon', source => 'PinkyDemon.vox', voxel => 0.07);
