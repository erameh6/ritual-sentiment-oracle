// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Script, console} from "forge-std/Script.sol";
import {SentimentOracle} from "../src/SentimentOracle.sol";

/// @notice Sends one sentiment-analysis request to a deployed oracle.
/// Usage:
///   ORACLE=0xYourDeployedAddress \
///   TEXT="Ritual Academy bootcamp is amazing, learning so much!" \
///   forge script script/Analyze.s.sol:Analyze \
///     --rpc-url $RITUAL_RPC --broadcast --private-key $PRIVATE_KEY
contract Analyze is Script {
    function run() external {
        address oracleAddr = vm.envAddress("ORACLE");
        string memory text = vm.envOr(
            "TEXT",
            string("Ritual Academy bootcamp is amazing, learning so much!")
        );

        SentimentOracle oracle = SentimentOracle(oracleAddr);

        vm.startBroadcast();
        (uint256 id, uint8 score) = oracle.analyze(text);
        vm.stopBroadcast();

        console.log("Analysis id:", id);
        console.log("Sentiment score (1-10):", score);
        console.log("Average x100 so far:", oracle.averageScoreX100());
    }
}
