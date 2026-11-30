# Usage: perl regress.pl <jcode-lib>   -> prints deterministic dump of all conversions
# Lines marked "Z2H_JIS" are compared separately because 1-1 intentionally changes them.
use strict;
use warnings;
my $lib = shift or die "lib?";
my $warn = 0;
$SIG{__WARN__} = sub { $warn++ };
require $lib;

sub hx { my $s = shift; defined $s ? unpack('H*', $s) : 'undef' }

# Build EUC test strings
my @euc;
for my $r (0xa1 .. 0xa8, 0xb0, 0xb1, 0xcf, 0xd0, 0xf4) {
    push @euc, join '', map { chr($r) . chr($_) } 0xa1 .. 0xfe;
}
push @euc, join '', map { "\x8e" . chr($_) } 0xa1 .. 0xdf;       # all hankaku kana
push @euc, join '', map { "\x8e" . chr($_) . "\x8e\xde" } 0xa1 .. 0xdf; # + dakuten
push @euc, join '', map { "\x8e" . chr($_) . "\x8e\xdf" } 0xa1 .. 0xdf; # + handakuten
push @euc, "abc\xa4\xa2\x8e\xb1xyz\x8f\xb0\xa1\xa5\xab\n";       # mixed with X0212
push @euc, "plain ascii only";

my $ln = 0;
for my $e (@euc) {
    $ln++;
    my %in;
    $in{euc} = $e;
    $in{sjis} = jcode::to('sjis', $e, 'euc');
    $in{jis}  = jcode::to('jis',  $e, 'euc');
    for my $ic (qw(euc sjis jis)) {
        my @g = jcode::getcode(\(my $t = $in{$ic}));
        print "$ln GETCODE $ic ", join(',', map { defined $_ ? $_ : 'undef' } @g), "\n";
        for my $oc (qw(euc sjis jis)) {
            for my $opt ('', 'z', 'h') {
                my $s = $in{$ic};
                my $f = $jcode::convf{$ic, $oc};
                no strict 'refs';
                my $n = &$f(\$s, $opt);
                my $tag = ($opt eq 'h' && $oc eq 'jis') ? 'Z2H_JIS' : 'CONV';
                # jis2sjis count: intentionally changed (1-2) only when X0212 present
                my $nn = ($ic eq 'jis' && $oc eq 'sjis' && $e =~ /\x8f/) ? 'n=*' : 'n=' . (defined $n ? $n : 'undef');
                print "$ln $tag $ic>$oc opt=$opt $nn ", hx($s), "\n";
            }
        }
    }
    my $t = jcode::trans($in{euc}, "\xa4\xa2-\xa4\xaa", "\xa5\xa2-\xa5\xaa");
    print "$ln TR ", hx($t), "\n";
}
print STDERR "WARNINGS=$warn\n";
