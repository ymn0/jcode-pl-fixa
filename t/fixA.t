# Usage: prove tests/fixA.t :: <jcode-lib>
use strict;
use warnings;
use Test::More;
use Encode ();

my $lib = shift or die "lib?";
my @warnings;
$SIG{__WARN__} = sub { push @warnings, @_ };
require $lib;

my ($ESC_K, $ESC_J, $ESC_A) = ("\e(I", "\e\$B", "\e(B");

subtest '1-1 z2h_jis keeps unmapped X0208 kana' => sub {
    # ka(%+) small-ka(%u) ke-small(%v) wa-small(%n) wi(%p) we(%q) a(%")
    my $s = "${ESC_J}%+%u%v%n%p%q%\"${ESC_A}";
    jcode::z2h_jis(\$s);
    is unpack('H*', $s),
       unpack('H*', "${ESC_K}6${ESC_J}%u%v%n%p%q${ESC_K}1${ESC_A}"),
       'ka/a converted, unmapped kept as X0208';
    my $u = Encode::decode('iso-2022-jp', $s);
    like $u, qr/\x{30F5}\x{30F6}\x{30EE}\x{30F0}\x{30F1}/, 'decodes to KA/KE/WA/WI/WE';
    my $e = "\xa5\xf5\xa5\xab";    # EUC small-ka, ka
    is unpack('H*', jcode::jis($e, 'euc', 'h')),
       unpack('H*', "${ESC_J}%u${ESC_K}6${ESC_A}"), 'via jcode::jis(...,"h")';
    my $t = "${ESC_J}%\"%\$${ESC_A}";   # all mapped: same as original behaviour
    my $n = jcode::z2h_jis(\$t);
    is $t, "${ESC_K}12${ESC_A}", 'all-mapped string unchanged behaviour';
    is $n, 2, 'count';
};

subtest '1-2 jis2sjis count with X0212' => sub {
    my $s = "${ESC_J}0!0\"\e\$(D0!0\"0#${ESC_A}";
    my $n = jcode::jis2sjis(\$s);
    is $n, 4 + 3, 'X0208 bytes(4) + X0212 chars(3) accumulated';
    is unpack('H*', $s), unpack('H*', "\x88\x9f\x88\xa0" . ("\x81\xac" x 3)), 'output';
};

subtest '1-3 convert with unknown code does not die' => sub {
    my $s = "\xa4\xa2";
    my $r = eval { jcode::convert(\$s, 'utf8') };
    is $@, '', 'no die (ocode)';
    ok !defined $r, 'returns undef';
    is $s, "\xa4\xa2", 'string untouched';
    $r = eval { jcode::convert(\$s, 'jis', 'eucjp') };
    is $@, '', 'no die (icode)';
    my @r = eval { jcode::convert(\$s, 'bogus') };
    is_deeply \@r, [undef, undef], 'list context';
    is jcode::to('bogus', "abc\xa4\xa2"), "abc\xa4\xa2", 'to() returns input';
};

subtest '1-7/1-8 no uninitialized warnings' => sub {
    @warnings = ();
    my $s = "\xa4\xa2"; jcode::euc2euc(\$s);
    $s = "\x82\xa0";     jcode::sjis2sjis(\$s);
    $s = "${ESC_J}\$\"${ESC_A}"; jcode::jis2jis(\$s);
    $s = "\x8e\xb1";     jcode::h2z_euc(\$s);
    is $s, "\xa5\xa2", 'h2z_euc single';
    $s = "\xb1";         jcode::h2z_sjis(\$s);
    is $s, "\x83\x41", 'h2z_sjis single';
    $s = "${ESC_K}1${ESC_A}"; jcode::h2z_jis(\$s);
    is $s, "${ESC_J}%\"${ESC_A}", 'h2z_jis single';
    $s = "\x8e\xb6\x8e\xde"; jcode::h2z_euc(\$s);
    is $s, "\xa5\xac", 'h2z_euc dakuten';
    is scalar(@warnings), 0, 'no warnings' or diag @warnings;
};

subtest '2-1 $[ removal: getcode/max/cache' => sub {
    my $s = "\xa4\xa2\xa4\xa4";
    is_deeply [jcode::getcode(\$s)], [4, 'euc'], 'euc';
    $s = "\x82\xa0\x82\xa2\x82\xa4";
    is_deeply [jcode::getcode(\$s)], [6, 'sjis'], 'sjis';
    is jcode::max(3, 5), 5; is jcode::max(5, 3), 5;
    # NOTE: original also returns NEW state (pre-existing bug, out of scope A)
    is jcode::nocache(), 0, q(nocache: same as original);
    is jcode::cache(), 1, q(cache: same as original);
    like $jcode::modified, qr/fixA/, 'modified version marker';
};

subtest 'cross-check against Encode (JIS X0208 rows 1-8,16-84)' => sub {
    my ($ng, $cnt) = (0, 0);
    for my $r (0xa1 .. 0xa8, 0xb0 .. 0xf4) {
        for my $c (0xa1 .. 0xfe) {
            my $e = chr($r) . chr($c);
            my $u = Encode::decode(q(euc-jp), my $tmp = $e, Encode::FB_QUIET);
            next unless length $u == 1;      # undefined code point
            my $sj = Encode::encode('shiftjis', $u);
            next if $sj eq q(?);              # outside JIS X0208 (Encode extension)
            $cnt++;
            my $ji = Encode::encode('iso-2022-jp', $u);
            $ng++, diag sprintf('sjis %vX', $e) if jcode::to('sjis', $e, 'euc') ne $sj;
            $ng++, diag sprintf('jis %vX', $e)  if jcode::to('jis', $e, 'euc') ne $ji;
            $ng++, diag sprintf('s2e %vX', $e)  if jcode::to('euc', $sj, 'sjis') ne $e;
        }
    }
    ok $cnt > 6000, "checked $cnt chars";
    is $ng, 0, 'all match Encode';
};

done_testing;
