// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Script, console} from "forge-std/Script.sol";
import {SentimentOracle} from "../src/SentimentOracle.sol";

/// @notice Deploys SentimentOracle to Ritual testnet (chain ID 1979).
/// Usage:
///   forge script script/Deploy.s.sol:Deploy \
///     --rpc-url $RITUAL_RPC --broadcast --private-key $PRIVATE_KEY
contract Deploy is Script {
    function run() external {
        vm.startBroadcast();

        SentimentOracle oracle = new SentimentOracle();

        vm.stopBroadcast();

        console.log("SentimentOracle deployed at:", address(oracle));
        console.log("Chain ID:", block.chainid);
    }
}
