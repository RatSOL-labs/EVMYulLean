> **Unofficial fork.** This is RatSOL-labs' fork of [NethermindEth/EVMYulLean](https://github.com/NethermindEth/EVMYulLean), based on upstream commit [`047f630`](https://github.com/NethermindEth/EVMYulLean/commit/047f63070309f436b66c61e276ab3b6d1169265a), which is licensed under the Apache License 2.0 (see [`license.txt`](license.txt)). It is not affiliated with or endorsed by Nethermind. It serves as the pinned Yul/EVM semantics for [RatSOL](https://ratsol.dev): [`ratsol-lean`](https://github.com/RatSOL-labs/ratsol-lean) requires it by a `ratsol-v*` tag. Files changed by RatSOL-labs carry a notice saying so, and all changes can be reviewed as the diff against the tag `upstream-047f630`.
>
> The fork builds with Lean and Mathlib v4.37.1 (upstream uses v4.22.0). Because Batteries moved `RBMap` and `RBSet` out, they now come from [batteries-recycling](https://github.com/leanprover-community/batteries-recycling) (same code, namespace `RBTree`). Only the conformance runner (`lake test`, `lake exe conform`) fetches the `EthereumTests` submodule, into this repository, so building the library, or a package that requires this one, leaves the submodule alone. The C code of SHA-256 and keccak256, which upstream's build clones, is in [`third_party`](third_party/README.md), so a build always compiles the same code.
>
> Fixes to the Yul semantics and its `<s ... >` notation (`switch` runs only the matching case; a block stops at `break`, `continue` and `leave`; a `switch` without `default` gets an empty default; more builtins are named) are described in [`docs/INTERPRETER-REVIEW.md`](docs/INTERPRETER-REVIEW.md). Yul `revert` keeps its revert data in `Exception.Revert`, as the EVM does. Yul's `codesize`, `codecopy`, `datasize`, `dataoffset` and `datacopy` read the bytes and data objects of the code being run from the execution environment (`codeBytes`, `dataObjects`), so creation code (constructors) runs. `setimmutable` and `loadimmutable` set and read the values of a contract's immutables, which the environment holds by name (`immutables`). Results of the Ethereum conformance tests on this fork are in [`docs/CONFORMANCE.md`](docs/CONFORMANCE.md).

This repository contains a formal model of the EVM and Yul in Lean 4.
Where applicable, the underlying EVM primops are used directly by the Yul model.

Everything here is work in progress and is therefore subject to change.

# Requirements
- [elan](https://github.com/leanprover/elan), which installs the Lean version in `lean-toolchain`, and a C compiler
- For the conformance tests, Python 3 with these packages: coincurve, typing-extensions, pycryptodome, eth-typing, py-ecc

# Building
```
lake exe cache get   # first time only: downloads the Mathlib build cache
lake build
```

# Project structure

## Primops
The `Operation` describing all of the primitive operations:
```
EvmYul/Operations.lean
```

The semantic function `primCall` associated with the ADT:
```
EvmYul/Yul/PrimOps.lean
```

## EVM
The model of the EVM state `EVM.State`:
```
EvmYul/EVM/State.lean
```

The semantic function `step`:
```
EvmYul/EVM/Semantics.lean
```

## Yul
The ADT `Stmt` mutually defined with `Expr` and `FunctionDefinition` describing Yul:
```
EvmYul/Yul/Ast.lean
```

The model of the Yul state `YUL.State`:
```
EvmYul/Yul/State.lean
```

The semantic function `exec` mutually defined with `eval` (and some misc. functions):
```
EvmYul/Yul/Interpreter.lean
```

## Conformance testing
A git submodule with EVM conformance tests is in:
```
EthereumTests/
```

The test running infrastructure can be found in:
```
Conform/
```

To execute conformance tests run:
```
lake test -- <NUM_THREADS> 2> out_discard.txt
```
where `<NUM_THREADS>` is the number of threads running conformance tests in parallel. Note that the default is `1`.
We recommend redirecting `stderr` into a file to not pollute the output.

If the `EthereumTests` submodule is not checked out yet, building the runner fetches it first, at the pinned commit and without history (`git submodule update --init --depth 1 EthereumTests`, about 648 MB).

# Yul semantics tests

To execute the Yul semantics tests run:

`lake exe yulSemanticsTests`

These tests are defined in `EvmYul/Yul/YulSemanticsTests/Main.lean`.

# Hash tests

`lake exe hashTests` checks the C implementations of SHA-256 and keccak256 in [`third_party`](third_party/README.md) against known answers.

# Limitations of the Yul semantics

## Fallback function from receiving ether

- We do not run the fallback function of a smart contract when it receives ether, such as being a recipient of ether in a `SELFDESTRUCT` of another contract.

## Gas

- We do not model gas in the Yul semantics, no fee is deducted.

## Create

- We do not model `create` or `create2` because Yul code is not stored as bytecode, and so we cannot properly model `create` or `create2` without some mechanism for correctly decompiling bytecode into Yul code, so we do not model this.
- This case is caught by the `_` in the match statement in `EvmYul/Semantics.lean` and returns `default`.
- Instead of creating contracts, they should be manually included in the modelled blockchain state, in the `accountMap`. See `EvmYul/Yul/YulSemanticsTests/README.md` for more information on how to include custom Solidity contracts in the modelled blockchain state.

## EXTCODESIZE

- Not modelled, the current semantics raise an error. Solidity checks `extcodesize` and so generated Yul will not be able to call other contracts without removing or editing these `extcodesize` checks (manually).
- In `EvmYul/Yul/YulSemanticsTests/Main.lean` we manually changed `let _1 := extcodesize( 2)` to `let _1 := 1` in `fun_testStoreAndRetrieveExternal`.

## Other contract code related opcodes not modelled
- We also do not model `EXTCODEHASH` and `EXTCODECOPY` for similar reasons to not modelling `EXTCODESIZE`.
- These cases are caught by the `_` in the match statement in `EvmYul/Semantics.lean` and return `default`.
- `CODESIZE` and `CODECOPY` are modelled in this fork: they read the bytes in the execution environment (`codeBytes`), which whoever runs the code must supply (see [`docs/INTERPRETER-REVIEW.md`](docs/INTERPRETER-REVIEW.md)).

## SELFDESTRUCT

- Halting for `SELFDESTRUCT` is not implemented and the semantics for `SELFDESTRUCT` have limitations, such as not triggering the fallback function in a contract that is the recipient of the ether from the contract that self-destructs. We may remove the semantics for `SELFDESTRUCT` once its status changes from deprecated to not being supported.