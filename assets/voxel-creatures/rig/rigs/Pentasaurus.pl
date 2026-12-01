# Pentasaurus: a horned, frilled dinosaur on four pillar legs. Spine in two,
# heavy head on the chest, a jaw, a three-joint tail that trails low.
use RigKit;
mid(21);
bone('Hips', undef, [ 21, 18, 62 ], [ 21, 25, 52 ], 11, role => 'root: hips');
bone('Chest', 'Hips', [ 21, 22, 48 ], [ 21, 27, 38 ], 11, role => 'spine');
bone('Head', 'Chest', [ 21, 27, 33 ], [ 21, 32, 12 ], 10, within => [ undef, [ 18, 53 ], [ 0, 34 ] ], role => 'neck');
sym('LeftFrontThigh', 'Chest', [ 7, 15, 38 ], [ 7, 8, 38 ], 4.5, within => [ [ 0, 13 ], [ 7, 20 ], [ 30, 46 ] ], role => 'shoulder');
sym('LeftFrontShin', 'LeftFrontThigh', [ 7, 7.5, 38 ], [ 7, 0, 38 ], 4.5, within => [ [ 0, 13 ], [ 0, 7 ], [ 30, 46 ] ], role => 'elbow');
sym('LeftBackThigh', 'Hips', [ 7, 15, 64 ], [ 7, 8, 64 ], 4.5, within => [ [ 0, 13 ], [ 7, 20 ], [ 56, 72 ] ], role => 'hip');
sym('LeftBackShin', 'LeftBackThigh', [ 7, 7.5, 64 ], [ 7, 0, 64 ], 4.5, within => [ [ 0, 13 ], [ 0, 7 ], [ 56, 72 ] ], role => 'knee');
bone('Tail1', 'Hips', [ 21, 17, 70 ], [ 21, 14, 78 ], 6, within => [ undef, undef, [ 69, 78 ] ], role => 'tail');
bone('Tail2', 'Tail1', [ 21, 13, 78.5 ], [ 21, 9, 88 ], 4, within => [ undef, undef, [ 79, 88 ] ], role => 'tail');
bone('Tail3', 'Tail2', [ 21, 8, 88.5 ], [ 21, 3, 99 ], 3, within => [ undef, undef, [ 89, 99 ] ], role => 'tail');
rig(name => 'Pentasaurus', source => 'Pentasaurus.vox', voxel => 0.07);
