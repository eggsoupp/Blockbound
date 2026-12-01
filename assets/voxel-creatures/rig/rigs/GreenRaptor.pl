# Green raptor: a small two-legged hunter with a long tail, tiny arms and a
# snapping jaw. The source faces +Z, so `turn` spins it round; in these raw
# coordinates its left side is the high-X one.
use RigKit;
mid(42.5);
bone('Hips', undef, [ 42.5, 24, 56 ], [ 42.5, 27, 50 ], 7, within => [ undef, [ 15, 33 ], [ 44, 66 ] ], role => 'root: hips');
bone('Chest', 'Hips', [ 42.5, 26, 66 ], [ 42.5, 28, 76 ], 7, within => [ undef, [ 14, 34 ], [ 64, 80 ] ], role => 'spine');
bone('Head', 'Chest', [ 42.5, 32, 78 ], [ 42.5, 39, 90 ], 6, within => [ undef, [ 30, 43 ], [ 74, 96 ] ], role => 'neck');
bone('Jaw', 'Head', [ 42.5, 35, 81 ], [ 42.5, 34, 94 ], 2, within => [ undef, [ 32, 37 ], [ 80, 96 ] ], role => 'jaw');
bone('Tail1', 'Hips', [ 42.5, 27, 45 ], [ 42.5, 28, 30 ], 5, within => [ undef, undef, [ 30, 46 ] ], role => 'tail');
bone('Tail2', 'Tail1', [ 42.5, 28, 29.5 ], [ 42.5, 27, 15 ], 4, within => [ undef, undef, [ 15, 29 ] ], role => 'tail');
bone('Tail3', 'Tail2', [ 42.5, 26, 14.5 ], [ 42.5, 24, 0 ], 3, within => [ undef, undef, [ 0, 14 ] ], role => 'tail');
sym('LeftArm', 'Chest', [ 47, 21, 74 ], [ 47, 13, 77 ], 2, within => [ [ 44, 52 ], [ 11, 22 ], [ 70, 80 ] ], role => 'arm');
sym('LeftThigh', 'Hips', [ 48.5, 22, 57 ], [ 48.5, 14, 56 ], 4, within => [ [ 44, 52 ], [ 12, 26 ], [ 47, 66 ] ], role => 'hip');
sym('LeftShin', 'LeftThigh', [ 48.5, 13.5, 56 ], [ 48.5, 5, 57 ], 3, within => [ [ 44, 52 ], [ 5, 13 ], [ 47, 66 ] ], role => 'knee');
sym('LeftFoot', 'LeftShin', [ 48.5, 4.5, 57 ], [ 48.5, 0, 60 ], 3, within => [ [ 43, 53 ], [ 0, 4 ], [ 47, 68 ] ], role => 'ankle');
paint('Jaw', undef, [ 33, 37 ], [ 84, 96 ]);
rig(name => 'GreenRaptor', source => 'GreenRaptor.vox', voxel => 0.06, turn => 1);
