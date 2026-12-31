local n = 0
local function check(value)
  n = n + 1
  if tonumber(vim.env.BRIEF_CF) == n then value = not value end
  if not value then error('brief assertion ' .. n .. ' failed') end
end
local cwd, isolated = vim.fn.getcwd(), vim.fn.tempname()
for _, key in ipairs({ 'HOME', 'XDG_CONFIG_HOME', 'XDG_DATA_HOME', 'XDG_STATE_HOME', 'XDG_CACHE_HOME' }) do
  vim.env[key] = isolated .. '/' .. key
  vim.fn.mkdir(vim.env[key], 'p')
end
vim.opt.rtp:prepend(cwd)
vim.opt.rtp:prepend(vim.env.STRAPS_ROOT or cwd .. '/../straps')
local straps = require('straps')
straps.setup({ render = false })
local brief, reg, state = require('straps_brief'), require('straps.registry'), require('straps.state')
brief.setup({ provider = 'openai', model = 'custom' })
local buf, other = state.new_session(), state.new_session()
local cancelled = false
local ctx = { bufnr = buf, cancelled = function() return cancelled end, on_cancel = function() end,
  await = function(start)
    local result
    start(function(value) result = value end)
    if not vim.wait(1000, function() return result ~= nil end, 5) then error('timeout') end
    return result
  end }
reg.ensure_scope(buf)
reg.set_active_scope(buf)
vim.b[buf].straps_provider = 'openai'
local lines = { '%%[straps:system]%%', 'hidden', '%%[straps:user]%%', 'Keep this', 'Exclude this',
  '%%[straps:assistant]%%', 'diagnosis', '%%[straps:tool_use]%% {"name":"read_file","id":"a"}', '{"path":"a.lua"}',
  '%%[straps:tool_use]%% {"name":"bash","id":"b"}', '{"command":"private"}', '%%[straps:tool_result]%% {"id":"b","is_error":true,"exit":1}',
  'exit code: 1', '%%[straps:tool_result]%% {"id":"a"}', '  3\treturn π', '%%[straps:user]%%', '[straps] notice',
  '%%[straps:tool_use]%% {"name":"brief","id":"c"}', '{}' }
state.replace_transcript(buf, lines)
state.replace_transcript(other, { '%%[straps:system]%%', '%%[straps:user]%%', 'other session' })
local args = { task = 'Review', mode = 'local', budget = 2000, candidates = {
  { block = 2, start_line = 1, end_line = 1, label = 'constraint' }, { block = 7 }, { block = 6, label = 'attempt' } } }
local function run(a) return reg.call('tool.brief', a or args, ctx) end
local function refused(reason, a)
  local ok, err = pcall(run, a)
  if ok or not tostring(err):find(reason, 1, true) then print(reason, ok, err) end
  check(not ok and tostring(err):find(reason, 1, true))
end
local out = run()
check(out:find('constraint block=2 lines=1-1 user\nKeep this', 1, true))
check(out:find('read_file call=4 path="a.lua"\n  3\treturn π', 1, true))
check(out:find('bash call=5 tool_error\nexit code: 1', 1, true))
check(not out:find('Exclude this'))
check(not out:find('private'))
check(out:find('#1') < out:find('#2'))
ctx.bufnr = other
refused('missing block')
local isolated_args = vim.deepcopy(args)
isolated_args.candidates = { { block = 2 } }
local isolated_out = run(isolated_args)
check(isolated_out:find('other session', 1, true))
check(not isolated_out:find('Keep this', 1, true))
check(reg.active_scope() == buf)
ctx.bufnr = buf
args.budget = #out
check(run() == out)
args.budget = #out - 1
check(run():find('3:size'))
check(not run():find('exit code'))
args.budget = 1
refused('exceed budget')
args.budget = 2000
local cap = straps.config.max_tool_result_bytes
straps.config.max_tool_result_bytes = #out - 1
check(run():find('3:size'))
straps.config.max_tool_result_bytes = 5
refused('exceed budget')
straps.config.max_tool_result_bytes = cap
local one = vim.deepcopy(args)
for _, pair in ipairs({ { 1, 'excluded' }, { 3, 'excluded' }, { 4, 'excluded' }, { 8, 'unavailable' }, { 12, 'missing' } }) do
  one.candidates = { { block = pair[1] } }
  refused(pair[2], one)
end
one.candidates = { { block = 3 } }
one.include_assistant = true
check(run(one):find('diagnosis'))
one.candidates[1].start_line = 2
refused('invalid line', one)
one.candidates[1].end_line = 2
local function replace(i, value)
  local copy = vim.deepcopy(lines)
  copy[i] = value
  state.replace_transcript(buf, copy)
end
replace(7, 'Assistant summary of archived assistant claims and tool evidence [straps-context:a]')
vim.api.nvim_buf_set_lines(buf, 7, 7, false, { 'summary' })
refused('unavailable', one)
for _, receipt in ipairs({ '[compacted: was 20]', '[excised]', '[straps-context:x] archived tool evidence' }) do
  replace(15, receipt)
  refused('unavailable')
end
replace(9, '{"_excised":true,"path":"a"}')
refused('invalid tool input')
replace(10, lines[8])
local read = vim.deepcopy(args)
read.candidates = { { block = 7 } }
refused('duplicate call', read)
replace(12, lines[14])
refused('duplicate result', read)
replace(8, '%%[straps:user]%%')
refused('orphan', read)
state.replace_transcript(buf, lines)
local call = reg.call
reg.call = function(name, ...)
  if name == 'fn.openai_api_key' then return 'fixture-key', 'env' end
  return call(name, ...)
end
local approved, answer, during, sent, model, requests = true, '[3,1]', nil, nil, nil, 0
require('straps.attention').prompt = function(_, _, fn) return fn() end
vim.fn.confirm = function() return approved and 2 or 1 end
require('straps.provider_transport').system = function(_, opts, exit)
  requests = requests + 1
  local body = vim.json.decode(opts.stdin)
  model, sent = body.model, body.input[1].content
  if during then during() end
  local message = { type = 'message', role = 'assistant', status = 'completed', content = { { type = 'output_text', text = answer } } }
  local event = { type = 'response.completed', response = { status = 'completed', output = { message } } }
  opts.stdout(nil, 'data: ' .. vim.json.encode(event) .. '\n\n')
  opts.stderr(nil, '\nSTRAPS_HTTP_STATUS:200\n')
  exit({ code = 0 })
  return { kill = function() end }
end
args.mode = 'model'
approved = false
refused('denied')
check(requests == 0)
approved = true
out = run()
check(model == 'custom')
check(not sent:find('diagnosis'))
check(not sent:find('private'))
check(not sent:find('Exclude this'))
check(vim.json.decode(sent).candidates[2].text == '  3\treturn π')
check(out:find('#3') < out:find('#1'))
check(out:find('2:skip'))
check(not out:find('a.lua', 1, true))
for _, raw in ipairs({ '[1,1]', '[4]', '[0]', '[1.2]', '["1"]', '[null]', '{}', 'text' }) do
  answer = raw
  refused('brief:')
end
answer = '[]'
check(run():find('1:skip 2:skip 3:skip'))
during = function() replace(4, 'changed') end
refused('session changed')
state.replace_transcript(buf, lines)
during = function() cancelled = true end
refused('session changed')
cancelled, during = false, nil
replace(4, string.rep('"\\', 5000))
refused('exceeds 32 KiB')
state.replace_transcript(buf, lines)
check(run():find('1:skip'))
brief.setup({ model = 'session' })
vim.b[buf].straps_openai_model = 'session-test'
run()
check(model == 'session-test')
local routes = { openai = 'luna', anthropic = 'sonnet', llamacpp = 'session' }
brief.setup({ models = routes })
run()
check(model == 'luna')
local request = require('straps.model_request')
local prepare, selected = request.prepare
request.prepare = function(_, resolve)
  selected = resolve()
  return { request = function() return '[]' end }
end
vim.b[buf].straps_provider = 'anthropic'
run()
check(selected.provider == 'anthropic' and selected.model == 'sonnet')
vim.b[buf].straps_provider = 'llamacpp'
vim.b[buf].straps_llamacpp_model = 'local-test'
run()
check(selected.provider == 'llamacpp' and selected.model == 'local-test')
brief.setup({ models = routes, provider = 'anthropic', model = 'explicit' })
run()
check(selected.provider == 'anthropic' and selected.model == 'explicit')
check(not pcall(brief.setup, { models = { unknown = 'x' } }))
check(not pcall(brief.setup, { models = { anthropic = 'bad id' } }))
check(not pcall(brief.setup, { models = false }))
request.prepare = prepare
vim.b[buf].straps_provider = 'openai'
brief.setup({ models = { anthropic = 'sonnet' } })
refused('reviewer options')
brief.setup()
local before = requests
refused('reviewer options')
check(requests == before)
vim.api.nvim_buf_set_lines(buf, 11, 11, false, { '%%[straps:assistant]%%' })
read.candidates[1].block = 8
check(run(read):find('read_file call=4', 1, true))
print('passed:' .. n)
