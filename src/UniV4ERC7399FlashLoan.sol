// SPDX-License-Identifier: MIT
pragma solidity 0.8.34;

import {IERC20} from "./interfaces/IERC20.sol";
import {IERC7399} from "./interfaces/IERC7399.sol";
import {IPoolManager} from "./interfaces/IPoolManager.sol";
import {IUnlockCallback} from "./interfaces/IUnlockCallback.sol";

/// @notice ERC-7399 flash lender backed by Uniswap v4 PoolManager flash accounting.
/// @dev The wrapper borrows by calling `PoolManager.take`, hands funds to the ERC-7399 receiver,
///      then expects the receiver callback to repay the PoolManager before `settle` is called.
contract UniV4ERC7399FlashLoan is IUnlockCallback, IERC7399 {
    /// @notice Thrown when `unlockCallback` is called by anything other than the PoolManager.
    error OnlyPoolManager();

    /// @notice Thrown when `unlockCallback` was not reached through this contract's `flash` flow.
    error OnlySelfInitiated();

    /// @notice Thrown when a flash loan is requested while another flash loan is in progress.
    error ReentrantFlash();

    /// @notice Uniswap v4 PoolManager used as the flash loan liquidity source.
    IPoolManager public immutable POOL_MANAGER;

    /// @dev Transient guard proving the PoolManager unlock was initiated by `flash` on this contract.
    bool transient selfInitiated;

    /// @param poolManager The Uniswap v4 PoolManager to source flash liquidity from.
    constructor(address poolManager) {
        POOL_MANAGER = IPoolManager(poolManager);
    }

    /// @inheritdoc IUnlockCallback
    /// @dev Called by the PoolManager during `unlock`. Decodes the ERC-7399 flash parameters,
    ///      transfers the borrowed asset to `loanReceiver`, calls the user callback, and settles repayment.
    function unlockCallback(bytes calldata data) external returns (bytes memory returnData) {
        require(msg.sender == address(POOL_MANAGER), OnlyPoolManager());
        require(selfInitiated, OnlySelfInitiated());

        (
            address initiator,
            address loanReceiver,
            address asset,
            uint256 amount,
            bytes memory callbackData,
            bytes24 callback
        ) = abi.decode(data, (address, address, address, uint256, bytes, bytes24));

        (address callbackAddress, bytes4 callbackSelector) = _decodeCallback(callback);

        // Send the borrowed funds out of the PoolManager, then mark the currency as synced so
        // `settle` can account for the callback repayment.
        POOL_MANAGER.take(asset, loanReceiver, amount);
        POOL_MANAGER.sync(asset);

        bool success;
        (success, returnData) = callbackAddress.call(
            abi.encodeWithSelector(callbackSelector, initiator, address(POOL_MANAGER), asset, amount, 0, callbackData)
        );
        if (!success) _bubbleRevert(returnData);

        // The callback must have paid `amount` back to the PoolManager by now.
        POOL_MANAGER.settle();
    }

    /// @inheritdoc IERC7399
    function flashFee(address, uint256) external pure returns (uint256) {
        return 0;
    }

    /// @inheritdoc IERC7399
    function maxFlashLoan(address asset) external view returns (uint256) {
        return IERC20(asset).balanceOf(address(POOL_MANAGER));
    }

    /// @inheritdoc IERC7399
    /// @dev Encodes the ERC-7399 request into PoolManager unlock data. The PoolManager will synchronously
    ///      call `unlockCallback`, where the loan and repayment are completed atomically.
    function flash(
        address loanReceiver,
        address asset,
        uint256 amount,
        bytes calldata data,
        function(address, address, address, uint256, uint256, bytes memory) external returns (bytes memory) callback
    ) external withSelfInitiated returns (bytes memory) {
        return POOL_MANAGER.unlock(abi.encode(msg.sender, loanReceiver, asset, amount, data, callback));
    }

    /// @dev Splits an ABI encoded external function pointer into its target address and selector.
    function _decodeCallback(bytes24 callback) private pure returns (address callbackAddress, bytes4 callbackSelector) {
        // External function pointers are ABI encoded as 20 bytes of address followed by 4 bytes of selector.
        // forge-lint: disable-next-line(unsafe-typecast)
        callbackAddress = address(bytes20(callback));
        // forge-lint: disable-next-line(unsafe-typecast)
        callbackSelector = bytes4(callback << 160);
    }

    /// @dev Reverts with the exact return data from a failed external callback call.
    function _bubbleRevert(bytes memory returnData) private pure {
        assembly ("memory-safe") {
            revert(add(returnData, 0x20), mload(returnData))
        }
    }

    /// @dev Sets the transient self-initiation guard for the duration of the PoolManager unlock.
    modifier withSelfInitiated() {
        if (selfInitiated) revert ReentrantFlash();

        selfInitiated = true;
        _;
        selfInitiated = false;
    }
}
