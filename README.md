# Uniswap V4 Dynamic Gas Price Fee Hook 🔗

This project implements a sophisticated Uniswap V4 hook that intelligently adjusts liquidity provider (LP) fees based on real-time Ethereum network gas prices. By leveraging a moving average of gas prices, the hook dynamically halves or doubles the standard fee, optimizing incentives for traders and liquidity providers across varying network conditions.

## Features

*   **Dynamic Fee Adjustment**: Automatically modifies LP fees (halving or doubling a base fee) in response to current gas prices relative to a calculated moving average.
*   **Gas Price Sensitivity**: Reacts to significant fluctuations in `tx.gasprice`, offering reduced fees during high-cost periods and increased fees during low-cost periods.
*   **Moving Average Calculation**: Maintains and updates an internal `movingAverageGasPrice` to provide a robust and smoothed benchmark for dynamic fee decisions.
*   **Uniswap V4 Hooks Integration**: Seamlessly integrates with the Uniswap V4 `PoolManager` via the `beforeInitialize`, `beforeSwap`, and `afterSwap` hooks.
*   **Fee Override Mechanism**: Utilizes the `LPFeeLibrary.OVERRIDE_FEE_FLAG` to ensure the dynamically calculated fee is enforced for each swap.

## Getting Started

To set up and interact with this Uniswap V4 hook locally, follow these steps.

### Installation

Before you begin, ensure you have Foundry installed. If not, follow the instructions on the [Foundry Book](https://book.getfoundry.sh/getting-started/installation).

1.  **Clone the Repository**:
    ```bash
    git clone https://github.com/olujimi/gas-price-dynamic-fees.git
    cd gas-price-dynamic-fees
    ```
2.  **Install Foundry Dependencies**:
    ```bash
    forge install
    ```
    This command will fetch the necessary submodules (`forge-std` and `Uniswap/v4-periphery`) as defined in `.gitmodules`.
3.  **Build the Project**:
    ```bash
    forge build
    ```
    This compiles the `GasPriceFeesHook.sol` smart contract and its dependencies.

### Usage

This contract is designed to be deployed as a hook within the Uniswap V4 ecosystem. It is not a standalone application but rather a modular component that extends the functionality of Uniswap V4 pools.

1.  **Deployment**:
    Deploy the `GasPriceFeesHook` contract to your desired Ethereum network. You will need to provide the address of the Uniswap V4 `PoolManager` contract during deployment.
    ```solidity
    // Example deployment (using a script or your preferred deployment tool)
    IPoolManager poolManager = IPoolManager(0xYourPoolManagerAddress); // Replace with actual PoolManager address
    GasPriceFeesHook gasPriceFeesHook = new GasPriceFeesHook(poolManager);
    ```
2.  **Pool Initialization**:
    When creating a new Uniswap V4 pool, specify the `GasPriceFeesHook` contract as the hook address and ensure the `fee` parameter for the pool's `PoolKey` includes the `LPFeeLibrary.DYNAMIC_FEE_FLAG`.
    The `_beforeInitialize` hook will enforce that the pool is configured for dynamic fees.
    ```solidity
    // Example PoolKey setup
    PoolKey memory key = PoolKey({
        currency0: tokenA,
        currency1: tokenB,
        fee: LPFeeLibrary.DYNAMIC_FEE_FLAG, // Set the dynamic fee flag
        tickSpacing: 60,
        hooks: address(gasPriceFeesHook) // Set your deployed hook address
    });
    ```
3.  **Swap Execution**:
    Once the pool is configured with this hook, every swap executed through the Uniswap V4 `PoolManager` will trigger the `_beforeSwap` and `_afterSwap` functions of the `GasPriceFeesHook`.
    *   **Before Swap**: The `_beforeSwap` hook will calculate the current gas price, compare it to the `movingAverageGasPrice`, and return an adjusted fee (halved, doubled, or base fee) along with the `OVERRIDE_FEE_FLAG`. This dynamically calculated fee will be applied to the current swap.
    *   **After Swap**: The `_afterSwap` hook will update the `movingAverageGasPrice` and `movingAverageGasPriceCount` based on the gas price of the completed transaction, preparing for future fee adjustments.

### Running Tests

To verify the functionality and logic of the hook, you can run the provided Foundry tests:

```bash
forge test
```
This command executes `test/GasPriceFeesHook.t.sol` and provides detailed output on test pass/fail status.

## Technologies Used

| Technology    | Description                                                                  | Link                                                 |
| :------------ | :--------------------------------------------------------------------------- | :--------------------------------------------------- |
| **Solidity**  | Primary language for smart contract development.                             | [Solidity Lang](https://soliditylang.org/)           |
| **Foundry**   | Blazing fast, portable, and modular toolkit for Ethereum application development. | [Foundry Book](https://book.getfoundry.sh/)          |
| **Uniswap V4** | Decentralized exchange protocol core and periphery interfaces and libraries. | [Uniswap V4 Docs](https://docs.uniswap.org/contracts/v4) |

## Contributing

Contributions are welcome! If you have suggestions for improvements or new features, please follow these steps:

✨ Fork the repository.
🌿 Create a new branch (`git checkout -b feature/your-feature-name`).
🛠️ Make your changes and commit them (`git commit -m 'Add new feature'`).
🚀 Push to the branch (`git push origin feature/your-feature-name`).
🗣️ Open a pull request.

Please ensure your code adheres to existing formatting and passes all tests before submitting.

## License

This project is licensed under the MIT License, as indicated by the SPDX-License-Identifier in the source code.

## Author Info

Developed by olujimi.

*   LinkedIn: [Your LinkedIn Profile]
*   Twitter: [Your Twitter Handle]
*   Website: [Your Personal Website]

---
[![Build Status](https://img.shields.io/github/actions/workflow/status/olujimi/gas-price-dynamic-fees/ci.yml?branch=main&label=build)](https://github.com/olujimi/gas-price-dynamic-fees/actions/workflows/ci.yml)
[![Solidity](https://img.shields.io/badge/Solidity-0.8.0%5E-blue)](https://soliditylang.org/)
[![Foundry](https://img.shields.io/badge/Powered%20by-Foundry-red)](https://getfoundry.sh/)

[![Readme was generated by Dokugen](https://img.shields.io/badge/Readme%20was%20generated%20by-Dokugen-brightgreen)](https://www.npmjs.com/package/dokugen)