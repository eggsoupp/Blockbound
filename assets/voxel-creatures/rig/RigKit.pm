package RigKit;
# Shorthand for rig specs (rigs/<Name>.pl):
#   mid(35.5);                       the X that mirrors left and right
#   bone(Name, Parent, [pivot], [to], r, within => [[x0,x1],[y0,y1],[z0,z1]], role => '...');
#   sym(LeftName, LeftParent, ...);  the same, plus the Right copy mirrored
#   paint(Bone, [x0,x1], [y0,y1], [z0,z1], colour?);  psym(...) mirrors it too
#   rig(name => ..., source => ..., voxel => ...);    returns the spec
# Raw voxel coordinates (see maps.pl). Left is low X.
use strict;
use warnings;
use Exporter 'import';
our @EXPORT = qw(mid bone sym paint psym rig);

my (@B, @P, $MID);

sub mid { $MID = shift }

sub bone {
	my ($name, $parent, $pivot, $to, $r, %o) = @_;
	push @B, { name => $name, parent => $parent, pivot => $pivot, to => $to // $pivot, r => $r // 0, role => $o{role} // ($parent ? 'joint' : 'root'), %o };
}

sub mx { my ($p) = @_; return [ 2 * $MID - $p->[0], @$p[ 1, 2 ] ] }
sub mbox {
	my ($w) = @_;
	return undef unless $w;
	return [ ($w->[0] ? [ 2 * $MID - $w->[0][1], 2 * $MID - $w->[0][0] ] : undef), $w->[1], $w->[2] ];
}

sub sym {
	my ($name, $parent, $pivot, $to, $r, %o) = @_;
	die "sym needs mid()\n" unless defined $MID;
	bone($name, $parent, $pivot, $to, $r, %o);
	(my $rn = $name) =~ s/Left/Right/;
	my $rp = $parent; $rp =~ s/Left/Right/ if defined $rp;
	my %ro = %o;
	$ro{within} = mbox($o{within}) if $o{within};
	bone($rn, $rp, mx($pivot), mx($to // $pivot), $r, %ro);
}

sub paint { push @P, [@_] }

sub psym {
	my ($bone, $x, $y, $z, @rest) = @_;
	paint($bone, $x, $y, $z, @rest);
	(my $rb = $bone) =~ s/Left/Right/;
	paint($rb, [ 2 * $MID - $x->[1], 2 * $MID - $x->[0] ], $y, $z, @rest);
}

sub rig {
	my %o = @_;
	my $s = { %o, bones => [@B], paint => [@P] };
	@B = (); @P = (); $MID = undef;
	return $s;
}

1;
