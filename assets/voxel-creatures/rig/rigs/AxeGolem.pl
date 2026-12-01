# Axe golem: jointed wooden golem whose head is a double axe head; arms
# held out level, each hand gripping a tall double axe upright.
use RigKit;
mid(52);
bone('Hips', undef, [ 52, 31, 14 ], [ 52, 34, 14 ], 6, within => [ [ 40, 64 ], [ 24, 37 ], undef ], role => 'root: pelvis');
bone('Chest', 'Hips', [ 52, 38, 14 ], [ 52, 55, 14 ], 8, within => [ [ 44, 60 ], [ 37, 61 ], undef ], role => 'spine');
bone('Head', 'Chest', [ 52, 62, 14 ], [ 52, 72, 14 ], 5, within => [ [ 45, 59 ], [ 61, 83 ], undef ], role => 'neck');
sym('LeftUpperArm', 'Chest', [ 45, 54, 14 ], [ 36, 54, 14 ], 4, within => [ [ 33, 45 ], [ 46, 66 ], undef ], role => 'shoulder');
sym('LeftForearm', 'LeftUpperArm', [ 35, 54, 14 ], [ 24, 54, 14 ], 4, within => [ [ 23, 34 ], [ 49, 57 ], undef ], role => 'elbow');
sym('LeftAxe', 'LeftForearm', [ 20, 54, 14 ], [ 20, 83, 14 ], 4, within => [ [ 16, 23 ], undef, undef ], role => 'weapon', keep_pieces => 1);
psym('LeftAxe', [ 16, 23 ], [ 20, 83 ], undef);
sym('LeftThigh', 'Hips', [ 44.5, 28, 14 ], [ 44.5, 20, 14 ], 3.5, within => [ [ 40, 49 ], [ 19, 30 ], undef ], role => 'hip');
sym('LeftShin', 'LeftThigh', [ 44.5, 19, 14 ], [ 44.5, 5, 14 ], 3.5, within => [ [ 40, 49 ], [ 5, 18 ], undef ], role => 'knee');
sym('LeftFoot', 'LeftShin', [ 44.5, 4, 14 ], [ 44.5, 0, 10 ], 3.5, within => [ [ 39, 50 ], [ 0, 4 ], undef ], role => 'ankle');
rig(name => 'AxeGolem', source => 'AxeGolem.vox', voxel => 0.07);
