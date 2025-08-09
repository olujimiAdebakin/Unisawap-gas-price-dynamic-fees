// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import {BaseHook} from "v4-periphery/src/utils/BaseHook.sol";
import {IPoolManager} from "v4-core/interfaces/IPoolManager.sol";
import {Hooks} from "v4-core/libraries/Hooks.sol";
import {PoolKey} from "v4-core/types/PoolKey.sol";
import {BalanceDelta} from "v4-core/types/BalanceDelta.sol";
import {LPFeeLibrary} from "v4-core/libraries/LPFeeLibrary.sol";
import {BeforeSwapDelta, BeforeSwapDeltaLibrary} from "v4-core/types/BeforeSwapDelta.sol";
import {SwapParams} from "v4-core/types/PoolOperation.sol";

/**
 * @title GasPriceFeesHook
 * @author olujimi
 * @notice A Uniswap V4 hook that dynamically adjusts the LP fee based on the current gas price relative to a moving average.
 * @dev This contract inherits from `BaseHook` to interact with the Uniswap V4 `PoolManager`. It implements
 * the `beforeInitialize`, `beforeSwap`, and `afterSwap` hooks to enforce dynamic fees and update its internal state.
 */
contract GasPriceFeesHook is BaseHook {
    using LPFeeLibrary for uint24;

    /// @notice A state variable to keep track of the moving average gas price.
    /// @dev This value is updated after every swap and is used as a benchmark to adjust fees.
    uint128 public movingAverageGasPrice;
    
    /// @notice The number of transactions used to calculate the moving average gas price.
    /// @dev This value serves as the denominator in the moving average formula to ensure an accurate average is maintained.
    uint104 public movingAverageGasPriceCount;

    /// @notice The default base fee for swaps, denominated in pips (hundredths of a basis point).
    /// @dev 5000 pips is equivalent to 50 basis points, or 0.5%. This is the fee charged under normal gas price conditions.
    uint24 public constant BASE_FEE = 5000;

    /// @notice Custom error to be thrown when a pool is not configured to use dynamic fees.
    /// @dev This error is used in the `_beforeInitialize` hook to enforce the hook's requirements.
    error MustUseDynamicFee();

    /**
     * @notice Initializes the hook contract with the `PoolManager` address and performs an initial update of the moving average.
     * @param _poolManager The address of the Uniswap V4 `PoolManager` contract.
     */
    constructor(IPoolManager _poolManager) BaseHook(_poolManager) {
        // // @dev Calls the `updateMovingAverage` function to set the initial gas price average upon deployment.
        // updateMovingAverage();

          // @dev Sets an initial moving average gas price to a default value (100 gwei)
        // to provide a stable starting point for the dynamic fee calculations.
         updateMovingAverage();
        // movingAverageGasPrice = 100 * 10**9;
        // movingAverageGasPriceCount = 1;
    }

    /**
     * @notice A required override function for `BaseHook` to inform the `PoolManager` which hooks are implemented by this contract.
     * @dev Each boolean value in the returned `Hooks.Permissions` struct corresponds to a specific hook function.
     * A value of `true` signals to the `PoolManager` that the corresponding hook function is implemented
     * and should be called at the appropriate time. A value of `false` means the function is not implemented
     * and should be skipped.
     * @return Permissions A struct containing a boolean for each hook type, indicating whether it is implemented.
     */
    function getHookPermissions()
        public
        pure
        override
        returns (Hooks.Permissions memory)
    {
        return
            Hooks.Permissions({
                // @dev The `_beforeInitialize` hook is implemented to enforce that the pool uses a dynamic fee.
                beforeInitialize: true,
                // @dev This hook is not needed for this contract's functionality.
                afterInitialize: false,
                // @dev Hooks related to liquidity provision are not used in this contract.
                beforeAddLiquidity: false,
                // @dev Hooks related to liquidity provision are not used in this contract.
                beforeRemoveLiquidity: false,
                // @dev Hooks related to liquidity provision are not used in this contract.
                afterAddLiquidity: false,
                // @dev Hooks related to liquidity provision are not used in this contract.
                afterRemoveLiquidity: false,
                // @dev The `_beforeSwap` hook is implemented to calculate and override the swap fee.
                beforeSwap: true,
                // @dev The `_afterSwap` hook is implemented to update the moving average gas price.
                afterSwap: true,
                // @dev Hooks related to donations are not used in this contract.
                beforeDonate: false,
                // @dev Hooks related to donations are not used in this contract.
                afterDonate: false,
                // @dev This hook is not needed for this contract's functionality.
                beforeSwapReturnDelta: false,
                // @dev This hook is not needed for this contract's functionality.
                afterSwapReturnDelta: false,
                // @dev This hook is not needed for this contract's functionality.
                afterAddLiquidityReturnDelta: false,
                // @dev This hook is not needed for this contract's functionality.
                afterRemoveLiquidityReturnDelta: false
            });
    }

    /**
     * @notice The hook function called before a new pool is initialized.
     * @dev This function checks if the pool's fee is configured as a dynamic fee. If not, it reverts with an error.
     * @param key The unique identifier for the pool being initialized.
     * @return bytes4 The function selector for `beforeInitialize`, confirming that the hook processed the call.
     */
    function _beforeInitialize(
        address,
        PoolKey calldata key,
        uint160
    ) internal pure override returns (bytes4) {
        // @dev A library function `isDynamicFee()` is used to check if the `fee` field in the `PoolKey` has the dynamic fee flag set.
        if (!key.fee.isDynamicFee()) revert MustUseDynamicFee();
        // @dev Returns the function selector to signal successful processing to the `PoolManager`.
        return this.beforeInitialize.selector;
    }

    /**
     * @notice The hook function called before a swap is executed.
     * @dev This function calculates a dynamic fee based on gas price and returns it to the `PoolManager`
     * with an override flag, ensuring it is used for the current swap.
     * @param key The unique identifier for the pool.
     * @return bytes4 The function selector for `beforeSwap`, confirming the hook processed the call.
     * @return BeforeSwapDelta A struct indicating no balance changes are made by the hook.
     * @return uint24 The calculated dynamic fee combined with the `OVERRIDE_FEE_FLAG`.
     */
    function _beforeSwap(
        address,
        PoolKey calldata key,
        SwapParams calldata,
        bytes calldata
    ) internal view override returns (bytes4, BeforeSwapDelta, uint24) {
        // @dev Calls the internal `getFee` function to calculate the appropriate fee for this swap.
        uint24 fee = getFee();
        // @dev The calculated fee is bitwise-ORed with `LPFeeLibrary.OVERRIDE_FEE_FLAG` to tell the `PoolManager`
        // that this fee should be used for the current swap, overriding the pool's default fee.
        uint24 feeWithFlag = fee | LPFeeLibrary.OVERRIDE_FEE_FLAG;
        // @dev Returns the function selector, a zero delta, and the fee with the override flag.
        return (
            this.beforeSwap.selector,
            BeforeSwapDeltaLibrary.ZERO_DELTA,
            feeWithFlag
        );
    }

    /**
     * @notice The hook function called after a swap is completed.
     * @dev This function updates the contract's internal moving average of gas prices.
     * @return bytes4 The function selector for `afterSwap`, confirming the hook processed the call.
     * @return int128 A placeholder return value of 0, as this hook does not modify balances.
     */
    function _afterSwap(
        address,
        PoolKey calldata,
        SwapParams calldata,
        BalanceDelta,
        bytes calldata
    ) internal override returns (bytes4, int128) {
        // @dev Calls a helper function to update the moving average gas price with the current transaction's gas price.
        updateMovingAverage();
        // @dev Returns the function selector and a default value of 0 for the balance delta.
        return (this.afterSwap.selector, 0);
    }

    /**
     * @notice Calculates the dynamic fee based on the current gas price relative to the moving average.
     * @dev The fee is halved if the current gas price is significantly higher than the average,
     * and doubled if it is significantly lower. Otherwise, the base fee is used.
     * @return uint24 The final fee to be charged for the swap.
     */
    function getFee() internal view returns (uint24) {
        // @dev Retrieves the gas price of the current transaction from the `tx` global variable.
        uint128 gasPrice = uint128(tx.gasprice);

        // @dev Checks if the current gas price is more than 10% higher than the moving average.
        if (gasPrice > (movingAverageGasPrice * 11) / 10) {
            // @dev If gas is high, the fee is halved to encourage trading.
            return BASE_FEE / 2;
        }

        // @dev Checks if the current gas price is more than 10% lower than the moving average.
        if (gasPrice < (movingAverageGasPrice * 9) / 10) {
            // @dev If gas is low, the fee is doubled to incentivize liquidity providers.
            return BASE_FEE * 2;
        }

        // @dev If the gas price is within a normal range, the default base fee is returned.
        return BASE_FEE;
    }

    /**
     * @notice Updates the contract's moving average gas price.
     * @dev This function uses a standard moving average formula, incorporating the current transaction's gas price.
     */
    function updateMovingAverage() internal {
        // @dev Gets the gas price of the current transaction.
        uint128 gasPrice = uint128(tx.gasprice);

        // @dev Applies the formula: New Average = ((Old Average * # of Txns) + Current Price) / (# of Txns + 1).
        movingAverageGasPrice =
            ((movingAverageGasPrice * movingAverageGasPriceCount) + gasPrice) /
            (movingAverageGasPriceCount + 1);

        // @dev Increments the transaction counter to be used in the next moving average calculation.
        movingAverageGasPriceCount++;
    }
}
