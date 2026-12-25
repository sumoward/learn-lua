-- Core: build a candidate from data, without changing the original.
local function add_item(current, name)
  local candidate = {}
  for i, item in ipairs(current) do
    candidate[i] = item
  end
  candidate[#candidate + 1] = name
  return candidate
end

-- Adapter: call a persistence callback before publishing the candidate.
-- The real adapter writes a temporary file in the destination directory,
-- then renames it over the original. It is single-writer, not a lock.
local function new_command(save)
  local current = {}
  return function(name)
    local candidate = add_item(current, name)
    local ok, err = save(candidate)
    if not ok then
      return nil, err
    end
    current = candidate
    return #current
  end
end

-- Simulate atomic replacement with a variable: publish the staged
-- snapshot in one step. This tests the contract, not filesystem behavior.
local disk, fail_rename = "", false
local add = new_command(function(candidate)
  local staged = table.concat(candidate, "\n")
  if fail_rename then
    return nil, "could not replace file"
  end
  disk = staged
  return true
end)

assert(add("milk") == 1 and disk == "milk")
fail_rename = true
local size, err = add("eggs")
assert(size == nil and err == "could not replace file" and disk == "milk")
fail_rename = false
assert(add("eggs") == 2 and disk == "milk\neggs")

-- Try: deliberately publish current before calling save. Which assertion
-- fails after retrying the write? How would a second writer complicate this?
print("ok - host adapter and persistence failures")
