# Learning Notes

1. Read the [lesson index](https://github.com/sumoward/learn-lua/blob/master/lessons/README.md).
   Run the first two scripts. Add an item to an array and a field to a map;
   then rewrite a colon call as a dot call with explicit `self`.
2. In the pattern lesson, add an optional aisle. Predict which examples
   return an item and which return `nil, err`; add assertions before
   changing the parser.
3. In the fake-clock lesson, jump past the deadline instead of landing
   exactly on it. Check that completion is emitted once, even if the
   caller polls again.
4. In the coroutine lesson, predict each `resume` result and inspect the
   coroutine's status. Both `yield` and `return` produce a value, but only
   `yield` lets the coroutine continue later.
5. In the adapter lesson, make the simulated rename fail. Explain why
   retrying should not add the same grocery twice. Compare it with the
   [real editor integration tests](https://github.com/sumoward/learn-lua/blob/master/tests/nvim_test.lua).

For a capstone, use the [core tests](https://github.com/sumoward/learn-lua/blob/master/tests/run.lua)
as a model. Add a test that mixes grocery commands with hand-edited
checkbox rows, then explain why loading a file and adding an item have
different duplicate-handling rules.
