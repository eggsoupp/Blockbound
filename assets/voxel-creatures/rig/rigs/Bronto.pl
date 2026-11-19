# Bronto: long-necked sauropod. Spine in two, a three-part neck to the
# head, pillar legs in two parts, a three-joint tail sweeping to the ground.
use RigKit;
mid(28);
bone('Hips', undef, [ 28, 26, 62 ], [ 28, 30, 72 ], 10, role => 'root: hips');
bone('Chest', 'Hips', [ 28, 28, 52 ], [ 28, 34, 34 ], 11, role => 'spine');
bone('Neck1', 'Chest', [ 28, 42, 24 ], [ 28, 54, 19 ], 4, within => [ undef, [ 42, 56 ], [ 12, 32 ] ], role => 'neck');
bone('Neck2', 'Neck1', [ 28, 55, 18.5 ], [ 28, 70, 16 ], 4, within => [ undef, [ 56, 70 ], [ 10, 26 ] ], role => 'neck');
bone('Head', 'Neck2', [ 28, 71, 16 ], [ 28, 79, 6 ], 5, within => [ undef, [ 71, 84 ], undef ], role => 'head');
bone('Tail1', 'Hips', [ 28, 22, 75 ], [ 28, 18, 82 ], 6, within => [ undef, [ 0, 30 ], [ 74, 82 ] ], role => 'tail');
bone('Tail2', 'Tail1', [ 28, 16, 82.5 ], [ 28, 11, 90 ], 4, within => [ undef, [ 0, 30 ], [ 83, 90 ] ], role => 'tail');
bone('Tail3', 'Tail2', [ 28, 9, 90.5 ], [ 28, 5, 98 ], 3, within => [ undef, [ 0, 30 ], [ 91, 98 ] ], role => 'tail');
sym('LeftFrontUpper', 'Chest', [ 22, 20, 36 ], [ 22, 10, 36 ], 3.5, within => [ [ 18, 26 ], [ 9, 24 ], [ 30, 42 ] ], role => 'shoulder');
sym('LeftFrontLower', 'LeftFrontUpper', [ 22, 9.5, 36.5 ], [ 22, 0, 36.5 ], 3.5, within => [ [ 18, 26 ], [ 0, 9 ], [ 30, 42 ] ], role => 'knee');
sym('LeftBackUpper', 'Hips', [ 22, 19, 62 ], [ 22, 10, 62 ], 3.5, within => [ [ 18, 26 ], [ 9, 24 ], [ 56, 69 ] ], role => 'hip');
sym('LeftBackLower', 'LeftBackUpper', [ 22, 9.5, 62.5 ], [ 22, 0, 63 ], 3.5, within => [ [ 18, 26 ], [ 0, 9 ], [ 56, 69 ] ], role => 'knee');
rig(name => 'Bronto', source => 'Bronto.vox', voxel => 0.09);
