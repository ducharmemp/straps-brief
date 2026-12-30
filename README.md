# straps-brief

Straps users can prepare a child task from selected transcript excerpts. **Inspect the preview before passing it to `spawn`.** The tool starts no child.

## Setup

Add this directory and Straps to Neovim's runtime path. If your plugin manager skips help tags, run `:helptags /path/to/straps-brief/doc` with the installed path. Verify that `:help straps-brief` opens the plugin help. After Straps setup, register the tool:

```lua
require('straps_brief').setup({ model = 'session' })
```

Use a model ID to select another model. Set `provider` to `openai`, `anthropic` or `llamacpp` to override the session provider. Set `models` to choose a model per provider, for example `{ openai = 'gpt-6-luna', anthropic = 'claude-sonnet-5-6', llamacpp = 'session' }`. Omit `model` when using `models` because `model` takes precedence. Omit both for local selection alone. Both modes register under the `net` capability. Check `registry_list` for `brief`.

## Prepare a review

Call `transcript_excise` without arguments to list blocks. Substitute current block numbers in these `brief` arguments:

```json
{
  "task": "Check cancellation against the requirement. Report any missed callback.",
  "mode": "local",
  "budget": 4096,
  "candidates": [
    {"block": 2, "label": "requirement"},
    {"block": 7, "label": "source", "start_line": 3, "end_line": 9}
  ]
}
```

Check the selection report for omitted requirements. Verify cited lines against current sources. Copy the approved preview into `spawn.task`. See `:help straps-brief` for accepted blocks and limits.

## Disclosure

**Model mode sends every candidate, including excerpts the preview omits.** Remove secrets before selecting ranges. Review the request before approving disclosure. The plugin does not redact output. Local mode makes no auxiliary request. A direct `brief` call records the preview in the calling session’s transcript. Model mode requires a parentless session.

## Tests

From this directory, run `bash tests/check.sh` with Straps in `../straps` or set `STRAPS_ROOT` to its absolute path. Compare the inversion count with the final passing count. Tests simulate the OpenAI transport.

## License

MIT, see `LICENSE`.
