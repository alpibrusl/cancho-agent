#!/bin/sh
# bin/stage from its command line to its files, with the scripted model (no network, no tokens) and a REAL tool server: cancho-tools' MCP server (its build/mcp), the path in
# TOOLS_MCP. Without TOOLS_MCP nothing is checked and the status is 0 (the server is another repository's; scripts/test.sh does not need it).
#   CANCHO=<compiler> CANCHO_PACKAGES=<its packages> TOOLS_MCP=<cancho-tools>/build/mcp sh tests/stage_check.sh
cd "$(dirname "$0")/.." || exit 2
[ -n "${TOOLS_MCP:-}" ] || { echo "stage_check: TOOLS_MCP is not set, nothing checked"; exit 0; }
C="${CANCHO:-cancho}"; PK="${CANCHO_PACKAGES:-../cancho/packages}"
mkdir -p build
"$C" build bin/stage.cho src/stage.cho src/msg.cho src/openai.cho src/anthropic.cho src/agent.cho src/mock.cho src/model.cho src/mcp.cho src/mcp_stdio.cho src/shell.cho src/transport.cho vendor/fetch_io.cho "$PK"/http-client/*.cho "$PK"/tls/*.cho "$PK"/x509/*.cho --std -o build/stage 2>&1 | grep -v "^ld:"
w=$(mktemp -d "${TMPDIR:-/tmp}/stage_check.XXXXXX") || exit 2
n=0; bad=0
ok() { n=$((n + 1)); if [ "$1" = "$2" ]; then :; else bad=$((bad + 1)); echo "FAIL $3: got '$1', wanted '$2'"; fi; }
fresh() { rm -rf "$w/run" "$w/src" "$w/out"; mkdir -p "$w/run" "$w/src" "$w/out"; printf 'alpha\nbeta\n' > "$w/src/a.txt"; : > "$w/sys"; printf 'do it' > "$w/prompt"; }
stage() { build/stage mock "$w/script" /dev/null h 0.0.0.0 443 tls m "$w/sys" "$w/prompt" "$w/out" "$1" "$2" 100 default 1000,5000,1250,100 "src_=ro=seek,list,peek=$TOOLS_MCP --root $w/src" "run_=rw=seek,list,peek,write,replace=$TOOLS_MCP --root $w/run" > "$w/log" 2>&1; echo $?; }

# 1. a read on the read-only server, a write there (not offered), a write on the other, a tool that was left out; then an answer
fresh
cat > "$w/script" <<'EOT'
{"role":"assistant","text":"reading","calls":[{"id":"c1","name":"src_peek","args":"{\"path\":\"a.txt\"}"},{"id":"c2","name":"src_write","args":"{\"path\":\"evil.txt\",\"create\":true,\"stdin\":\"x\"}"},{"id":"c3","name":"run_write","args":"{\"path\":\"note.txt\",\"create\":true,\"stdin\":\"seen alpha\\n\"}"},{"id":"c4","name":"run_archive","args":"{}"},{"id":"c5","name":"peek","args":"{\"path\":\"a.txt\"}"}]}
{"role":"assistant","text":"All done."}
EOT
ok "$(stage 5 1000000)" 0 "done: status"
ok "$(cat "$w/out/end.txt")" done "done: end.txt"
ok "$(cat "$w/out/last.txt")" "All done." "done: last.txt"
ok "$(cat "$w/run/note.txt")" "seen alpha" "the write happened"
ok "$(ls "$w/src" | tr '\n' ' ')" "a.txt " "nothing was written beneath the read-only root"
ok "$(grep -c 'No such tool' "$w/out/conversation.json")" 1 "the conversation is one line"
ok "$(grep -o 'No such tool' "$w/out/conversation.json" | wc -l | tr -d ' ')" 3 "three calls were refused without a server"
ok "$(grep -o 'beta' "$w/out/conversation.json" | wc -l | tr -d ' ')" 1 "the read came back (the file's second line, which nothing else says)"
ok "$(wc -l < "$w/out/usage.tsv" | tr -d ' ')" 2 "a usage line a step"
ok "$(tail -1 "$w/out/usage.tsv")" "$(printf '2\t10\t0\t0\t0\t20')" "the money counted (10 tokens in at 1000 is 10 millionths a step)"

# 2. a path that leaves the root is the tool's refusal, given to the model; the run goes on
fresh
cat > "$w/script" <<'EOT'
{"role":"assistant","text":"","calls":[{"id":"c1","name":"run_write","args":"{\"path\":\"../out.txt\",\"create\":true,\"stdin\":\"x\"}"}]}
{"role":"assistant","text":"Refused."}
EOT
ok "$(stage 5 1000000)" 0 "escape: status"
ok "$(ls "$w" | grep -c '^out.txt$')" 0 "escape: nothing written outside the root"
ok "$(grep -c 'path\.' "$w/out/conversation.json")" 1 "escape: the tool's rule reached the model"

# 3. the bounds: steps, money, a script that ends (the model gives no answer)
fresh
cat > "$w/script" <<'EOT'
{"role":"assistant","text":"","calls":[{"id":"c1","name":"src_peek","args":"{\"path\":\"a.txt\"}"}]}
{"role":"assistant","text":"","calls":[{"id":"c2","name":"src_peek","args":"{\"path\":\"a.txt\"}"}]}
{"role":"assistant","text":"","calls":[{"id":"c3","name":"src_peek","args":"{\"path\":\"a.txt\"}"}]}
EOT
ok "$(stage 2 1000000)" 3 "too many steps: status"
ok "$(cat "$w/out/end.txt")" too-many-steps "too many steps: end.txt"
fresh; ok "$(stage 9 15)" 4 "out of budget: status"
ok "$(cat "$w/out/end.txt")" out-of-budget "out of budget: end.txt"
ok "$(wc -l < "$w/out/usage.tsv" | tr -d ' ')" 2 "out of budget: stopped after the answer that passed the bound"
fresh; ok "$(stage 9 1000000)" 6 "the model stops answering: status"
ok "$(cat "$w/out/end.txt")" model-failed "the model stops answering: end.txt"

# 4. a server that cannot be run, and bad command lines
fresh
ok "$(build/stage mock "$w/script" /dev/null h 0.0.0.0 443 tls m "$w/sys" "$w/prompt" "$w/out" 5 1000 100 default 1,1,1,1 "x_=ro=*=/nonexistent/mcp" > "$w/log" 2>&1; echo $?)" 7 "no server: status"
ok "$(cat "$w/out/end.txt")" tools-unavailable "no server: end.txt"
ok "$(build/stage mock "$w/script" /dev/null h 0.0.0.0 443 tls m "$w/sys" "$w/prompt" "$w/out" 5 1000 100 default 1,1,1,1 "X=ro=*=true" > /dev/null 2>&1; echo $?)" 2 "a bad server argument"
ok "$(build/stage mock "$w/script" /dev/null h 0.0.0.0 443 tls m "$w/sys" "$w/prompt" "$w/out" 5 1000 100 default 1,1,1 "x_=ro=*=true" > /dev/null 2>&1; echo $?)" 2 "three prices"
ok "$(build/stage mock "$w/script" /dev/null h 0.0.0.0 443 tls m "$w/sys" "$w/prompt" "$w/out" 5 1000 100 default 1,1,1,1 > /dev/null 2>&1; echo $?)" 2 "no server at all"
ok "$(build/stage mock "$w/script" /dev/null h 0.0.0.0 443 tls m "$w/sys" "$w/prompt" "$w/out" 5 1000 100 hard 1,1,1,1 "x_=ro=*=true" > /dev/null 2>&1; echo $?)" 2 "a thinking that is not one"
ok "$(build/stage mock "$w/nofile" /dev/null h 0.0.0.0 443 tls m "$w/sys" "$w/prompt" "$w/out" 5 1000 100 default 1,1,1,1 "x_=ro=*=true" > /dev/null 2>&1; echo $?)" 2 "a script that is not there"
rm -rf "$w"
echo "stage_check: $((n - bad)) of $n"
[ "$bad" = 0 ]
