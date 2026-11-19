# Handless norg: a great tusked mouth on two thin legs, with a tail. The
# head (upper jaw, tusks, eyes) and the lower jaw are separate parts, so it
# can gape and chomp.
use RigKit;
mid(38);
bone('Body', undef, [ 38, 22, 45 ], [ 38, 30, 55 ], 14, within => [ undef, [ 16, 43 ], [ 22, 70 ] ], role => 'root: body');
bone('Head', 'Body', [ 38, 25, 30 ], [ 38, 32, 12 ], 12, within => [ undef, [ 23, 43 ], [ 0, 32 ] ], role => 'upper jaw');
bone('Jaw', 'Body', [ 38, 24, 31 ], [ 38, 16, 12 ], 8, within => [ undef, [ 9, 24 ], [ 4, 34 ] ], role => 'lower jaw');
bone('Tail1', 'Body', [ 38, 18, 64 ], [ 38, 15, 74 ], 5, within => [ undef, [ 8, 22 ], [ 62, 74 ] ], role => 'tail');
bone('Tail2', 'Tail1', [ 38, 14, 74.5 ], [ 38, 12, 84 ], 4, within => [ undef, [ 8, 22 ], [ 75, 84 ] ], role => 'tail');
sym('LeftThigh', 'Body', [ 22.5, 18, 41 ], [ 22.5, 9, 41 ], 3, within => [ [ 19, 28 ], [ 9, 19 ], [ 35, 48 ] ], role => 'hip');
sym('LeftShin', 'LeftThigh', [ 22.5, 9, 41 ], [ 22.5, 1, 41 ], 3, within => [ [ 19, 27 ], [ 0, 8 ], [ 35, 48 ] ], role => 'knee');
rig(name => 'HandlessNorg', source => 'HandlessNorg.vox', voxel => 0.08);
