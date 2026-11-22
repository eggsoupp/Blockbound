# Sand Scorpion: a sand-coloured desert scorpion as long as a dog, with
# heavy pincers, eight legs and a segmented tail arched over its back,
# ending in a glowing venom sting.
use strict; use warnings;
use VoxLib;

model('SandScorpion', voxel => 0.2, desc => 'Dog-length sand scorpion with heavy pincers and an arched tail ending in a glowing sting');

color(shell => 206, 160, 92);
color(shellDark => 158, 116, 62);
color(belly => 232, 204, 150);
color(sting => 120, 230, 80, glow => 1);
color(eye => 20, 14, 10);

my $shell = sub {
	my ($x, $y, $z) = @_;
	return 'belly' if $y < 3;
	return int($z + 40) % 3 == 0 ? 'shellDark' : 'shell';
};

part('Body', undef, [ 0, 4, 0 ], 'Root: scuttle');
ell(0, 4, 0, 4, 2.4, 6, $shell);
both(sub { my $s = shift; rbox($s * 1, 6, -5, $s * 1, 6, -5, 'eye'); rbox($s * 2, 5.6, -5.4, $s * 2, 5.6, -5.4, 'eye') });

part('Tail1', 'Body', [ 0, 5, 5 ], 'Tail base');
chain([ [ 0, 5, 5 ], [ 0, 8, 9 ], [ 0, 12, 11 ] ], [ 1.8, 1.6, 1.5 ], $shell);
part('Tail2', 'Tail1', [ 0, 12, 11 ], 'Tail top');
chain([ [ 0, 12, 11 ], [ 0, 15.5, 9 ], [ 0, 16, 5 ] ], [ 1.5, 1.3, 1.2 ], $shell);
part('Sting', 'Tail2', [ 0, 16, 5 ], 'Sting: strike');
ell(0, 15.5, 3.8, 1.4, 1.4, 1.6, 'shellDark');
cap([ 0, 15, 2.6 ], [ 0, 13, 1.4 ], 0.7, 0.3, 'sting');

mirror(sub {
	part(side('Arm'), 'Body', [ $S * 2.6, 4, -5 ], 'Pincer arm');
	chain([ [ $S * 2.6, 4, -5 ], [ $S * 5, 4.5, -7 ], [ $S * 4.6, 4.5, -10 ] ], [ 1, 1, 1.1 ], $shell);
	part(side('Claw'), side('Arm'), [ $S * 4.6, 4.5, -10 ], 'Pincer: snap');
	ell($S * 4.4, 4.5, -11.5, 1.8, 1.4, 2, $shell);
	cap([ $S * 3.6, 4.6, -13 ], [ $S * 3.2, 4.6, -15 ], 0.7, 0.4, 'shellDark');
	cap([ $S * 5.2, 4.6, -13 ], [ $S * 4.6, 4.6, -15.4 ], 0.8, 0.4, 'shellDark');
	for my $k (0 .. 3) {
		my $z = -3 + $k * 2;
		part(side("Leg$k"), 'Body', [ $S * 3, 3.5, $z ], "Leg $k");
		chain([ [ $S * 3, 3.5, $z ], [ $S * 6, 5, $z + ($k - 1.5) ], [ $S * 7.4, 0.5, $z + ($k - 1.5) * 1.6 ] ], [ 0.6, 0.5, 0.4 ], 'shellDark');
	}
});

finish();
