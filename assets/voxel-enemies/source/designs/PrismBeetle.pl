# Prism Beetle: a beetle of the Prismatic Geode whose wing-shell is a dome
# of faceted crystal, with a glowing ridge down the middle, a crystal horn
# and six jointed legs.
use strict; use warnings;
use VoxLib;

model('PrismBeetle', voxel => 0.2, desc => 'Crystal-shelled beetle with a faceted prism dome, a glowing ridge and a crystal horn');

color(shell => 122, 92, 204);
color(shellLight => 192, 152, 255);
color(shellGlow => 232, 202, 255, glow => 1);
color(body => 42, 32, 62);
color(leg => 62, 48, 82);
color(horn => 222, 202, 255, glow => 1);
color(eye => 255, 255, 255, glow => 1);

my $shell = sub {
	my ($x, $y, $z) = @_;
	return 'shellGlow' if $x == 0 && $y > 13;
	return VoxLib::cellnoise($x, $y, $z, 3, 111) < 0.45 ? 'shellLight' : 'shell';
};

# ---- Body: the underside, which the legs hang off.
part('Body', undef, [ 0, 8, 0 ], 'Root: scuttle');
ell(0, 7.5, 2, 6.5, 4.5, 9, 'body');

# ---- Shell: the crystal dome (its own part: it lifts for the roll).
part('Shell', 'Body', [ 0, 10, -5 ], 'Shell: lift');
masked(sub { $_[1] >= 9 }, sub { ell(0, 9, 3, 8, 7, 10.5, $shell) });

# ---- Head: horn, mandibles, white eyes.
part('Head', 'Body', [ 0, 8, -7 ], 'Head: gore');
ell(0, 8, -10.5, 4.2, 3.6, 3.6, 'body');
chain([ [ 0, 10, -12 ], [ 0, 13, -15 ], [ 0, 17, -17 ] ], [ 1.6, 1.1, 0.4 ], 'horn');
both(sub {
	my $s = shift;
	ell($s * 2.6, 9.5, -13, 0.8, 0.8, 0.8, 'eye');
	chain([ [ $s * 2, 6, -13 ], [ $s * 2.5, 5.5, -16 ], [ $s * 1, 5.5, -17.5 ] ], [ 0.7, 0.6, 0.4 ], 'leg');
});

# ---- Six legs, one part each.
mirror(sub {
	for my $k (1 .. 3) {
		my $z = -6 + ($k - 1) * 6;
		part(side("Leg$k"), 'Body', [ $S * 5, 6, $z ], "Leg $k");
		chain([ [ $S * 5, 6, $z ], [ $S * 9, 8, $z + ($k - 2) ], [ $S * 11, 0.5, $z + ($k - 2) * 2 ] ], [ 1, 0.9, 0.7 ], 'leg');
	}
});

finish();
