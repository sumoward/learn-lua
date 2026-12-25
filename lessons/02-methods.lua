local List = {}
List.__index = List

-- A constructor does not receive self. Each call gets its own array.
function List.new()
  return setmetatable({ items = {} }, List)
end

function List:add(name)
  self.items[#self.items + 1] = name
end

local groceries = List.new()
local other = List.new()
groceries:add("milk")
List.add(groceries, "eggs") -- explicit self: same call as groceries:add("eggs")
assert(groceries.items[1] == "milk" and groceries.items[2] == "eggs")
assert(#other.items == 0)

-- Method lookup happens on the object first, then on List via __index.
function other:add(name)
  List.add(self, name:upper())
end
other:add("bread")
assert(other.items[1] == "BREAD" and groceries.add == List.add)

-- Try: write function List.count(self) and call it both ways. Then remove
-- the explicit self from the dot call and explain why the call fails.
print("ok - method dispatch")
