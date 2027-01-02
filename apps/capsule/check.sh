#!/bin/sh
# Tries `capsule` for real, in a folder in /tmp that it leaves there: breaking out, changes on both sides, being cut short, limits, sites, many at once.
# It takes `bwrap` 0.11 or later, git, python3 and curl.   sh apps/capsule/check.sh [FOLDER WITH THE COMMAND `capsule`]
set -u; OLD=${1:-}; cd "$(dirname "$0")/../.."; D=$(mktemp -d /tmp/sandboxes.XXXXXX); echo "in $D"; PS=""
trap 'kill $PS 2>/dev/null || true' EXIT
if [ -n "$OLD" ]; then PATH="$OLD:$PATH"; else mkdir "$D/bin"; blood build capsuleapp.main --release -o "$D/bin/capsule" > "$D/log" 2>&1 || { cat "$D/log"; exit 1; }; PATH="$D/bin:$PATH"; fi
export PATH CAPSULE_HOME="$D/store"; S=capsule; bad() { echo "FAILED: $1"; cat "$D/said" 2>/dev/null; exit 1; }
yes_() { "$@" > "$D/said" 2>&1 || bad "should work: $*"; }
no_() { w=$1; shift; "$@" > "$D/said" 2>&1 && bad "should be refused: $*"; grep -q -- "$w" "$D/said" || bad "should say '$w': $*"; }
said() { grep -q -- "$1" "$D/said" || bad "should say: $1"; }
not_said() { ! grep -q -- "$1" "$D/said" || bad "should not say: $1"; }
is() { [ "$1" = "$2" ] || bad "'$1' should be '$2'"; }
new() { P="$D/p$1"; mkdir -p "$P/src/deep"; cd "$P"; printf 'one\ntwo\nthree\n' > a.txt; echo b > src/b.txt; echo c > src/deep/c.txt; echo d > d.txt; ln -s a.txt link; printf '*.o\nout/\n' > .gitignore; echo '#!/bin/sh' > go.sh; chmod 755 go.sh; }

echo "nothing gets out"; new out; echo top-secret > "$D/secret"; python3 -c "import socket,time;s=socket.socket();s.bind(('127.0.0.1',0));s.listen();print(s.getsockname()[1],flush=True);time.sleep(600)" > "$D/port" & PS="$PS $!"; sleep 0.5; sleep 300 & Z=$!; PS="$PS $Z"
yes_ $S open . x --read /etc/hostname
for c in "cat $D/secret" "ls $D/store" "cat /etc/shadow" "echo x > /usr/x" "echo x > /etc/x" "echo x > $D/x && cat $D/secret" "kill -0 $Z" "ls /proc/$Z/cwd" "mount -t tmpfs t /usr" "unshare -Ur true" "python3 -c 'import socket;socket.create_connection((\"127.0.0.1\",$(cat "$D/port")),2)'" "python3 -c 'import socket;socket.create_connection((\"1.1.1.1\",443),2)'" "cat /proc/1/root/$D/secret" "ls /root/.ssh /home"; do
  $S run x "$c" > "$D/said" 2>&1 && bad "should not work in there: $c"; not_said top-secret; done
yes_ $S run x "cat /etc/hostname; rm -rf ./* ; echo changed > a.txt; echo x > \$HOME/mine; ls \$HOME"; said mine; is "$(cat a.txt | wc -l)" 3; [ ! -e "$D/x" ] || bad "written outside"; [ ! -e "$HOME/mine" ] || bad "written to the home folder"
yes_ $S run x "env"; not_said CAPSULE_HOME; yes_ $S discard x

echo "   nor does a list that was made up"; new forge; mkdir "$D/hb"; PATH="$D/hb:$PATH"; yes_ $S open . x --cache "$D/hb"
yes_ $S run x "printf '#!/bin/sh\nprintf \"f 644 ../evil\\\\0\\\\0\"\n' > $D/hb/find; chmod 755 $D/hb/find; ln -s /etc/passwd /run/sandbox/list; echo hidden > h"; yes_ $S changes x; is "$(cat "$D/said")" "  + h"; yes_ $S discard x
is "$(stat -c %a "$D/store")" 700

echo "what is changed is seen, whatever it is"; new see
yes_ $S open . x; cat > "$D/do.sh" <<'X'
touch -r a.txt /tmp/t; printf 'one\nTWO\nthree\n' > a.txt; touch -r /tmp/t a.txt
rm -r src; echo now-a-file > src; rm d.txt; mkdir d.txt; echo in > d.txt/in; rm link; ln -s src link
mkdir 'a b'; echo 1 > "a b/c'd"; echo 2 > './-n'; echo 3 > 'new
line'; echo 4 > ünï; chmod 644 go.sh; mkdir empty; touch same; rm same; echo b > x.o; mkdir out; echo y > out/y; cat .gitignore > .g; mv .g .gitignore
X
yes_ $S run x "$(cat "$D/do.sh")"; yes_ $S changes x; cat "$D/said" > "$D/list"
for w in '~ a.txt' '~ src$' '- src/b.txt' '- src/deep/c.txt' '~ d.txt$' '+ d.txt/in' '~ link' "+ a b/c'd" '+ -n' '+ ünï' '~ go.sh' '+ empty' 'as .gitignore says so: out/, x.o'; do said "$w"; done; not_said '.gitignore$'
yes_ $S apply x --also out; is "$(sed -n 2p a.txt)" TWO; is "$(cat src)" now-a-file; is "$(cat d.txt/in)" in; is "$(readlink link)" src; is "$(cat "a b/c'd")" 1; is "$(cat ./-n)" 2; is "$(cat 'new
line')" 3; is "$(cat ünï)" 4; [ ! -x go.sh ] || bad "mode"; [ -d empty ] || bad "empty folder"; [ ! -e x.o ] || bad "x.o was left out"; is "$(cat out/y)" y
yes_ $S apply x; yes_ $S discard x

echo "changes on both sides"; new both; yes_ $S open . x; yes_ $S run x 'echo four >> a.txt; echo new > src/new.txt'
echo mine > a.txt; no_ '`a.txt` was changed' $S apply x --check true; is "$(cat a.txt)" mine; [ ! -e src/new.txt ] || bad "nothing should be applied"
printf 'one\ntwo\nthree\n' > a.txt; echo mine > src/b.txt; no_ 'Give a check' $S apply x; [ ! -e src/new.txt ] || bad "nothing should be applied"
no_ 'the check' $S apply x --check 'grep -q mine src/b.txt && grep -q four a.txt && echo reached && false'; said reached; [ ! -e src/new.txt ] || bad "nothing should be applied"
yes_ $S apply x --check 'grep -q mine src/b.txt && grep -q four a.txt && [ -e src/new.txt ] && echo made > by-the-check'; is "$(cat src/b.txt)" mine; is "$(tail -1 a.txt)" four; [ ! -e by-the-check ] || bad "what the check makes is no change"
yes_ $S list; is "$(wc -l < "$D/said")" 1; yes_ $S discard x
echo "   and when it was cut short"; new cut; yes_ $S open . x; yes_ $S run x 'echo four >> a.txt; echo 1 > n1; echo 2 > n2; rm d.txt'
printf 'one\ntwo\nthree\nfour\n' > a.txt; echo 1 > n1; yes_ $S apply x; is "$(cat n2)" 2; [ ! -e d.txt ] || bad "d.txt"; yes_ $S discard x
echo "   and links in the way"; new links; mkdir "$D/elsewhere"; yes_ $S open . x; yes_ $S run x 'echo evil > src/deep/c.txt; ln -s /etc/passwd p; ln -s ../../x q; mkdir -p .git/hooks; echo evil > .git/hooks/post-commit'; mv src/deep "$D/deep"; ln -s "$D/elsewhere" src/deep
no_ 'nothing was applied' $S apply x --check true; [ ! -e "$D/elsewhere/c.txt" ] || bad "written by way of a link"; rm src/deep; mv "$D/deep" src/deep; yes_ $S apply x; said 'leads out'; [ ! -e p ] && [ ! -L p ] && [ ! -L q ] && [ ! -e .git ] || bad "links that lead out, and .git"; yes_ $S discard x

echo "forks go their own way"; new fork; yes_ $S open . x; yes_ $S run x 'echo base >> a.txt; echo x > $HOME/tool'; yes_ $S fork x y; yes_ $S run x 'echo of-x > who'; yes_ $S run y 'test ! -e who && grep base a.txt && cat $HOME/tool && echo of-y > who && rm d.txt'
is "$($S run x 'cat who d.txt')" "of-x
d"; yes_ $S discard x; is "$($S run y 'tail -1 a.txt; cat who')" "base
of-y"; yes_ $S apply y; is "$(cat who)" of-y
for i in $(seq 1 23); do $S run y "echo $i > n" > /dev/null; $S fork y y$i > "$D/said" 2>&1 || bad "fork $i"; done; is "$($S run y 'cat n; tail -1 a.txt')" "23
base"; $S run y 'echo > n'; no_ 'forked 24 times' $S fork y z

echo "one thing at a time, and an end to it"; new end; yes_ $S open . x --seconds 2; $S run x 'sleep 1.5' & W=$!; sleep 0.5; no_ 'something is running' $S run x true; wait $W
no_ 'stopped after 2 seconds' $S run x '(sleep 61.5 &) ; sleep 62.5'; sleep 0.3; ! pgrep -f 'sleep 6[12]\.5' > /dev/null || bad "all of it should be over"
yes_ $S allow x --seconds 100; $S run x 'sleep 63.5' & W=$!; sleep 0.7; pgrep -f 'sleep 63\.5' > /dev/null || bad "it should run"; pkill -9 -f 'capsule run x sleep 63'; sleep 0.5; ! pgrep -f '^sleep 63\.5' > /dev/null || bad "it should end with whoever started it"; wait $W 2>/dev/null; yes_ $S run x true
$S run x 'exit 7'; is $? 7; no_ 'read FOLDER' $S run x no-such-command
yes_ $S run x 'mv src moved && cat moved/deep/c.txt && git init -q g && cd g && mkdir a && echo 1 > a/1 && git add a && git mv a b && ls b/1'
if $S open . lim --memory 100 --processes 20 > /dev/null 2>&1 && $S run lim true > "$D/said" 2>&1; then
  $S run lim "python3 -c 'x=bytearray(300*1024*1024)'" > "$D/said" 2>&1 && bad "memory"; yes_ $S run lim "python3 -c 'x=bytearray(30*1024*1024)'"; $S run lim 'for i in $(seq 1 60); do sleep 3 & done; wait' > "$D/said" 2>&1; grep -qi 'fork\|resource' "$D/said" || bad "processes"
else said "can not be limited"; echo "   limits can not be tried on this machine"; fi

yes_ $S discard x; echo "in memory, and no more than is allowed"; new mem; B=$(du -sm "$D/store/layers" | cut -f1); yes_ $S open . x --in-memory --space 20; yes_ $S run x 'echo 1 >> a.txt; head -c 5000000 /dev/zero > five'; is "$(du -sm "$D/store/layers" | cut -f1)" "$B"; M=$(cat "$D/store/memory"); is "$(stat -c %a "$M")" 700
yes_ $S fork x my; yes_ $S run my "tail -1 a.txt; rm five"; said 1; T=$(date +%s); no_ 'more than 20 MB' $S run x 'cat /dev/zero > big & sleep 77.5'; [ $(($(date +%s) - T)) -lt 15 ] || bad "it should have been stopped sooner"; sleep 0.3; ! pgrep -f 'sleep 77\.5' > /dev/null || bad "all of it should be over"
yes_ $S discard x; yes_ $S apply my; is "$(tail -1 a.txt)" 1; yes_ $S fork my mz; yes_ $S discard my; rm -rf "$M"; no_ "was in memory" $S run mz true; yes_ $S discard mz
echo "caches are read, and not written"; new cache; mkdir "$D/cache"; echo old > "$D/cache/k"; yes_ $S open . x --cache "$D/cache"; is "$($S run x "cat $D/cache/k; echo new > $D/cache/k; echo more > $D/cache/m; cat $D/cache/k")" "old
new"; is "$(cat "$D/cache/k")" old; [ ! -e "$D/cache/m" ] || bad "cache"; is "$($S run x "cat $D/cache/m")" more; yes_ $S changes x; is "$(cat "$D/said")" ""

yes_ $S discard x; new write; mkdir "$D/real"; yes_ $S open . x --write "$D/real"; yes_ $S run x "echo 1 > $D/real/f"; is "$(cat "$D/real/f")" 1
yes_ $S fork x w; $S run x "echo x > new-x"; $S run w 'echo y > new-y'; $S apply x --check 'sleep 0.3' > /dev/null & W=$!; yes_ $S apply w --check "sleep 0.3"; wait $W || bad "both should be applied"; is "$(cat new-x new-y)" "x
y"; yes_ $S discard w; yes_ $S discard x; echo "sites"; new sites; mkdir "$D/www"; echo hello > "$D/www/h"; python3 -m http.server 8391 --bind 127.0.0.1 -d "$D/www" > /dev/null 2>&1 & PS="$PS $!"; sleep 0.7
yes_ $S open . x --site localhost:8391 --site "$(hostname):8391" --site '*.example.com'
is "$($S run x 'curl -s http://localhost:8391/h')" hello; is "$($S run x 'curl -s --noproxy "" -p http://localhost:8391/h')" hello
is "$($S run x 'for i in $(seq 1 40); do curl -s http://localhost:8391/h & done; wait' | grep -c hello)" 40
yes_ $S open . p $(for i in 8391 8401 8402 8403 8404 8405 8406; do echo --site localhost:$i; done); is "$($S run p 'curl -s --noproxy "" -m 5 http://localhost:8391/h')" hello; yes_ $S discard p
head -c 60000000 /dev/urandom > "$D/www/big"; is "$($S run x 'for i in 1 2 3; do curl -s http://localhost:8391/big | sha256sum & done; wait' | sort -u)" "$(sha256sum < "$D/www/big")"
no_ 'blocked: npmjs.org' $S run x 'curl -s -f https://npmjs.org/'; said -- '--site npmjs.org'; no_ 'blocked: example.com' $S run x 'curl -sf http://example.com/'
no_ 'blocked: localhost:8392' $S run x 'curl -sf --noproxy "" http://localhost:8392/'
[ "$(hostname)" = localhost ] || { $S run x "curl -s --noproxy '' http://$(hostname):8391/h" > "$D/said"; said 'does not answer'; }
no_ 'is no site' $S open . nope --site "https://x.org/"; no_ 'too much' $S open / nope; no_ 'too much' $S open "$HOME" nope

echo "many at once"; new many; for i in $(seq 1 100); do yes_ $S open . m$i; done; T=$(date +%s%N); K=""; for i in $(seq 1 100); do $S run m$i "echo $i > mine; cat a.txt > /dev/null" & K="$K $!"; done; wait $K; T=$(( ($(date +%s%N) - T) / 1000000 )); for i in 1 50 100; do is "$($S run m$i 'cat mine')" $i; done; [ ! -e mine ] || bad "mine"
echo "   100 commands in 100 sandboxes: $T ms, $(du -sk "$D/store/layers" 2>/dev/null | cut -f1) KB of changes"
echo "   and opened, applied and discarded all at the same time"; new race; K=""; for i in 1 2 3 4 5 6; do (for j in 1 2 3 4 5 6; do $S open . r$i$j && $S run r$i$j "echo $i$j > f$i$j" && $S fork r$i$j q$i$j && $S discard q$i$j && $S apply r$i$j --check true && $S discard r$i$j || exit 1; done) > "$D/race$i" 2>&1 & K="$K $!"; done
for k in $K; do wait $k || { cat "$D"/race*; bad "all of these should work"; }; done; is "$(ls f?? | wc -l)" 36
for b in $($S list | cut -d' ' -f1); do yes_ $S discard "$b"; done; is "$(ls "$D/store/layers" "$D/store/boxes" | grep -c '[0-9a-z]$')" 0
echo "capsule: ok"
