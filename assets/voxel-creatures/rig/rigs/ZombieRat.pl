# Zombie rat: hunched on two big hind legs, little front paws held up,
# head thrust forward, three-joint tail.
use RigKit;
mid(46);
bone('Hips', undef, [ 46, 14, 50 ], [ 46, 20, 58 ], 10, role => 'root: haunches');
bone('Chest', 'Hips', [ 46, 20, 44 ], [ 46, 26, 30 ], 10, role => 'spine');
bone('Head', 'Chest', [ 46, 27, 25 ], [ 46, 30, 8 ], 8, within => [ undef, undef, [ 0, 25 ] ], role => 'neck');
sym('LeftPaw', 'Chest', [ 38.5, 13, 26 ], [ 38, 8.5, 21 ], 2, within => [ [ 35, 42 ], [ 7, 14 ], [ 18, 28 ] ], role => 'arm');
sym('LeftThigh', 'Hips', [ 31, 12, 53 ], [ 31, 6, 53 ], 4.5, within => [ [ 26, 37 ], [ 5, 16 ], [ 45, 62 ] ], role => 'hip');
sym('LeftShin', 'LeftThigh', [ 31, 6, 53 ], [ 31, 0, 53 ], 4.5, within => [ [ 26, 37 ], [ 0, 6 ], [ 45, 62 ] ], role => 'knee');
bone('Tail1', 'Hips', [ 46, 18, 60 ], [ 46, 18, 67 ], 3, within => [ undef, [ 12, 24 ], [ 59, 67 ] ], role => 'tail');
bone('Tail2', 'Tail1', [ 46, 18, 67.5 ], [ 46, 18, 74 ], 3, within => [ undef, [ 12, 24 ], [ 68, 74 ] ], role => 'tail');
bone('Tail3', 'Tail2', [ 46, 18, 74.5 ], [ 46, 18, 82 ], 3, within => [ undef, [ 12, 24 ], [ 75, 82 ] ], role => 'tail');
rig(name => 'ZombieRat', source => 'ZombieRat.vox', voxel => 0.055);
