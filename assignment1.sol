// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "../FuzzUtilities.sol";
import "../../contracts/utilities/Price.sol";

using PriceLibrary for uint256;

contract EchinaPriceTest {
    
    /// @notice Tests that storePrice correctly stores and retrieves all three values
    function testStorePrice1_Valid(
        uint64 logPriceSeed,
        uint216 sqrtSeed,
        uint216 sqrtInverseSeed
    ) public {
        X59 logPrice = get_a_logPrice(logPriceSeed);
        X216 sqrt = get_an_integral(sqrtSeed);
        X216 sqrtInverse = get_an_integral(sqrtInverseSeed);
        
        uint256 pricePointer = get_a_price_pointer();
        pricePointer.storePrice(logPrice, sqrt, sqrtInverse);
        
        X59 logResult = pricePointer.log();
        X216 sqrtResult = pricePointer.sqrt(false);
        X216 sqrtInverseResult = pricePointer.sqrt(true);
        
        assert(logResult == logPrice);
        assert(sqrtResult == sqrt);
        assert(sqrtInverseResult == sqrtInverse);
    }

    /// @notice Ensures storePrice doesn't write beyond price data boundaries
    
    function testStorePrice_MemoryIsolation(
        uint64 logPriceSeed,
        uint216 sqrtSeed,
        uint216 sqrtInverseSeed,
        uint256 guardValueBefore,
        uint256 guardValueAfter
    ) public {
        X59 logPrice = get_a_logPrice(logPriceSeed);
        X216 sqrt = get_an_integral(sqrtSeed);
        X216 sqrtInverse = get_an_integral(sqrtInverseSeed);
        
        uint256 pricePointer = get_a_price_pointer();
        uint256 guardBeforePointer;
        uint256 guardAfterPointer;
        
        // Place sentinels before and after price data
        assembly {
            guardBeforePointer := sub(pricePointer, 32)
            guardAfterPointer := add(pricePointer, 62)
            mstore(guardBeforePointer, guardValueBefore)
            mstore(guardAfterPointer, guardValueAfter)
        }
        
        pricePointer.storePrice(logPrice, sqrt, sqrtInverse);
        
        uint256 readGuardBefore;
        uint256 readGuardAfter;
        assembly {
            readGuardBefore := mload(guardBeforePointer)
            readGuardAfter := mload(guardAfterPointer)
        }
        
        assert(readGuardBefore == guardValueBefore);
        assert(readGuardAfter == guardValueAfter);
        
        X59 logResult = pricePointer.log();
        X216 sqrtResult = pricePointer.sqrt(false);
        X216 sqrtInverseResult = pricePointer.sqrt(true);
        
        assert(logResult == logPrice);
        assert(sqrtResult == sqrt);
        assert(sqrtInverseResult == sqrtInverse);
    }

    /// @notice Sanity check: uncomment the marked BUG line to verify Echidna catches failures
    function testStorePrice_SanityCheckBugDetection(
        uint64 logPriceSeed,
        uint216 sqrtSeed,
        uint216 sqrtInverseSeed
    ) public {
        X59 logPrice = get_a_logPrice(logPriceSeed);
        X216 sqrt = get_an_integral(sqrtSeed);
        X216 sqrtInverse = get_an_integral(sqrtInverseSeed);
        
        uint256 pricePointer = get_a_price_pointer();
        pricePointer.storePrice(logPrice, sqrt, sqrtInverse);
        
        X59 logResult = pricePointer.log();
        X216 sqrtResult = pricePointer.sqrt(false);
        X216 sqrtInverseResult = pricePointer.sqrt(true);
        
        assert(logResult == logPrice);
        assert(sqrtResult == sqrt);
        assert(sqrtInverseResult == sqrtInverse);
        
        // To test bug detection: uncomment line below
        // assert(logResult == logPrice + X59.wrap(1));  // BUG......
    }

    /// @notice Tests memory safety at random pointer locations
    function testStorePrice_RandomPointerMemorySafety(
        uint64 logPriceSeed,
        uint216 sqrtSeed,
        uint216 sqrtInverseSeed,
        uint256 randomOffset,  // Random offset for price pointer
        uint256 sentinel0,
        uint256 sentinel1,
        uint256 sentinel2
    ) public {
        X59 logPrice = get_a_logPrice(logPriceSeed);
        X216 sqrt = get_an_integral(sqrtSeed);
        X216 sqrtInverse = get_an_integral(sqrtInverseSeed);
        
        uint256 basePricePointer = get_a_price_pointer();
        uint256 randomAdjustment = randomOffset % 96;
        uint256 adjustedPointer = basePricePointer + randomAdjustment;
        
        if (adjustedPointer < 32) {
            adjustedPointer = 32;
        }
        
        uint256 sentinel0Ptr;
        uint256 sentinel1Ptr;
        uint256 sentinel2Ptr;
        
        assembly {
            sentinel0Ptr := sub(adjustedPointer, 64)
            sentinel1Ptr := sub(adjustedPointer, 32)
            sentinel2Ptr := add(adjustedPointer, 100)
            mstore(sentinel0Ptr, sentinel0)
            mstore(sentinel1Ptr, sentinel1)
            mstore(sentinel2Ptr, sentinel2)
        }
        
        adjustedPointer.storePrice(logPrice, sqrt, sqrtInverse);
        
        uint256 readSentinel0;
        uint256 readSentinel1;
        uint256 readSentinel2;
        assembly {
            readSentinel0 := mload(sentinel0Ptr)
            readSentinel1 := mload(sentinel1Ptr)
            readSentinel2 := mload(sentinel2Ptr)
        }
        
        assert(readSentinel0 == sentinel0);
        assert(readSentinel1 == sentinel1);
        assert(readSentinel2 == sentinel2);
        
        X59 logResult = adjustedPointer.log();
        X216 sqrtResult = adjustedPointer.sqrt(false);
        X216 sqrtInverseResult = adjustedPointer.sqrt(true);
        
        assert(logResult == logPrice);
        assert(sqrtResult == sqrt);
        assert(sqrtInverseResult == sqrtInverse);
    }
}