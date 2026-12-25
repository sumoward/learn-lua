-- The anchors ^ and $ require the whole line to match. %d is a digit,
-- %s is whitespace, and (.+) captures the remaining nonempty text.
-- These are Lua patterns, not PCRE: no | alternation or {n,m} repetition.
local function parse(line)
  local qty, name = line:match("^(%d+)x%s+(.+)$")
  if not qty or not name:find("%S") then
    return nil, "expected a quantity and a name"
  end
  qty = tonumber(qty)
  if qty < 1 or qty > 9007199254740991 then
    return nil, "quantity outside the safe integer range"
  end
  return { qty = qty, name = name }
end

local item, err = parse("2x oat milk")
assert(item and not err and item.qty == 2 and item.name == "oat milk")
local missing, message = parse("milk")
assert(missing == nil and message == "expected a quantity and a name")
local zero, range_error = parse("0x milk")
assert(zero == nil and range_error == "quantity outside the safe integer range")

-- Try: capture an optional @aisle in a second match, defaulting to
-- "general" when it is absent. Assert both forms, plus a malformed line.
print("ok - patterns and nil, err")
