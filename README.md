# cancho-agent

A provider-neutral agent library for [cancho](../cancho): a conversation and tool model, adapters for the model APIs, and the decisions of the agent loop, all pure and tested without a model. Built first for `cancho-ota` (the group-trip service), and meant to be reused (`cancho-code` has its own copy of the transport it was taken from).

* `src/msg.cho` — the neutral conversation: a JSON array of `system`, `user`, `assistant` (with `calls`) and `tool` messages, kept as text so it can be stored and replayed; tool definitions; the helpers adapters share.
* `src/openai.cho` — OpenAI-compatible chat completions (llama.cpp's server, Ollama, vLLM, Mistral): a request from a conversation and tools, an answer read back.
* `src/anthropic.cho` — the Anthropic Messages API (system at the top, a turn's tool results together, `tool_use` blocks).
* `src/mock.cho` — a scripted model for tests (one assistant message per line, no network), `model.k_mock`.
* `src/mcp.cho`, `src/shell.cho`, `src/mcp_stdio.cho` — an MCP client over stdio (both eras of the protocol, a process per request); `bin/mcp_probe` lists a server's tools and calls one from a terminal.
* `src/agui.cho` — AG-UI events as SSE frames and a checker for their ordering rules (pure; no endpoint yet); `docs/protocol-notes-2026-11-07.md` is what the specs of AG-UI, A2A and A2UI said when read.
* `src/mcp_http.cho` — the same client over Streamable HTTP (JSON or event-stream answers, both eras, bearer header from the caller); fake-server checks only, `tests/mcp_http_check.sh`.
* `src/agent.cho` — what the loop decides after each answer: done, run the tools, too many steps, out of tokens, cut off; and the line that tells the model where its run stands.
* `src/transport.cho` — one HTTP POST over TLS or plain TCP (from cancho-code's `provider`), for the caller to carry a request.
* `bin/stage.cho`, `src/stage.cho` — one piece of work done by a model with tools, from a prompt file to the end: the loop run as a program, the tools from MCP servers the operator names (each with a prefix, read-only or not, and the few tools offered), bounds on steps and on money, the provider asked to keep the conversation between steps. `tests/stage_check.sh` runs it with the scripted model against cancho-tools' MCP server. Design section 9.
* `bin/live.cho`, `bin/live_tools.cho` — a question, and a tool round trip, against a real model (`scripts/live.sh`, opt-in, not in the normal tests).

`scripts/test.sh` runs the tests. Design and what is not built: `docs/design.md`.
