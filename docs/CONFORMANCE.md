# Conformance with the Ethereum tests

RatSOL-labs, 2026-12-20. Fork state of the full run: `ratsol-v0.3` with the runner's `nproc` fallback and full test paths in the logs (the Yul fixes on the same branch do not touch the EVM interpreter). The RIPEMD-160 and expected-failure fixes below came after the full run.

## What this tests, and what it does not

`lake test` runs the EVM **bytecode** interpreter (`EvmYul/EVM/`) on the Ethereum blockchain tests in the `EthereumTests` submodule and compares the resulting state with the expected one. The Yul interpreter (`EvmYul/Yul/Interpreter.lean`) reuses the same primitive operations (`step`, arithmetic, memory, storage, precompiles), so this also checks them as Yul sees them. It does **not** check the Yul interpreter's own control flow (`exec`, `eval`, `loop`, function calls), nor the `<s ... >` notation. Those are covered by the review in [`INTERPRETER-REVIEW.md`](INTERPRETER-REVIEW.md) and by the differential test against the EVM in [`ratsol-lean`](https://github.com/RatSOL-labs/ratsol-lean) (`difftest/`).

## Setup

- Tests: submodule `EthereumTests` at the commit this repository pins, `08839f5` ("refill all tests with cancun only", 2024-06-12), fetched with `git submodule update --init --depth 1 EthereumTests` (648 MB). Building `conform` runs this command when the submodule is not checked out.
- Only `Cancun` tests run (the runner skips other networks): 22,332 tests in `BlockchainTests` (GeneralStateTests 21,758, ValidBlocks 443, InvalidBlocks 131). `TransitionTests` has no Cancun test.
- Runner: `lake exe conform 8` (the same as `lake test -- 8`, 8 threads), in three phases as in `Conform/Main.lean`: everything except performance tests, then `VMTests/vmPerformance`, then seven tests scheduled on their own.
- Machine: macOS, Apple silicon, 10 cores. The precompiles and the state root are computed by the Python scripts in `EvmYul/EllipticCurvesPy`, with Python 3.9 and `coincurve`, `pycryptodome`, `py_ecc`, `eth-typing`, `typing-extensions` in a virtual environment (`coincurve` did not build on Python 3.14). Wall time: 2 h 2 min, most of it spent starting a Python process for each state root.
- Summary per category: `python3 Conform/summary.py` reads the logs `tests_1.txt` to `tests_3.txt`.

## Result

**22,330 of 22,332 tests pass.** The two failures are the ones `Conform/Main.lean` already lists as expected to fail:

- `invalid_block_blob_count` (blobs per transaction above the limit): `TransactionException.TYPE_3_TX_BLOB_COUNT_EXCEEDED`.
- `GasUsedHigherThanBlockGasLimitButNotWithRefundsSuicideLast_Cancun`: `TransactionException.GAS_ALLOWANCE_EXCEEDED`.

Both are about block and transaction validation, not about executing EVM code.

The runner did not recognise these two as expected: it recorded failures by test name, while `ExpectedToFail` lists them as `file.json[test]`, so it exited with 1 whenever any test failed. Failures are now recorded in the list's form. On a small test tree, the two expected failures alone now give exit code 0, and one more failure gives 1.

The first run passed 22,297 tests. 33 more failed because the RIPEMD-160 helper (`EvmYul/EllipticCurvesPy/rip160.py`) loaded `libssl.so`, which does not exist on macOS, so every call to the RIPEMD-160 precompile returned a wrong result. This was an environment problem in the helper, not in the semantics. After making that load conditional, the 33 tests were run again on their own and all passed. No test was discarded as unparsable.

## By category

Bold marks a category where not all tests passed.

| Category | Tests | Passed, first run | Passed after the RIPEMD-160 fix |
|---|---:|---:|---:|
| GeneralStateTests/Cancun | 189 | 189 | 189 |
| GeneralStateTests/Pyspecs | 1545 | **1544** | **1544** |
| GeneralStateTests/Shanghai | 27 | 27 | 27 |
| GeneralStateTests/VMTests | 651 | 651 | 651 |
| GeneralStateTests/stArgsZeroOneBalance | 96 | 96 | 96 |
| GeneralStateTests/stAttackTest | 2 | 2 | 2 |
| GeneralStateTests/stBadOpcode | 4251 | 4251 | 4251 |
| GeneralStateTests/stBugs | 9 | 9 | 9 |
| GeneralStateTests/stCallCodes | 86 | 86 | 86 |
| GeneralStateTests/stCallCreateCallCodeTest | 56 | 56 | 56 |
| GeneralStateTests/stCallDelegateCodesCallCodeHomestead | 58 | 58 | 58 |
| GeneralStateTests/stCallDelegateCodesHomestead | 58 | 58 | 58 |
| GeneralStateTests/stChainId | 2 | 2 | 2 |
| GeneralStateTests/stCodeCopyTest | 2 | 2 | 2 |
| GeneralStateTests/stCodeSizeLimit | 9 | 9 | 9 |
| GeneralStateTests/stCreate2 | 191 | **190** | 191 |
| GeneralStateTests/stCreateTest | 209 | 209 | 209 |
| GeneralStateTests/stDelegatecallTestHomestead | 33 | 33 | 33 |
| GeneralStateTests/stEIP150Specific | 25 | 25 | 25 |
| GeneralStateTests/stEIP150singleCodeGasPrices | 450 | 450 | 450 |
| GeneralStateTests/stEIP1559 | 1845 | 1845 | 1845 |
| GeneralStateTests/stEIP158Specific | 8 | 8 | 8 |
| GeneralStateTests/stEIP2930 | 140 | 140 | 140 |
| GeneralStateTests/stEIP3607 | 12 | 12 | 12 |
| GeneralStateTests/stExample | 39 | 39 | 39 |
| GeneralStateTests/stExtCodeHash | 69 | 69 | 69 |
| GeneralStateTests/stHomesteadSpecific | 5 | 5 | 5 |
| GeneralStateTests/stInitCodeTest | 22 | 22 | 22 |
| GeneralStateTests/stLogTests | 46 | 46 | 46 |
| GeneralStateTests/stMemExpandingEIP150Calls | 14 | 14 | 14 |
| GeneralStateTests/stMemoryStressTest | 82 | 82 | 82 |
| GeneralStateTests/stMemoryTest | 578 | 578 | 578 |
| GeneralStateTests/stNonZeroCallsTest | 24 | 24 | 24 |
| GeneralStateTests/stPreCompiledContracts | 960 | 960 | 960 |
| GeneralStateTests/stPreCompiledContracts2 | 248 | **236** | 248 |
| GeneralStateTests/stQuadraticComplexityTest | 34 | 34 | 34 |
| GeneralStateTests/stRandom | 310 | 310 | 310 |
| GeneralStateTests/stRandom2 | 221 | 221 | 221 |
| GeneralStateTests/stRecursiveCreate | 2 | 2 | 2 |
| GeneralStateTests/stRefundTest | 26 | 26 | 26 |
| GeneralStateTests/stReturnDataTest | 273 | 273 | 273 |
| GeneralStateTests/stRevertTest | 271 | 271 | 271 |
| GeneralStateTests/stSLoadTest | 1 | 1 | 1 |
| GeneralStateTests/stSStoreTest | 475 | 475 | 475 |
| GeneralStateTests/stSelfBalance | 42 | 42 | 42 |
| GeneralStateTests/stShift | 42 | 42 | 42 |
| GeneralStateTests/stSolidityTest | 23 | **22** | 23 |
| GeneralStateTests/stSpecialTest | 22 | 22 | 22 |
| GeneralStateTests/stStackTests | 375 | 375 | 375 |
| GeneralStateTests/stStaticCall | 478 | **468** | 478 |
| GeneralStateTests/stStaticFlagEnabled | 34 | **25** | 34 |
| GeneralStateTests/stSystemOperationsTest | 83 | 83 | 83 |
| GeneralStateTests/stTimeConsuming | 5190 | 5190 | 5190 |
| GeneralStateTests/stTransactionTest | 260 | 260 | 260 |
| GeneralStateTests/stTransitionTest | 6 | 6 | 6 |
| GeneralStateTests/stWalletTest | 46 | 46 | 46 |
| GeneralStateTests/stZeroCallsRevert | 16 | 16 | 16 |
| GeneralStateTests/stZeroCallsTest | 24 | 24 | 24 |
| GeneralStateTests/stZeroKnowledge | 944 | 944 | 944 |
| GeneralStateTests/stZeroKnowledge2 | 519 | 519 | 519 |
| InvalidBlocks/bc4895-withdrawals | 15 | 15 | 15 |
| InvalidBlocks/bcBlockGasLimitTest | 2 | **1** | **1** |
| InvalidBlocks/bcEIP1559 | 10 | 10 | 10 |
| InvalidBlocks/bcEIP3675 | 1 | 1 | 1 |
| InvalidBlocks/bcInvalidHeaderTest | 22 | 22 | 22 |
| InvalidBlocks/bcMultiChainTest | 1 | 1 | 1 |
| InvalidBlocks/bcStateTests | 24 | 24 | 24 |
| InvalidBlocks/bcUncleHeaderValidity | 25 | 25 | 25 |
| InvalidBlocks/bcUncleSpecialTests | 9 | 9 | 9 |
| InvalidBlocks/bcUncleTest | 22 | 22 | 22 |
| ValidBlocks/bcBlockGasLimitTest | 4 | 4 | 4 |
| ValidBlocks/bcEIP1153-transientStorage | 3 | 3 | 3 |
| ValidBlocks/bcEIP1559 | 9 | 9 | 9 |
| ValidBlocks/bcEIP3675 | 1 | 1 | 1 |
| ValidBlocks/bcEIP4844-blobtransactions | 1 | 1 | 1 |
| ValidBlocks/bcExample | 4 | 4 | 4 |
| ValidBlocks/bcExploitTest | 4 | 4 | 4 |
| ValidBlocks/bcForkStressTest | 1 | 1 | 1 |
| ValidBlocks/bcGasPricerTest | 2 | 2 | 2 |
| ValidBlocks/bcRandomBlockhashTest | 105 | 105 | 105 |
| ValidBlocks/bcStateTests | 288 | 288 | 288 |
| ValidBlocks/bcValidBlockTest | 16 | 16 | 16 |
| ValidBlocks/bcWalletTest | 5 | 5 | 5 |
| **Total** | **22332** | **22297** | **22330** |
