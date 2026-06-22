pragma solidity ^0.8.28;

import "../FuzzUtilities.sol";
import "../../contracts/helpers/CalldataWrapper.sol";

using PriceLibrary for uint256;

contract readmodifypositioninputtest {

  CalldataWrapper wrapper;
  uint256 constant MAX_HOOK_DATA_BYTE_COUNT = 0xFFFF;

  constructor() {
    wrapper = new CalldataWrapper();
  }

  /// @notice Verifies revert when log prices fall outside valid range
  function readmodifypositioninput_invalid_log_prices(
    uint256 poolid,
    uint64 qminseed,
    uint64 qmaxseed,
    int256 shares,
    uint16 hookdatawordcount,
    bytes32 content
  ) public {
    X59 qmin = get_a_logPrice(qminseed);
    X59 qmax = get_a_logPrice(qmaxseed);
    
    // Extract qOffset from pool ID
    uint8 qOffsetUnsigned = uint8((poolid >> 180) & 0xFF);
    int8 qOffset = qOffsetUnsigned >= 128
      ? int8(int256(uint256(qOffsetUnsigned)) - 256)
      : int8(uint8(qOffsetUnsigned));

    // Compute shift
    int256 shift = (int256(qOffset) << 59) - (int256(1) << 63);

    int256 logpricemin = X59.unwrap(qmin) + shift;
    int256 logpricemax = X59.unwrap(qmax) + shift;

    bytes memory hookdata = makehookdata(hookdatawordcount, content);

    uint256 gap = 100;
    uint256 startofhookdata = 5 * 0x20 + gap;

    bytes memory calldata_payload = abi.encodePacked(
      wrapper._readModifyPositionInput.selector,
      poolid,
      twoscomplement(logpricemin),
      twoscomplement(logpricemax),
      twoscomplement(shares),
      startofhookdata,
      new bytes(gap),
      hookdata
    );

    (bool success,) = address(wrapper).call(calldata_payload);

    int256 MAX = int256(1) << 64;
    
    int256 qmin_unwrapped = X59.unwrap(qmin);
    int256 qmax_unwrapped = X59.unwrap(qmax);
    bool qmin_invalid = qmin_unwrapped <= 0 || qmin_unwrapped >= MAX;
    bool qmax_invalid = qmax_unwrapped <= 0 || qmax_unwrapped >= MAX;

    if (qmin_invalid) {
      assert(!success);
    } else if (qmax_invalid) {
      assert(!success);
    }

    // SANITY CHECK: Uncomment to verify Echidna catches bugs
    // if (qmin_invalid) {
    //   assert(success);  // BUG: Should be assert(!success)
    // }
  }

  /// @notice Verifies revert when shares are invalid
  function readmodifypositioninput_invalid_shares(
    uint256 poolid,
    uint64 qminseed,
    uint64 qmaxseed,
    int256 shares,
    uint16 hookdatawordcount,
    bytes32 content
  ) public {
    X59 qmin = get_a_logPrice(qminseed);
    X59 qmax = get_a_logPrice(qmaxseed);
    
    // Extract qOffset from pool ID
    uint8 qOffsetUnsigned = uint8((poolid >> 180) & 0xFF);
    int8 qOffset = qOffsetUnsigned >= 128
      ? int8(int256(uint256(qOffsetUnsigned)) - 256)
      : int8(uint8(qOffsetUnsigned));

    // Compute shift
    int256 shift = (int256(qOffset) << 59) - (int256(1) << 63);

    int256 logpricemin = X59.unwrap(qmin) + shift;
    int256 logpricemax = X59.unwrap(qmax) + shift;

    bytes memory hookdata = makehookdata(hookdatawordcount, content);

    uint256 gap = 100;
    uint256 startofhookdata = 5 * 0x20 + gap;

    bytes memory calldata_payload = abi.encodePacked(
      wrapper._readModifyPositionInput.selector,
      poolid,
      twoscomplement(logpricemin),
      twoscomplement(logpricemax),
      twoscomplement(shares),
      startofhookdata,
      new bytes(gap),
      hookdata
    );

    (bool success,) = address(wrapper).call(calldata_payload);

    bool shares_invalid = shares <= 0 || shares > int256(0x7FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF);

    if (shares_invalid) {
      assert(!success);
    }

  }

  /// @notice Verifies revert when hook data exceeds size limit
  function readmodifypositioninput_hookdata_too_long(
    uint256 poolid,
    uint64 qminseed,
    uint64 qmaxseed,
    int256 shares,
    uint16 hookdatawordcount,
    bytes32 content
  ) public {
    X59 qmin = get_a_logPrice(qminseed);
    X59 qmax = get_a_logPrice(qmaxseed);
    
    // Extract qOffset from pool ID
    uint8 qOffsetUnsigned = uint8((poolid >> 180) & 0xFF);
    int8 qOffset = qOffsetUnsigned >= 128
      ? int8(int256(uint256(qOffsetUnsigned)) - 256)
      : int8(uint8(qOffsetUnsigned));

    // Compute shift
    int256 shift = (int256(qOffset) << 59) - (int256(1) << 63);

    int256 logpricemin = X59.unwrap(qmin) + shift;
    int256 logpricemax = X59.unwrap(qmax) + shift;

    bytes memory hookdata = makehookdata(hookdatawordcount, content);

    uint256 gap = 100;
    uint256 startofhookdata = 5 * 0x20 + gap;

    bytes memory calldata_payload = abi.encodePacked(
      wrapper._readModifyPositionInput.selector,
      poolid,
      twoscomplement(logpricemin),
      twoscomplement(logpricemax),
      twoscomplement(shares),
      startofhookdata,
      new bytes(gap),
      hookdata
    );

    (bool success,) = address(wrapper).call(calldata_payload);

    bool hookdata_too_long = hookdatawordcount > MAX_HOOK_DATA_BYTE_COUNT;

    if (hookdata_too_long) {
      assert(!success);
    }

  }

  function twoscomplement(int256 value) private pure returns (bytes32) {
    return bytes32(uint256(value));
  }

  function makehookdata(uint16 hookdatawordcount, bytes32 content) 
    private 
    pure 
    returns (bytes memory) 
  {
    bytes memory hookdata = new bytes(32 * (1 + hookdatawordcount));
    
    assembly { 
      mstore(add(hookdata, 32), hookdatawordcount) 
    }
    
    for (uint256 i = 0; i < hookdatawordcount; i++) {
      assembly { 
        mstore(add(add(hookdata, 32), mul(32, add(i, 1))), content) 
      }
    }
    
    return hookdata;
  }
}