// SPDX-License-Identifier: MIT
pragma solidity 0.8.34;

interface IPoolManager {
    function take(address currency, address to, uint256 amount) external;
    function sync(address currency) external;
    function settle() external payable returns (uint256);
    function unlock(bytes calldata data) external returns (bytes memory);
}
