# Wormy horror: a long worm-body with a fanged face, carried between four
# arched legs (two each side, one forward, one back). Each leg rises from
# the body to a high knee, bends, and comes down to a point: three parts.
use RigKit;
mid(68.5);
bone('Body', undef, [ 68.5, 30, 25 ], [ 68.5, 42, 25 ], 12, within => [ [ 52, 85 ], undef, undef ], role => 'root: body');
bone('Jaw', 'Body', [ 68.5, 43, 20 ], [ 68.5, 39, 2 ], 4, within => [ [ 59, 78 ], [ 36, 44 ], [ 0, 21 ] ], role => 'jaw');
my %leg = (
	Front => { a => [ 56, 56, 12 ], p => [ 43, 66, 10 ], k => [ 40, 30, 5 ], t => [ 42, 0, 1 ], z => [ 0, 24 ] },
	Back => { a => [ 56, 56, 38 ], p => [ 40, 66, 40 ], k => [ 24, 45, 44 ], t => [ 22, 0, 46 ], z => [ 25, 58 ] },
);
for my $n (qw(Front Back)) {
	my $l = $leg{$n};
	sym("Left${n}Upper", 'Body', $l->{a}, $l->{p}, 4, within => [ [ 17, 56 ], undef, $l->{z} ], role => 'hip');
	sym("Left${n}Mid", "Left${n}Upper", $l->{p}, $l->{k}, 4, within => [ [ 17, 56 ], undef, $l->{z} ], role => 'knee');
	sym("Left${n}Lower", "Left${n}Mid", $l->{k}, $l->{t}, 4, within => [ [ 17, 56 ], undef, $l->{z} ], role => 'ankle');
}
rig(name => 'WormyHorror', source => 'WormyHorror.vox', voxel => 0.07);
