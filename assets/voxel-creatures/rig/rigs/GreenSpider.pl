# Green spider: body and abdomen, eight legs each a raised femur out to the
# knee and a tibia down to the tip (traced from the top and front maps).
use RigKit;
mid(78.5);
bone('Body', undef, [ 78.5, 12, 22 ], [ 78.5, 14, 24 ], 9, within => [ [ 66, 91 ], undef, [ 10, 29 ] ], role => 'root: cephalothorax');
bone('Abdomen', 'Body', [ 78.5, 12, 29 ], [ 78.5, 14, 45 ], 10, within => [ [ 66, 91 ], undef, [ 29, 54 ] ], role => 'abdomen');
my @legs = (
	# attach, knee, tip, z-range
	[ [ 70, 12, 16 ], [ 51, 14, 9 ], [ 40, 0, 5 ], [ 4, 18 ] ],
	[ [ 69, 12, 20.5 ], [ 45, 14, 20.5 ], [ 30, 0, 20.5 ], [ 18, 24 ] ],
	[ [ 67, 12, 27 ], [ 45, 14, 32 ], [ 30, 0, 35.5 ], [ 24, 38 ] ],
	[ [ 66, 12, 31 ], [ 49, 14, 43 ], [ 38, 0, 51 ], [ 29, 54 ] ],
);
my $i = 0;
for my $l (@legs) {
	$i++;
	my ($a, $k, $t, $z) = @$l;
	sym("LeftFemur$i", 'Body', $a, $k, 3, within => [ [ 28, 69 ], undef, $z ], role => 'hip');
	sym("LeftTibia$i", "LeftFemur$i", $k, $t, 2.5, within => [ [ 28, 69 ], undef, $z ], role => 'knee');
}
rig(name => 'GreenSpider', source => 'GreenSpider.vox', voxel => 0.075);
