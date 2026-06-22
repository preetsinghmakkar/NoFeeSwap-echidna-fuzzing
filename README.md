# Echidna fuzz tests — NoFeeSwap core

This folder contains the Echidna harnesses I wrote while working through the fuzzing assignments for the NoFeeSwap core contracts. The goal was to take the existing Brownie/Python tests and turn them into assertion-mode fuzz tests, without touching the production code.

All tests run in Echidna assertion mode: if an `assert(...)` fails, Echidna produces a concrete counterexample.

## How to use (submission)

When you unzip this submission, paste the `Assignment/` folder into the repo’s `echidna/` directory so the layout looks like:

```
core/
  echidna/
    Assignment/
      assignment1.sol
      assignment2.sol
      assignment3.sol
      echidna.config.assignment1.yml
      README.md
```

Then run the commands in the “Running” section from the `core/` repo root.

## Assignment 1 — Price storage (Price.sol)

Target: `PriceLibrary.storePrice(...)`

This function packs three values (`logPrice`, `sqrt`, `sqrtInverse`) into memory and exposes getters to read them back. The original reference is the Brownie/Python test `Price_test.py`.

What the Echidna tests check:

### Round-trip correctness

Store `(logPrice, sqrt, sqrtInverse)` at a fresh price pointer, read them back with `log()`, `sqrt(false)`, and `sqrt(true)`, and assert equality.

### Memory isolation

Write sentinel words before and after the expected price region, call `storePrice`, and verify the sentinels are unchanged. This catches accidental overwrites.

### Randomized pointer placement

Repeat the same memory-safety check with a randomized offset around a valid base pointer. This helps catch bugs that only appear at certain alignments.

Input generation is intentionally light: values are mapped into the same ranges the protocol expects, so fuzzing effort goes into meaningful states instead of trivial reverts.

## Assignment 2 — Calldata validation (Calldata.sol)

Target: `readModifyPositionInput()`

This function parses calldata and enforces several invariants. The harness builds raw calldata manually (using `abi.encodePacked` and a low-level `call`) so Echidna can explore non-strict encodings that normal ABI calls would hide.

The properties focus on the same revert conditions checked in the Python tests:

- invalid log price ranges should revert (after applying the `qOffset` derived from `poolId`)
- invalid shares values should revert
- oversized hook data (`> 0xFFFF` bytes) should revert

Each property only asserts on the specific invalid condition it is responsible for. Otherwise, the call is allowed to succeed or fail, which avoids over-constraining the fuzzer.

## Assignment 3 — Memory layout & hookdata placement

`readModifyPositionInput()` doesn’t return parsed values directly; instead, it writes into fixed memory offsets defined in `Memory.sol`.

To test this, a wrapper snapshots memory after parsing and returns it as a blob. The Echidna harness then:

- builds calldata with a deliberate gap before `hookData` (non-strict encoding)
- randomizes the starting offset of the hookdata bytes
- calls the snapshot wrapper
- asserts that all relevant memory offsets (`_msgSender_`, `_poolId_`, `_logPriceMin_`, `_logPriceMax_`, `_shares_`, `_hookData_`, `_hookDataByteCount_`, `_freeMemoryPointer_`, etc.) match the expected values
- verifies the hookdata bytes themselves at the resolved memory location

This mirrors the intent of the Python tests, but with randomized structure and content.

## Files

- `assignment1.sol` — price storage round-trip + memory-safety fuzzing
- `assignment2.sol` — calldata validation fuzzing for `readModifyPositionInput`
- `assignment3.sol` — memory snapshot and layout verification
- `echidna.config.assignment1.yml` — Echidna config (assertion mode, coverage, corpus)

Nothing in the production contracts is modified; everything is tested through wrappers/harnesses.

## Running

Run from the `core/` repo root.

Price (Assignment 1):

```bash
echidna echidna/Assignment/assignment1.sol \
  --config echidna/Assignment/echidna.config.assignment1.yml \
  --contract EchinaPriceTest \
  --corpus-dir ./corpus
```

Calldata (Assignment 2):

```bash
echidna echidna/Assignment/assignment2.sol \
  --config echidna/Assignment/echidna.config.assignment1.yml \
  --contract readmodifypositioninputtest \
  --corpus-dir ./corpus
```

Memory layout (Assignment 3):

```bash
echidna echidna/Assignment/assignment3.sol \
  --config echidna/Assignment/echidna.config.assignment1.yml \
  --contract ReadModifyPositionInputMemoryTest \
  --corpus-dir ./corpus
```

The corpus directory is kept on disk so interesting inputs and coverage artifacts can be inspected over time.

## Sanity checks

Each harness includes a commented-out bad assertion. Uncommenting it should cause Echidna to quickly find a counterexample, which confirms the properties are actually being exercised.
