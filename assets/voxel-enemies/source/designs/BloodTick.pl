# Blood Tick: a Crimson tick the size of a fox, its bloated red abdomen
# glowing with drunk blood, a hard dark head shield, barbed mouthparts and
# eight hooked legs. Night, Crimson.
use strict; use warnings;
use VoxLib;

model('BloodTick', voxel => 0.2, desc => 'Fox-sized crimson tick with a bloated glowing abdomen, a dark head shield and barbed jaws');

color(blood => 168, 24, 36);
color(bloodGlow => 255, 60, 70, glow => 1);
color(shield => 64, 30, 34);
color(shieldEdge => 110, 46, 48);
color(leg => 82, 36, 38);
color(eye => 255, 200, 90, glow => 1);

part('Body', undef, [ 0, 5, 0 ], 'Root: skitter');
ell(0, 6, 2.5, 5, 4.6, 5.6, sub { VoxLib::cellnoise($_[0], $_[1], $_[2], 2, 441) < 0.2 ? 'bloodGlow' : 'blood' });
masked(sub { $_[1] > 6 }, sub { ell(0, 6.4, -1, 4.4, 3.6, 3.4, sub { $_[1] < 7.5 ? 'shieldEdge' : 'shield' }) });
part('Head', 'Body', [ 0, 5, -4 ], 'Jaws: bite');
ell(0, 5, -5.2, 2.2, 1.8, 1.8, 'shield');
both(sub {
	my $s = shift;
	cap([ $s * 0.8, 4.6, -6.6 ], [ $s * 0.6, 3.6, -8.6 ], 0.6, 0.3, 'shieldEdge');
	rbox($s * 1.4, 6.4, -6.4, $s * 1.4, 6.4, -6.4, 'eye');
});

mirror(sub {
	for my $k (0 .. 3) {
		my $z = -3 + $k * 2;
		part(side("Leg$k"), 'Body', [ $S * 3.4, 4.6, $z ], "Leg $k");
		chain([ [ $S * 3.4, 4.6, $z ], [ $S * 7, 6.4, $z - 1.6 + $k ], [ $S * 8.6, 0.5, $z - 2.6 + $k * 1.6 ] ], [ 0.7, 0.55, 0.35 ], 'leg');
	}
});

finish();
