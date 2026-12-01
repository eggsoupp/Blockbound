# Bearid wizard: bear in a green robe with big fur sleeves, an orb-topped
# staff held level in the right hand, stubby legs under the robe.
use RigKit;
mid(45);
bone('Hips', undef, [ 45, 14, 40 ], [ 45, 20, 40 ], 12, within => [ [ 29, 61 ], [ 5, 24 ], undef ], role => 'root: pelvis');
bone('Chest', 'Hips', [ 45, 22, 40 ], [ 45, 32, 38 ], 12, within => [ [ 28, 62 ], [ 21, 37 ], undef ], role => 'spine');
bone('Head', 'Chest', [ 45, 36, 38 ], [ 45, 45, 34 ], 10, within => [ [ 30, 60 ], [ 36, 58 ], undef ], role => 'neck');
sym('LeftUpperArm', 'Chest', [ 32, 30, 40 ], [ 27, 22, 42 ], 5, within => [ [ 20, 34 ], [ 19, 33 ], undef ], role => 'shoulder');
sym('LeftForearm', 'LeftUpperArm', [ 26, 21, 42 ], [ 24, 13, 38 ], 5, within => [ [ 19, 32 ], [ 9, 21 ], undef ], role => 'elbow');
bone('Staff', 'RightForearm', [ 65, 13.5, 37 ], [ 65, 13.5, 0 ], 2, within => [ [ 60, 71 ], [ 9, 18 ], [ 0, 67 ] ], role => 'weapon', keep_pieces => 1);
sym('LeftLeg', 'Hips', [ 38.5, 12, 40 ], [ 38.5, 5, 40 ], 4.5, within => [ [ 30, 43 ], [ 5, 12 ], [ 20, 50 ] ], role => 'hip');
sym('LeftFoot', 'LeftLeg', [ 38.5, 4.5, 40 ], [ 38.5, 1, 34 ], 4.5, within => [ [ 33, 44 ], [ 0, 4 ], undef ], role => 'ankle');
paint('Staff', [ 60, 71 ], [ 9, 18 ], [ 0, 30 ]);
paint('Staff', [ 60, 71 ], [ 12, 15 ], [ 48, 67 ]);
rig(name => 'BearidWizard', source => 'BearidWizard.vox', voxel => 0.1);
