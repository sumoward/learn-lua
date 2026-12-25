-- A dense array uses consecutive integer keys starting at 1.
local items = { "milk", "eggs" }
items[#items + 1] = "bread"
assert(items[1] == "milk" and #items == 3)

-- A map uses meaningful keys. Use pairs, not #, to count a map's entries.
local aisles = { milk = "dairy", eggs = "dairy", bread = "bakery" }
local count = 0
for _ in pairs(aisles) do
  count = count + 1
end
assert(count == 3 and aisles.bread == "bakery")

-- GroceryList uses __index for methods; here it supplies a default field.
local defaults = { aisle = "general" }
local item = setmetatable({ name = "milk" }, { __index = defaults })
assert(rawget(item, "aisle") == nil and item.aisle == "general")
item.aisle = aisles.milk
assert(item.aisle == "dairy" and defaults.aisle == "general")
item.aisle = nil
assert(item.aisle == "general")

-- Try: add an item to each table. Where does # change? Add an assertion
-- showing that setting an item's field does not mutate its defaults.
print("ok - tables and metatables")
