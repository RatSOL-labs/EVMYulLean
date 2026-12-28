# Review of the Yul interpreter

RatSOL-labs, 2026-12-20. Fork state reviewed: `ratsol-v0.3` plus the fixes listed below.

Ratsol proves properties of the Yul that `solc` produces by running it on this interpreter, so the interpreter is part of what Ratsol trusts. A bug found earlier (`switch` executed every case and returned the default's error, fixed in `ratsol-v0.2`) showed that it can be wrong. This review looks for more of the same.

## Scope and method

Reviewed in full:

- `EvmYul/Yul/Interpreter.lean`: `exec`, `eval`, `evalArgs`, `loop`, `call`, `callDispatcher`, `execCall`, `execPrimCall`.
- `EvmYul/Yul/State.lean`, `EvmYul/Yul/StateOps.lean`: the Yul state, checkpoints, variable store.
- `EvmYul/Yul/YulNotation.lean`: the `<s ... >` notation. Until Ratsol has a Yul parser, Yul from `solc` enters Lean through this notation, so it is trusted too.
- The Yul cases of `step` in `EvmYul/Semantics.lean`, as far as the opcodes used by `solc`'s output for simple contracts.

Skimmed only: the `CALL`, `STATICCALL`, `DELEGATECALL` and `CALLCODE` branches of `primCall`. External calls are outside Ratsol's first supported subset.

Each suspicion was checked by running a small program on the interpreter and on the EVM. These programs became the differential test in [`ratsol-lean`](https://github.com/RatSOL-labs/ratsol-lean) (`difftest/`): 43 Yul programs at the time of this review (48 since `ratsol-v0.5`, which added five that revert with data), each compiled with `solc` from the exact text that the Lean side elaborates and run on the EVM (Foundry), comparing status, return data and storage, and since `ratsol-v0.5` revert data. Before the fixes below, 35 of 43 agreed; after them, 43 of 43. Bugs 1, 2 and 4 also have regression proofs in `ratsol-lean` (`test/RatsolTest/Semantics/`); bug 3 has `rfl` examples in the notation file.

## Bugs, fixed in this fork

| # | Where | Problem | Effect | Fix |
|---|---|---|---|---|
| 1 | `exec`, `.Block` | After `break`, `continue` or `leave`, the rest of the block still ran, on the checkpoint state. There a later `sstore` raised `StaticModeViolation` (the checkpoint's execution environment is the default one, with `perm = false`), `revert` or `return` still ended the call, and every variable read as 0. | Any code with statements after a jump in the same or an enclosing block: `if c { leave }` followed by more code in a function, `if c { break }` or `if c { continue }` followed by more code in a loop body. All of these are common in `solc` output. | A block returns as soon as a statement produces a checkpoint. |
| 2 | Notation, `switch` | A `switch` without `default` was translated as if it had `default { break }`. | When no case matched, the `break` left an enclosing loop early, or (outside a loop) produced a checkpoint that bug 1 then ran the following code on. `solc`'s function dispatcher is such a `switch`, followed by the `receive` and `fallback` code; a call with an unknown selector failed with `StaticModeViolation` instead of running `fallback`. | The default is empty. |
| 3 | Notation, builtin names | `stop`, `invalid`, `mstore8`, `mcopy`, `tload`, `tstore`, `log0`, `basefee`, `blobbasefee`, `blobhash`, `prevrandao` and `selfdestruct` have semantics in `step` but the notation did not know their names, so `stop()` became a call to a user function `stop` that does not exist (`MissingContractFunction`). | Every contract with `receive` or `fallback`, whose `solc` output ends those paths with `stop()`. | Names added. `create` and `create2` stay unnamed: they are not modelled for Yul. |
| 4 | `exec`, `.Switch` (fixed earlier, `ratsol-v0.2`) | Every case and the default ran eagerly, and the default's error was returned even when a case matched. | `switch` with a `default` that reverts or returns. | Only the first matching case, or the default, runs. |

Bugs 1 and 2 did not change any earlier Ratsol result: the Owner example's dispatcher has only `revert(0, 0)` after its `switch`, and `revert` happened to give the right answer on the checkpoint state. A contract with `receive` and `fallback` (the Receiver example in `ratsol-examples`) passes 2 of its 8 scenarios before the fixes and 8 of 8 after.

## Behaviour that is correct, or a limitation to state

| # | Observation | Assessment |
|---|---|---|
| 5 | Return variables of a function are not put in the variable store when the call starts. Reading one before it is assigned (as in `r := add(r, 1)`) goes through `getElem!`, which yields the default 0 (and prints a panic message in compiled code). | Correct value: Yul initialises return variables to 0. Fragile, because it relies on the default of a failed lookup. Not changed. |
| 6 | The variable store is flat within one function call: a variable declared in an inner block stays in the store after the block ends. | Not observable for valid Yul, which forbids shadowing and use outside the declaring scope. A function call starts with an empty store and restores the caller's afterwards, as it should. |
| 7 | The AST has no separate assignment: `x := e` and `let x := e` both become `Stmt.Let`. | Same behaviour for valid Yul. A Yul printer cannot tell them apart, so tools that print Yul must track declared names. |
| 8 | `Revert` carried no data (until `ratsol-v0.5`). | Revert data (error strings, custom errors, `Panic(uint256)` codes) was not modelled, so a theorem could say that a call reverts, not why. Since `ratsol-v0.5`, `Exception.Revert` carries the bytes `revert(p, s)` returns, as the EVM does; the differential test compares them with the EVM's revert data. |
| 9 | `invalid()` ends in `InvalidInstruction`, not `Revert`. | On the EVM both undo the call. Statements about failure must cover both. |
| 10 | Arguments are evaluated right to left. | Correct (Yul specification; checked against the EVM, including nested calls with side effects). |
| 11 | `for` has no initialiser in the AST, and the notation accepts only `for {}`. | `solc`'s optimizer step `ForLoopInitRewriter` moves initialisers in front of the loop, but Yul without that step can have them. A Yul parser must do the same rewrite or reject a non-empty initialiser. |
| 12 | The notation accepts only number literals: no string literals, no `true`/`false`. | `solc` emits string literals in Yul for revert reasons, for example with `require(c, "message")`. A Yul parser must support them. |
| 13 | User functions are looked up in the code stored in the account of `codeOwner`, while the dispatcher comes from `executionEnv.code`. | Consistent as long as both hold the same contract, which the conformance and Ratsol harnesses ensure. |
| 14 | `gas()` returns the state's `gasAvailable`; gas is not modelled. | Known limitation (see README). |
| 15 | No other eager evaluation of the kind that caused bug 4 remains: `if`, `switch` and `for` evaluate only the branch they take. `execSwitchCases`, the old eager helper, is no longer used. | — |

## Creation code (since `ratsol-v0.6`)

A contract's creation code reads its own bytes, which the Yul semantics did not model: `code` in the execution environment is the program as an AST. `solc`'s creation code uses `datasize` and `dataoffset` to find the runtime object inside the creation bytecode, `datacopy` or `codecopy` to copy it to memory, and `codesize` and `codecopy` to read the constructor arguments, which follow the creation bytecode. Before this change `codesize` and `codecopy` were defined for the EVM only, and the data builtins did not exist; in Yul all of them fell through to `step`'s default.

| Builtin | Meaning now |
|---|---|
| `codesize()` | Length of `executionEnv.codeBytes`. |
| `codecopy(t, f, l)`, `datacopy(t, f, l)` | Copy `l` bytes of `executionEnv.codeBytes` from `f` to memory at `t`, zero-padded past the end, as `CODECOPY` does on the EVM (`SharedState.yulCodeCopy`). |
| `datasize(name)`, `dataoffset(name)` | Size and offset of the object called `name` in `executionEnv.dataObjects`. A name with no object is `InvalidArguments`. |

`codeBytes` and `dataObjects` are new fields of `ExecutionEnv`, empty by default; EVM code ignores them. The data builtins are a new constructor, `Operation.YulData`, that exists for Yul only, so the EVM side is unchanged. Names are compared as the word a Yul string literal denotes (its bytes, left-aligned), because Yul literals are words in this AST; an object name longer than 32 bytes cannot be named.

What the semantics cannot check is that `codeBytes` and `dataObjects` describe the code being run: they are numbers chosen by `solc`'s assembler. A harness that runs creation code must supply them, for example from the same `solc` output as the Yul. `test₆` and `test₇` in `EvmYul/Yul/YulSemanticsTests/Main.lean` run a small program of this shape; both fail on the semantics before this change.

## Immutables (since `ratsol-v0.7`)

The value of an `immutable` is a part of the runtime code. `solc` compiles `loadimmutable(name)` into a `PUSH32` of 32 zero bytes, a placeholder, and `setimmutable(offset, name, value)` in the creation code into writes of the value over each placeholder of that name, in the copy of the runtime code that starts at `offset` in memory. The creation code then returns that copy. Before this change neither builtin existed here.

| Builtin | Meaning now |
|---|---|
| `setimmutable(offset, name, value)` | Sets `name` to `value` in `executionEnv.immutables`. Memory does not change, and `offset` is not used. |
| `loadimmutable(name)` | The value of `name` in `executionEnv.immutables`; 0 if it has none, as the placeholder. |

`immutables` is a new field of `ExecutionEnv`, empty by default; EVM code ignores it. Names are words, as those of data objects.

So a deployment here gives the runtime code with its placeholders, in the return data, and the values next to it, in the environment of the final state; a call of the runtime code has to be given these values. On the EVM the two are one byte string. The placeholders' positions are chosen by `solc`'s assembler (`immutableReferences` in its output), and the differential test in `ratsol-lean` writes the values at these positions and compares the result with the code the EVM deploys. The one program that could tell the difference is creation code that reads its copy of the runtime code after `setimmutable`, which `solc` does not write: it returns the copy right away. `test₈` and `test₉` in `EvmYul/Yul/YulSemanticsTests/Main.lean` run both builtins.

## Not covered

- External calls (`call`, `staticcall`, `delegatecall`, `callcode`) and `create`/`create2`: outside the first supported subset; not reviewed in depth and not in the differential test. Running creation code, as above, does not need `create`: the harness runs it as a call.
- Logs: only the notation names were checked.
- The EVM bytecode interpreter: it is exercised by the Ethereum conformance tests (`Conform/`) instead.
