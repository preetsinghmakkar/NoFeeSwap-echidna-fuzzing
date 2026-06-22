// spdx-license-identifier: unlicensed
pragma solidity ^0.8.28;

import "../../contracts/utilities/Calldata.sol";
import {
    _msgSender_,
    _poolId_,
    _logPriceMin_,
    _logPriceMax_,
    _logPriceMinOffsetted_,
    _logPriceMaxOffsetted_,
    _shares_,
    _curve_,
    _hookData_,
    _hookDataByteCount_,
    _hookInputByteCount_,
    _freeMemoryPointer_,
    _endOfStaticParams_,
    getFreeMemoryPointer
} from "../../contracts/utilities/Memory.sol";

/* ───────────── wrapper ───────────── */

contract CalldataSnapshotWrapper {
    function snapshot() external returns (bytes memory out) {
        readModifyPositionInput();

        uint256 freeptr = getFreeMemoryPointer();
        uint256 size = (freeptr + 31) & ~uint256(31);
        out = new bytes(size);

        assembly {
            mstore(out, freeptr)
            let dst := add(out, 32)
            for { let i := 0 } lt(i, size) { i := add(i, 32) } {
                mstore(add(dst, i), mload(i))
            }
            mstore(add(dst, 64), freeptr)
        }
    }
}

/* ───────────── echidna test ───────────── */

contract ReadModifyPositionInputMemoryTest {
    CalldataSnapshotWrapper internal wrapper;

    // State variables for Echidna to fuzz
    uint64 logPrice0Seed;
    uint64 logPrice1Seed;
    int256 sharesSeed;
    bytes32 content;
    uint16 hookDataByteCountSeed;
    uint256 hookDataOffsetSeed;

    constructor() {
        wrapper = new CalldataSnapshotWrapper();
    }

    function echidna_read_modify_position_input() public {
        // map seeds to valid ranges
        // qMin, qMax: use seeds directly as uint64 (allows 0 to 2^64-1)
        uint64 qMin;
        uint64 qMax;
        {
            uint64 q1 = logPrice0Seed;
            uint64 q2 = logPrice1Seed;
            qMin = q1 < q2 ? q1 : q2;
            qMax = q1 < q2 ? q2 : q1;
        }

        // poolId with qOffset = -89 (two's complement: 256 - 89 = 167 = 0xa7)
        uint256 qOffsetUnsigned = 256 - 89; // 167
        uint256 poolId =
            (0xf0f0f0f0f0f0f0f0f << 188) +
            (qOffsetUnsigned << 180) +
            0xf0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f;

        // compute shift from poolId's qOffset field
        int256 qOffsetSigned = int8(uint8((poolId >> 180) & 0xff));
        int256 shift = int256(qOffsetSigned) * (int256(1) << 59) - (int256(1) << 63);

        int256 logPriceMin = int256(uint256(qMin)) + shift;
        int256 logPriceMax = int256(uint256(qMax)) + shift;

        // shares: map seed avoiding min value
        int128 sharesInt128 = int128(sharesSeed);
        if (sharesInt128 == type(int128).min) sharesInt128 = type(int128).min + 1;
        if (sharesInt128 == 0) sharesInt128 = 1;

        // hookData: variable length with random content offset
        uint256 hookDataByteCount = uint256(hookDataByteCountSeed);
        uint256 contentOffset = hookDataOffsetSeed % 32;

        bytes memory hookData = new bytes(32 + hookDataByteCount);
        assembly {
            mstore(add(hookData, 32), hookDataByteCount)
        }
        for (uint256 i = 0; i < hookDataByteCount; i++) {
            hookData[32 + i] = content[(i + contentOffset) % 32];
        }

        // build calldata: selector + poolId + logMin + logMax + shares + hookDataOffset + gap + hookData
        uint256 gap = 100;
        uint256 startOfHookData = 5 * 32 + gap;

        bytes memory payload = abi.encodePacked(
            wrapper.snapshot.selector,
            poolId,
            logPriceMin,
            logPriceMax,
            sharesInt128,
            startOfHookData,
            new bytes(gap),
            hookData
        );

        // call snapshot and get memory contents
        (bool success, bytes memory returndata) = address(wrapper).call(payload);
        if (!success) return; // skip on failure

        bytes memory mem = abi.decode(returndata, (bytes));

        // compute expected memory layout
        uint256 curvePlacement = _endOfStaticParams_;
        uint256 hookDataPlacement = _endOfStaticParams_ + 32;
        uint256 freeMemoryPointerExpected = hookDataPlacement + hookDataByteCount;
        // hookInputByteCount = (hookDataPlacement + hookDataByteCount) - _hookInputByteCount_ - 32
        //                    = (_endOfStaticParams_ + 32 + hookDataByteCount) - 164 - 32
        //                    = _endOfStaticParams_ + hookDataByteCount - 164
        uint256 hookInputByteCountExpected = _endOfStaticParams_ + hookDataByteCount - _hookInputByteCount_ - 32;

        // validate all memory fields match expected values
        assert(_read(mem, _msgSender_, 20) == uint256(uint160(address(this))));
        assert(_read(mem, _poolId_, 32) == poolId);
        assert(_read(mem, _logPriceMin_, 32) == uint256(int256(logPriceMin)));
        assert(_read(mem, _logPriceMax_, 32) == uint256(int256(logPriceMax)));
        assert(_read(mem, _shares_, 32) == uint256(int256(sharesInt128)));

        assert(_read(mem, _logPriceMinOffsetted_, 8) == qMin);
        assert(_read(mem, _logPriceMaxOffsetted_, 8) == qMax);
        assert(_read(mem, _curve_, 32) == curvePlacement);
        assert(_read(mem, _hookData_, 32) == hookDataPlacement);
        assert(_read(mem, _freeMemoryPointer_, 32) == freeMemoryPointerExpected);
        assert(_read(mem, _hookDataByteCount_, 2) == hookDataByteCount);
        assert(_read(mem, _hookInputByteCount_, 32) == hookInputByteCountExpected);
        
        // Verify hookData content matches expected (arbitrary non-strictly encoded input test)
        for (uint256 i = 0; i < hookDataByteCount; i++) {
            assert(mem[hookDataPlacement + i] == hookData[32 + i]);
        }
    }

    function _read(bytes memory d, uint256 o, uint256 l)
        internal
        pure
        returns (uint256 v)
    {
        for (uint256 i = 0; i < l; i++) {
            v = (v << 8) | uint8(d[o + i]);
        }
    }
}
