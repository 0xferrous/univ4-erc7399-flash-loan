// SPDX-License-Identifier: MIT
pragma solidity 0.8.34;

import {Script} from "forge-std/Script.sol";

import {UniV4ERC7399FlashLoan} from "../src/UniV4ERC7399FlashLoan.sol";

contract DeployUniV4ERC7399FlashLoan is Script {
    function run(address poolManager) external returns (UniV4ERC7399FlashLoan flashLoan) {
        vm.startBroadcast();
        flashLoan = new UniV4ERC7399FlashLoan(poolManager);
        vm.stopBroadcast();
    }
}
