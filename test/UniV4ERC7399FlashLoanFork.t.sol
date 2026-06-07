// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.34;

import {Test} from "forge-std/Test.sol";

import {UniV4ERC7399FlashLoan} from "../src/UniV4ERC7399FlashLoan.sol";
import {IERC20} from "../src/interfaces/IERC20.sol";

contract FlashLoanConsumer {
    UniV4ERC7399FlashLoan public immutable lender;
    address public immutable asset;
    uint256 public balanceDuringCallback;

    constructor(UniV4ERC7399FlashLoan lender_, address asset_) {
        lender = lender_;
        asset = asset_;
    }

    function flashBorrow(uint256 amount) external returns (bytes memory) {
        return lender.flash(address(this), asset, amount, "", this.onFlashLoan);
    }

    function onFlashLoan(
        address initiator,
        address paymentReceiver,
        address borrowedAsset,
        uint256 borrowedAmount,
        uint256 fee,
        bytes memory callbackData
    ) external returns (bytes memory) {
        require(msg.sender == address(lender), "only lender");
        require(initiator == address(this), "bad initiator");
        require(borrowedAsset == asset, "bad asset");
        require(fee == 0, "bad fee");
        require(callbackData.length == 0, "bad data");

        balanceDuringCallback = IERC20(borrowedAsset).balanceOf(address(this));

        require(IERC20(borrowedAsset).transfer(paymentReceiver, borrowedAmount + fee), "repay failed");

        return abi.encode(borrowedAmount);
    }
}

contract UniV4ERC7399FlashLoanForkTest is Test {
    address internal constant POOL_MANAGER = 0x000000000004444c5dc75cB358380D2e3dE08A90;
    address internal constant USDC = 0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48;

    function setUp() public {
        vm.createSelectFork(vm.envString("MAINNET_RPC_URL"), vm.envUint("MAINNET_FORK_BLOCK"));
    }

    function testFork_FlashBorrowEntirePoolManagerUsdcBalance_DoesNotRevert() public {
        UniV4ERC7399FlashLoan lender = new UniV4ERC7399FlashLoan(POOL_MANAGER);
        FlashLoanConsumer consumer = new FlashLoanConsumer(lender, USDC);

        uint256 amount = IERC20(USDC).balanceOf(POOL_MANAGER);
        assertGt(amount, 0, "pool manager has no USDC");

        consumer.flashBorrow(amount);

        assertEq(consumer.balanceDuringCallback(), amount);
    }
}
