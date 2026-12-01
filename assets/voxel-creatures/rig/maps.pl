#!/usr/bin/perl
# ASCII maps of a creature for placing joints: front (X across, Y up, nearest
# voxel to the front), right side (Z across, front on the LEFT, Y up), top
# (X across, Z down the page, front at the TOP). One letter per colour,
# legend below. Coordinates are the raw voxel ones the rig specs use.
#   perl maps.pl <Name> [front|side|top] [x0-x1] [y0-y1] [z0-z1]
# A range clips the view (and what it looks through), so a slice shows an
# arm without the body in front of it.
use strict;
use warnings;
use FindBin;
use lib $FindBin::Bin;
use VoxRead;

my ($name, @args) = @ARGV;
my $spec = do "$FindBin::Bin/rigs/$name.pl";
my $file = $spec ? $spec->{source} : "$FindBin::Bin/../vox/$name.vox";
$file = "$FindBin::Bin/../vox/$file" unless $file =~ m{/};
my $v = VoxRead::load($file, $spec ? $spec->{factor} : 1);
my @want = grep { /^(front|side|top)$/ } @args;
@want = qw(front side top) unless @want;
my @range = ([ -1e9, 1e9 ]) x 3;
my $ri = 0;
for (grep { /^\d+-\d+$/ } @args) { my ($a, $b) = split /-/; $range[ $ri++ ] = [ $a, $b ] }
my @vox = grep { my $v = $_; !grep { $v->[$_] < $range[$_][0] || $v->[$_] > $range[$_][1] } 0 .. 2 } @{ $v->{vox} };

my %freq; $freq{ $_->[3] }++ for @vox;
my @chars = split //, 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
my %ch; my $i = 0;
$ch{$_} = $chars[ $i++ % @chars ] for sort { $freq{$b} <=> $freq{$a} } keys %freq;

my ($lo, $hi) = ([ 1e9, 1e9, 1e9 ], [ -1e9, -1e9, -1e9 ]);
for my $p (@vox) { for (0 .. 2) { $lo->[$_] = $p->[$_] if $p->[$_] < $lo->[$_]; $hi->[$_] = $p->[$_] if $p->[$_] > $hi->[$_] } }
printf "%s dims %s  bounds X %d-%d Y %d-%d Z %d-%d\n", $name, join('x', @{ $v->{dims} }), map { ($lo->[$_], $hi->[$_]) } 0 .. 2;

# view: across axis, up axis, depth axis, nearest = min or max depth
sub view {
	my ($title, $ax, $ay, $ad, $near, $flipY) = @_;
	my %best;
	for my $p (@vox) {
		my $k = "$p->[$ax],$p->[$ay]";
		my $d = $p->[$ad] * ($near eq 'min' ? 1 : -1);
		$best{$k} = [ $d, $p->[3] ] if !$best{$k} || $d < $best{$k}[0];
	}
	print "\n== $title\n";
	my @rows = $flipY ? ($lo->[$ay] .. $hi->[$ay]) : reverse($lo->[$ay] .. $hi->[$ay]);
	my $ruler = '      ' . join('', map { $_ % 10 == 0 ? substr(sprintf('%-3d', $_), 0, 1) : ($_ % 5 == 0 ? '+' : ' ') } $lo->[$ax] .. $hi->[$ax]);
	my $ruler2 = '      ' . join('', map { $_ % 10 == 0 ? (length($_) > 1 ? substr($_, 1, 1) : ' ') : ' ' } $lo->[$ax] .. $hi->[$ax]);
	my $ruler3 = '      ' . join('', map { $_ % 10 == 0 && length($_) > 2 ? substr($_, 2, 1) : ' ' } $lo->[$ax] .. $hi->[$ax]);
	print "$ruler\n$ruler2\n$ruler3\n";
	for my $r (@rows) {
		printf '%4d  ', $r;
		print join('', map { my $b = $best{"$_,$r"}; $b ? $ch{ $b->[1] } : '.' } $lo->[$ax] .. $hi->[$ax]);
		print "\n";
	}
}
for (@want) {
	view('front (X ->, Y up; seen from the front)', 0, 1, 2, 'min') if $_ eq 'front';
	view('right side (Z ->, front on the left; Y up)', 2, 1, 0, 'max') if $_ eq 'side';
	view('top (X ->, Z down; front at the top)', 0, 2, 1, 'max', 1) if $_ eq 'top';
}
print "\nlegend: " . join('  ', map { my $c = $v->{pal}[$_]; sprintf '%s=#%d %d,%d,%d(%d)', $ch{$_}, $_, @$c, $freq{$_} } sort { $freq{$b} <=> $freq{$a} } keys %freq) . "\n";
