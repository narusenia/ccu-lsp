-- Checks every REQ-FEAT-001 feature in headless Neovim, on test/fixtures/sample
-- and on a standard library file. Run with `mise run check:nvim`.
-- Env: CCU_BIN (server binary), CCU_ROOT (repository root), CCU_STDLIB (lib/std).

local bin, root, stdlib = vim.env.CCU_BIN, vim.env.CCU_ROOT, vim.env.CCU_STDLIB
local results, failed = {}, 0

local function check(name, ok, detail)
  if not ok then failed = failed + 1 end
  table.insert(results, (ok and "PASS " or "FAIL ") .. name .. (detail and ("  (" .. detail .. ")") or ""))
end

vim.lsp.config("ccu_lsp", {
  cmd = { bin },
  filetypes = { "c3" },
  root_markers = { "project.json", ".git" },
})
vim.lsp.enable("ccu_lsp")

local function client()
  vim.wait(10000, function() return #vim.lsp.get_clients({ bufnr = 0, name = "ccu_lsp" }) > 0 end)
  return vim.lsp.get_clients({ bufnr = 0, name = "ccu_lsp" })[1]
end

-- Position of the `nth` character of the first occurrence of `text`.
local function pos_of(text, nth)
  for l, line in ipairs(vim.api.nvim_buf_get_lines(0, 0, -1, false)) do
    local s = line:find(text, 1, true)
    if s then return { line = l - 1, character = s - 1 + (nth or 0) } end
  end
  error("not found: " .. text)
end

local function request(c, method, pos, context)
  local params = { textDocument = vim.lsp.util.make_text_document_params(0), position = pos, context = context }
  local r = c:request_sync(method, params, 5000, 0)
  return r and r.result
end

local function definition_file(c, pos)
  local r = request(c, "textDocument/definition", pos) or {}
  if r.uri then r = { r } end
  return r[1] and vim.uri_to_fname(r[1].uri) or "none"
end

local function hover_text(c, pos)
  local r = request(c, "textDocument/hover", pos)
  return r and r.contents and r.contents.value or ""
end

-- The label of the first signature and the active parameter's label, or "none".
local function signature(c, pos)
  local r = request(c, "textDocument/signatureHelp", pos)
  if not (r and r.signatures and r.signatures[1]) then return "none", "none" end
  local sig = r.signatures[1]
  local param = r.activeParameter and sig.parameters[r.activeParameter + 1]
  return sig.label, param and param.label or "none"
end

local function labels(c, pos)
  local r = request(c, "textDocument/completion", pos) or {}
  local set = {}
  for _, item in ipairs(r.items or r) do set[item.label] = true end
  return set
end

-- Types `text` as a new line after line `after` (0-based) and returns the cursor position at its end.
local function type_line(after, text)
  vim.api.nvim_buf_set_lines(0, after + 1, after + 1, false, { text })
  vim.wait(600)
  return { line = after + 1, character = #text }
end

local function remove_line(line)
  vim.api.nvim_buf_set_lines(0, line, line + 1, false, {})
  vim.wait(600)
end

-- Sample project
vim.cmd("cd " .. root .. "/test/fixtures/sample")
vim.cmd("edit src/main.c3")
local c = client()
check("sample: server attaches", c ~= nil)
if c then
  vim.wait(5000)   -- c3c runs on open
  check("sample: no diagnostics on a clean file", #vim.diagnostic.get(0) == 0, #vim.diagnostic.get(0) .. " found")

  local p = type_line(5, "\tint 5;")
  vim.wait(3000, function() return #vim.diagnostic.get(0) > 0 end)
  local d = vim.diagnostic.get(0)[1]
  check("sample: syntax error published on change", d ~= nil and d.lnum == p.line, d and (d.lnum + 1 .. ":" .. d.message) or "none")
  remove_line(p.line)
  vim.wait(3000, function() return #vim.diagnostic.get(0) == 0 end)
  check("sample: syntax error cleared", #vim.diagnostic.get(0) == 0)

  p = type_line(6, "\tc.aera();")
  vim.wait(3000, function() return #vim.diagnostic.get(0) > 0 end)
  d = vim.diagnostic.get(0)[1]
  check("sample: unknown member reported without saving", d ~= nil and d.message:find("Circle.aera", 1, true) ~= nil, d and d.message or "none")
  remove_line(p.line)
  vim.wait(3000, function() return #vim.diagnostic.get(0) == 0 end)

  vim.api.nvim_buf_set_lines(0, 6, 7, false, { "\tString a = c.area();" })
  vim.cmd("silent write")
  vim.wait(8000, function() return #vim.diagnostic.get(0) > 0 end)
  d = vim.diagnostic.get(0)[1]
  check("sample: c3c type error published on save", d ~= nil and d.lnum == 6, d and (d.lnum + 1 .. ":" .. d.col + 1 .. " " .. d.message) or "none")
  vim.api.nvim_buf_set_lines(0, 6, 7, false, { "\tdouble a = c.area();" })
  vim.cmd("silent write")
  vim.wait(8000, function() return #vim.diagnostic.get(0) == 0 end)
  check("sample: c3c error cleared on save", #vim.diagnostic.get(0) == 0)

  local syms = request(c, "textDocument/documentSymbol", nil) or {}
  local names = {}
  for _, s in ipairs(syms) do table.insert(names, s.name) end
  check("sample: document symbols", table.concat(names, ",") == "sample,main", table.concat(names, ","))

  check("sample: definition of an imported type", definition_file(c, pos_of("Circle")):match("shapes%.c3$") ~= nil)
  check("sample: definition of a method", definition_file(c, pos_of("area", 1)):match("shapes%.c3$") ~= nil)
  local cp = pos_of("Circle")
  local st = {}
  vim.wait(3000, function()
    st = vim.lsp.semantic_tokens.get_at_pos(0, cp.line, cp.character) or {}
    return #st > 0
  end)
  check("sample: semantic token of an imported type", st[1] ~= nil and st[1].type == "struct", st[1] and st[1].type or "none")
  check("sample: definition into the standard library", definition_file(c, pos_of("printfn", 1)):match("/lib/std/io/") ~= nil)
  local h = hover_text(c, pos_of("area", 1))
  check("sample: hover shows signature and doc", h:find("fn double Circle.area", 1, true) ~= nil and h:find("The area of the circle.", 1, true) ~= nil)
  local label, param = signature(c, pos_of(", a", 2))
  check("sample: signature help in a standard library call", label:find("printfn", 1, true) ~= nil and param == "args...", label .. " / " .. param)

  local refs = request(c, "textDocument/references", pos_of("area", 1), { includeDeclaration = true })
  check("sample: references across files", refs ~= nil and #refs == 2, refs and #refs .. " found" or "none")

  local rp = { textDocument = vim.lsp.util.make_text_document_params(0), position = pos_of("area", 1), newName = "surface" }
  local rn = c:request_sync("textDocument/rename", rp, 5000, 0)
  local files = 0
  for _ in pairs(rn and rn.result and rn.result.changes or {}) do files = files + 1 end
  check("sample: rename across files", files == 2, files .. " files")

  local ws = c:request_sync("workspace/symbol", { query = "circl" }, 5000, 0)
  ws = ws and ws.result or {}
  check("sample: workspace symbols", #ws == 1 and ws[1].name == "Circle", #ws .. " found")

  p = type_line(7, "\tshapes::")
  check("sample: completion after path::", labels(c, p)["Circle"] == true)
  remove_line(p.line)
  p = type_line(7, "\tc.")
  local l = labels(c, p)
  check("sample: completion of members", l["radius"] == true and l["area"] == true)
  remove_line(p.line)
  p = type_line(7, "\tio::print")
  check("sample: completion from the standard library", labels(c, p)["printn"] == true)
  remove_line(p.line)
  p = type_line(7, "\tre")
  check("sample: completion of keywords", labels(c, p)["return"] == true)
  remove_line(p.line)
  vim.cmd("silent edit!")
end

-- Standard library
vim.cmd("cd " .. stdlib)
vim.cmd("edit collections/list.c3")
c = client()
check("stdlib: server attaches", c ~= nil)
if c then
  vim.wait(2000)
  local errors = vim.diagnostic.get(0, { severity = vim.diagnostic.severity.ERROR })
  check("stdlib: no syntax errors", #errors == 0, #errors .. " found")
  local syms = request(c, "textDocument/documentSymbol", nil) or {}
  check("stdlib: document symbols", #syms > 50, #syms .. " symbols")
  local pos = pos_of("fn void List.push(", 13)
  check("stdlib: definition", definition_file(c, pos):match("list%.c3$") ~= nil)
  check("stdlib: hover", hover_text(c, pos):find("List.push", 1, true) ~= nil)
  local t0 = vim.uv.hrtime()
  local refs = request(c, "textDocument/references", pos, { includeDeclaration = false })
  local ms = math.floor((vim.uv.hrtime() - t0) / 1e6)
  check("stdlib: references", refs ~= nil and #refs > 10, (refs and #refs or 0) .. " found in " .. ms .. " ms")
  local ws = c:request_sync("workspace/symbol", { query = "printf" }, 5000, 0)
  ws = ws and ws.result or {}
  local has = false
  for _, s in ipairs(ws) do if s.name == "printfn" then has = true end end
  check("stdlib: workspace symbols", has, #ws .. " found")
  local t1 = vim.uv.hrtime()
  local hp = { textDocument = vim.lsp.util.make_text_document_params(0), range = { start = { line = 0, character = 0 }, ["end"] = { line = vim.api.nvim_buf_line_count(0), character = 0 } } }
  local hr = c:request_sync("textDocument/inlayHint", hp, 5000, 0)
  local hms = math.floor((vim.uv.hrtime() - t1) / 1e6)
  local hn = hr and hr.result and #hr.result or 0
  check("stdlib: inlay hints", hn > 10, hn .. " hints in " .. hms .. " ms")
  local folds = request(c, "textDocument/foldingRange", nil) or {}
  check("stdlib: folding ranges", #folds > 50, #folds .. " ranges")
  local t2 = vim.uv.hrtime()
  local sr = request(c, "textDocument/semanticTokens/full", nil)
  local sms = math.floor((vim.uv.hrtime() - t2) / 1e6)
  local sn = sr and sr.data and #sr.data / 5 or 0
  check("stdlib: semantic tokens", sn > 500, sn .. " tokens in " .. sms .. " ms")
  local p = type_line(pos.line + 1, "\tself.")
  check("stdlib: completion of self members", labels(c, p)["size"] == true)
  remove_line(p.line)
  p = type_line(pos.line + 1, "\tself.push(")
  local label, param = signature(c, p)
  check("stdlib: signature help of a method", label:find("List.push", 1, true) ~= nil and param == "Type element", label .. " / " .. param)
  remove_line(p.line)
  vim.cmd("silent edit!")
end

for _, r in ipairs(results) do io.stdout:write(r .. "\n") end
io.stdout:write(#results - failed .. " passed, " .. failed .. " failed\n")
vim.cmd(failed == 0 and "qa!" or "cquit!")
