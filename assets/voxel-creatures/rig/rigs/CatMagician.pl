# Cat magician: black cat in a long coat and top hat, a star-tipped wand
# held level in the right hand, tail curled up behind. The hat is its own
# part so it can lag and bounce.
use RigKit;
mid(34.5);
bone('Hips', undef, [ 34.5, 20, 36 ], [ 34.5, 26, 36 ], 8, within => [ [ 24, 46 ], [ 14, 30 ], [ 26, 46 ] ], role => 'root: pelvis');
bone('Chest', 'Hips', [ 34.5, 28, 36 ], [ 34.5, 44, 37 ], 9, within => [ [ 24, 46 ], [ 27, 48 ], [ 26, 46 ] ], role => 'spine');
bone('Head', 'Chest', [ 34.5, 48, 38 ], [ 34.5, 56, 38 ], 8, within => [ undef, [ 48, 62 ], undef ], role => 'neck');
bone('Hat', 'Head', [ 34.5, 62, 38 ], [ 34.5, 72, 40 ], 8, within => [ undef, [ 62, 77 ], undef ], role => 'hat');
sym('LeftUpperArm', 'Chest', [ 25, 43, 36 ], [ 21.5, 32, 36 ], 3.5, within => [ [ 18, 27 ], [ 30, 46 ], [ 26, 46 ] ], role => 'shoulder');
sym('LeftForearm', 'LeftUpperArm', [ 21.5, 31, 36 ], [ 21.5, 19, 36 ], 3.5, within => [ [ 18, 27 ], [ 16, 31 ], [ 26, 46 ] ], role => 'elbow');
bone('Wand', 'RightForearm', [ 47.5, 20, 36 ], [ 47.5, 20, 2 ], 2, within => [ [ 43, 52 ], [ 16, 25 ], [ 0, 56 ] ], role => 'wand', keep_pieces => 1);
bone('Tail1', 'Hips', [ 34.5, 24, 45 ], [ 34.5, 27, 52 ], 3, within => [ [ 28, 41 ], [ 22, 32 ], [ 44, 56 ] ], role => 'tail');
bone('Tail2', 'Tail1', [ 34.5, 28, 52 ], [ 34.5, 42, 53 ], 3, within => [ [ 28, 41 ], [ 33, 43 ], [ 46, 56 ] ], role => 'tail');
sym('LeftThigh', 'Hips', [ 28.5, 16, 37 ], [ 28.5, 9, 37 ], 4, within => [ [ 24, 33 ], [ 8, 16 ], [ 28, 46 ] ], role => 'hip');
sym('LeftShin', 'LeftThigh', [ 28.5, 8.5, 37 ], [ 28.5, 2, 37 ], 4, within => [ [ 24, 33 ], [ 2, 8 ], [ 28, 46 ] ], role => 'knee');
sym('LeftFoot', 'LeftShin', [ 28.5, 2, 37 ], [ 28.5, 0, 31 ], 4, within => [ [ 23, 34 ], [ 0, 1 ], undef ], role => 'ankle');
paint('Wand', [ 43, 52 ], [ 16, 25 ], [ 0, 30 ]);
paint('Wand', [ 43, 52 ], [ 19, 22 ], [ 42, 56 ]);
rig(name => 'CatMagician', source => 'CatMagician.vox', voxel => 0.06);
