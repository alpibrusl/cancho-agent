# What the model is told of its run, and what stays in front of it (design, 2026-12-14)

**Status: A, the status line, is built (2026-12-14; section 10). B and C are not.** Each claim is marked **[measured]** (from the runs of section 2), **[read]** (in this repository's
code or in a source named), **[reckoned]** (worked out, not run) or **[from memory]** (to be checked before code rests on it).

Three additions to the loop of `bin/stage` (design.md section 9): a line that tells the model where its run stands, a tool's answer cut in a
better place and kept whole on disk, and a way for the model to drop old tool results. The measurement says they are not worth the same:

| | what | build it? |
|---|---|---|
| A | the status line | **yes, first** |
| B | the cut: start and end, the whole kept in a file | yes, small |
| C | dropping old results | **not now**: section 6 says what would change that |

## 1. Where the idea comes from

*Freehand: The Bitter Lesson Comes to Agent Harnesses* (arXiv 2612.02442) and its program (github.com/microsoft/FreeHand), read 2026-12-14. Its
loop appends a line a turn (turn, context, tokens, cost, time), cuts a tool's answer in the middle with the path of the whole, and lets the model
edit the file its conversation is kept in. **[read]** Its authors report that removing the editing leaves the score as it was and raises the cost
by 5 to 18%, and that the harness as a whole does **worse** than richer ones with weaker models. Their figures are their own and were not checked.

Two things are not taken. Its one tool is a shell with the person's own authority; here a tool is an MCP server the operator names, beneath a root.
And its model rewrites the record of the run; here the record is the evidence of what happened and only grows.

## 2. What real runs say **[measured, 2026-12-14]**

The conversations and `usage.tsv` that `bin/stage` left for cancho-forge's stages (5 to 7 December 2026), each distinct conversation once:
**100 runs, 1,240 answers, 2,331 tool results.** Prices where one is needed are the small model's, USD per million: 0.10 in, 0.50 out, 0.125
written to the cache, 0.01 read from it.

* **How they ended:** 85 `done`, 9 `out-of-budget`, 5 `cut-off`, and 1 with no `end.txt`. None ended `model-failed`, so **no run was stopped by
  the model's window**.
* **The largest context of a run:** median 54,502 tokens, 90th percentile 104,278, most 208,736 (84 answers, `done`).
* **What the context is made of:** 77% of the bytes are tool results, 18% the model's own words and calls, 5% the system text and the prompt.
* **A tool result:** median 2,165 bytes, 90th percentile 10,451, 99th 28,279. **One of 2,331 was cut** at `stage.most()`, 100,000 bytes.
* **The same text twice** (a result over 500 characters that comes again byte for byte): 0.1% of the bytes. The model hardly ever asks for exactly the same part again.
* **Where the money goes**, all runs at the small model's prices (2.26 USD): answers 34%, written to the cache 32%, read from it 25%, not cached 8%.
* **Five runs were never cached** by the counts we have: Mistral's, 1.9 million tokens at the full price, all five ended at a bound. The
  OpenAI-compatible adapter reports 0 for both cache counts because it does not read them, so "not cached" is what we know, not what is so.
  *Added 2026-12-14: it is likely not so. Mistral's answer carries the count, and it said 512 tokens on one request of section 11.*

## 3. A message from the host

A and C both need the loop to say something to the model that is neither a person's words nor a tool's. design.md section 2 keeps tool results out
of system and user messages; the reverse holds too: what the loop says must not be put in a tool's text. So the neutral conversation gets one more role:

    {"role":"host","text":"[host] ..."}

It is kept in `conversation.json` like any message, so a run replays as it was. The adapters:

* **Anthropic:** a `text` block after the `tool_result` blocks of the same user message (the results first; taken by the API, **[measured]** in section 11). With no tool
  results open, a user message of its own.
* **OpenAI-compatible:** added to the end of the last `tool` message's content, after a blank line; with none before it, a `user` message. A separate
  `user` message after a `tool` one may be refused by a server. *Corrected 2026-12-14: this said Mistral refuses it, from memory.
  `mistral-large-4` takes it (section 11). The joined form stays: it was taken as well, and it asks nothing of the servers not tried.* The neutral record keeps the two apart.

**It can be imitated.** A file the model reads may hold a line that begins `[host]`. Nothing rests on the line: steps and money are bounded by
`agent.decide`, which reads the counts and not the text.

## 4. A: the status line

After the tool results of each step, and once before the first answer, so that the model can plan for what it has:

    [host] 12 of 60 answers used; 31% of the budget spent; context 48210 tokens

Pure, beside `decide`, and given the same numbers:

    pub fn status[&h](heap: &!h Heap, steps: int, max_steps: int, spent: int, max_spent: int, context: int, window: int) -> [heap] buffer.Buffer

* `context` is the last request's tokens (in, written to the cache, read from it) and the answer's. It is left out when 0 (before the first answer).
* `window` is the operator's number; 0 is "not said", and then nothing is said of it. With it: `context 48210 of 200000 tokens`.
* What is spent is a share, rounded down, and called the budget, not the money, so the line is the same whether the caller counts millionths of a dollar or tokens (cancho-ota counts tokens).
* No time: a stage has no bound on time to compare it with.

**The cache is kept**, because the line is added at the end and never changed afterwards. Its cost, at 45 tokens a line over the 1,240 answers:
0.012 USD of 2.26, **0.5%** **[reckoned]**.

**What it is for.** `decide` stops a run at its bound and the model learns of the bound by being stopped. Of the 9 runs that ran out of money, 4
had written no file **[measured]**. That the line would have saved any of them is a guess; section 7 is how it is asked.

`bin/stage` takes two optional words before its servers, `window=<tokens>` and `status=on|off` (on when not said). *Corrected in the build: this said one more
word that must be given and a line always sent. That word would have broken every command that starts a stage today (cancho-forge's `agent-cancho.sh`), and
section 7's comparison needs the line off in the same binary.* The scripted model counts only assistant messages **[read]**, so a script
means what it did.

## 5. B: the cut

`stage.clipped` keeps the first 100,000 bytes and says how long the whole was. Two faults, both small:

* **The end is lost, and for a program's output the end is the news.** A `run` answer is one JSON object with `stdout` before `stderr`: a long
  standard output would cut the compiler's words away.
* **What was cut is nowhere.** `conversation.json` holds the cut text, so the record of the run is not whole.

So:

    pub fn clipped[&h, &t](heap: &!h Heap, text: &t [byte], most: int) -> [heap] (buffer.Buffer, bool)

* It keeps the first three quarters of `most` and the last quarter, with a line between: `[cut here: 41200 bytes left out of 141200. Ask for a smaller part.]`
* Both ends of the hole are moved to the start of a character. Today a character can be split; it does no harm, since `json.put_string` writes a
  broken one as U+FFFD **[read]**, but the model is then shown a character the tool never sent.
* The second value says it was cut, and `bin/stage` then writes the whole text to `cut-<step>-<call>.txt` in the out directory. That is for a
  person. **The model is not given the path**: it can read only beneath the roots of its servers, and the tools have their own ways to read a part.
* `most` is an argument because cancho-ota has the same function again at 6,000 bytes (`assist_run.cho`, `clip`) **[read]**; it can then take this one.

One result in 2,331 would have been different. It is built because it is a few lines and makes the record whole, not because it buys much.

## 6. C: dropping old results, and why not now

### 6.1 What it would be

The record is never edited. The loop keeps the conversation and a list of what was dropped, and sends a **view** of the two: the same messages, with the
text of a dropped result replaced by `[host] result 7 (src_peek, 12400 bytes) was dropped.` The call and its id stay, so every call still has its
answer, as both APIs want. `dropped.tsv` says what went and at which step, so what the model saw at any step can be made again.

The model asks for it with one tool that the loop itself answers, `host_drop`:

    {"from": 3, "to": 9, "keep": "usb.cho 452: a configuration over 1,024 bytes is refused"}

Results are numbered from 1 in the order they came, and the status line says the newest number. `keep` is what the model wants to hold on to; it needs
no handling, since it is in the model's own call, which stays. Refusals go back as the tool's answer: `host.no-such-result`, `host.range-backwards`.
`host_` is then a prefix `stage.well_made` refuses for a server.

### 6.2 What it costs **[measured on the runs' own counts, by replay]**

The provider keeps the **beginning** of a request. Change a message and all that follows it is written again, at 12.5 times the price of reading it. So a
drop of `D` tokens with `S` tokens after the first one changed costs `S x (written - read)` once and saves `D x read` an answer: it is paid back after
`11.5 x S / D` answers. The median run has 9.

The runs of more than one answer were replayed with every tool result older than the last `K` steps dropped whenever the context passed a size. Only the
cost of the input is compared (1.36 USD as the replay reckons it), at cached prices:

| drop when | only if it frees | K = 2 | K = 6 |
|---|---|---|---|
| the context passes 30,000 | 1,000 tokens | -1.4% | **+50.9%** |
| the context passes 30,000 | 20,000 tokens | -11.1% | +3.8% |
| the context passes 50,000 | 20,000 tokens | -9.6% | +3.9% |
| the context passes 80,000 | 20,000 tokens | -5.0% | -0.1% |
| it pays itself back within half as many answers as were given so far | | -14.3% | -3.5% |
| **no cache**, the context passes 50,000 | 20,000 tokens | **-36.5%** | **-24.9%** |

How far to trust it:
* It is the **most** that could be saved. It charges nothing for a result the model has to read again, and nothing for the call that drops.
* The input is about two thirds of the bill, so the best cached row is about 9% of the whole.
* The half in the fifth row was the best of three values (0.5, 1, 2) tried on these same runs. It is fitted to them.
* The replay was checked by hand on one run of four steps, without a drop and with one; both agreed. It reckons tokens from bytes, a ratio for each run.

Two things follow. **Dropping a little and often is the dear way**, so a drop would have to be held until the break-even rule allows it. **And without a
cache it is worth a great deal**, whatever the rule.

### 6.3 What would change the answer

C is built when one of these is seen, and not before:
1. a run ends because its conversation no longer fits the model's window (none of 100 did);
2. stages are to run for real on a server that keeps nothing between requests. The adapter must read that server's own count of cached tokens
   first (`usage.prompt_tokens_details.cached_tokens`, seen in Mistral's answer: section 11), or we would be mending what may not be broken;
3. the price of reading from the cache rises towards the price of writing to it.

## 7. Is the line any use? The measurement, fixed before the build

**The set.** The fifteen starts of cancho-forge's Judge stage kept as `h2-*` (small model, at most 0.04 USD a start): 12 ended `done`, 3 `out-of-budget`, 0.38 USD
in all **[measured]**. Before any money is spent, each order must still start: its checkout, its tools and its check of the result. If fewer than 12 do, there
is no measurement.

**The run.** Each order once with the line and once without, both new, in turn, with the same binary but for the line. At most **1.00 USD** in all; no
pair is begun once 0.90 is spent.

**The rule.**
* The line **stays on** if, with it, no more starts end at a bound, no fewer pass their own check, and the money is at most 5% more.
* Otherwise it becomes the operator's word, off by default.
* It is **said to help** only if at least 5 fewer starts end at a bound. Three fewer of fifteen is what chance could do, and the old runs had only 3 to lose:
  the likely result is "does no harm".

The paper's warning applies: our stages run on a small model, and it is with weaker models that Freehand did worse.

## 8. The slices

1. **The `host` role and the line.** `msg`, both adapters, `agent.status`, `bin/stage`. Tests: each adapter byte for byte with the line after one result, after
   several, and first of all; `status` with each number unsaid, at 0, at its bound and over it; `tests/stage_check.sh` reads the line in `conversation.json`.
   Live, opt-in: one tool round trip on each provider, which settles section 3's two points from memory.
2. **The cut.** `clipped`, the file. Tests: at the bound, one over, a two- and a four-byte character across each end of the hole, and a `most` too small to hold a half.
3. **The measurement of section 7**, with the owner's word on the money.
4. C, only on a trigger of section 6.3, with its own measurement.

`scripts/test.sh` passes after each. No slice changes what a server may touch: the loop gains no file, host or program it did not have,
but for `cut-*.txt` in the out directory it already writes.

## 9. Not in this

* **Going on after a cut-off answer.** It ended 5 of the 15 runs that were not `done`, more than any of the above is sure to save. With the `host` role it is a small step:
  say that the answer was cut and that nothing in it was run, once, and ask again. It changes a rule of `agent.decide`, so it is a decision of its own.
* **A summary written by a model** when the conversation is long: one more call, and a text nobody checks, in place of evidence.
* **cancho-ota.** It may take `status` and `clipped`; with at most 4 answers a question it has little to gain from the first.

## 10. A as built (2026-12-14)

`msg` (the role), `anthropic.request` and `openai.request`, `agent.status`, `stage.setting`, `bin/stage`. As designed but for the two optional words and the word
"budget" (section 4).

* **Tested.** `scripts/test.sh`: the line with each number said, unsaid, at its bound, over it, under 0 and too large to be multiplied by a hundred; both requests byte for
  byte with the line after one result, after several, twice in a row and with none before it. `tests/stage_check.sh`, 39 checks (26 before) with the scripted model and
  cancho-tools' real server: where the line stands in `conversation.json` and what it says, both settings, and `status=off` leaving the conversation as it was before.
* **Mutants:** 17, one at a time. 15 were killed. One showed a missing case (a share of numbers near 10^18), which is now a test. One is alive: a context that leaves out the
  tokens written to the cache and read from it, since the scripted model reports neither. The live check sees it (section 11); no test does.
* **Authority:** the program's is as it was; three pure functions more.
* **Not checked:** whether the line helps. The measurement of section 7 has not been run.

## 11. The live check (2026-12-14, 0.007 USD in all)

One task by `bin/stage` on each of two providers: three files to read, one call an answer, and then to quote the last `[host]` line and say how many of its 8 answers were left.

| | `claude-haiku-5-5` | `mistral-large-4` |
|---|---|---|
| ended | `done`, 4 answers | `done`, 4 answers |
| the line before the first answer, and after a result | taken | taken |
| answers left, by the line | 5, right | 5, right (from the replay below) |
| the line quoted | **the first one**, not the last | the last one, exact (from the replay below) |
| cost, USD | 0.0005 | 0.0039 |

* **The context counts what is cached.** Haiku's third line says 2,220 tokens: 4 in, 249 written to the cache, 1,916 read from it and 51 out.
* **The cache works with the line in the conversation:** each of Haiku's requests read back all that the one before had sent.
* **Mistral's last request was sent twice more by hand**, with the line inside the last result and as a `user` message after it. Both were taken, with the same three lines in answer.
* **A fault found, older than this work: `openai.reply` loses the text of an answer whose `content` is an array.** `mistral-large-4` sends
  `[{"type":"thinking",..},{"type":"text","text":".."}]`; the adapter read `content` only as a string, so `last.txt` was empty though the model had answered. Calls are
  not touched by it. Any answer in words from such a model was lost, and the conversation then holds an empty one.
  *Mended 2026-12-14: the `text` parts are joined and the others passed over, as the Anthropic adapter does. Tested on the shape above; not run against Mistral again.*

One task each: it shows that the line is taken and can be read, not that a model uses it.
