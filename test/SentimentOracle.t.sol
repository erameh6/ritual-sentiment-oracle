// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {SentimentOracle} from "../src/SentimentOracle.sol";

/// @notice Unit tests. The LLM precompile (0x0802) does not exist on a local
///         Anvil/Foundry EVM, so we mock it with vm.mockCall — the pattern
///         recommended in ritual-dapp-testing for precompile consumers.
contract SentimentOracleTest is Test {
    SentimentOracle internal oracle;
    address internal constant LLM = address(0x0802);

    function setUp() public {
        oracle = new SentimentOracle();
    }

    /// @dev Mocks any call to the LLM precompile to return `response`.
    function _mockLLM(bytes memory response) internal {
        vm.mockCall(LLM, bytes(""), response);
    }

    function test_AnalyzePositive() public {
        _mockLLM(bytes("9"));
        (uint256 id, uint8 score) = oracle.analyze("I love this bootcamp!");
        assertEq(id, 0);
        assertEq(score, 9);
        assertEq(oracle.count(), 1);
        assertEq(oracle.averageScoreX100(), 900);
    }

    function test_AnalyzeNegative() public {
        _mockLLM(bytes("2"));
        (, uint8 score) = oracle.analyze("Everything is broken and I am sad.");
        assertEq(score, 2);
    }

    function test_ParsesNoisyReply() public {
        _mockLLM(bytes("Score: 7\n"));
        (, uint8 score) = oracle.analyze("Pretty decent session overall.");
        assertEq(score, 7);
    }

    function test_ClampsOutOfRange() public {
        _mockLLM(bytes("42"));
        (, uint8 score) = oracle.analyze("Over-the-top enthusiasm!!!");
        assertEq(score, 10);
    }

    function test_UnparseableGivesZero() public {
        _mockLLM(bytes("I cannot rate this."));
        (, uint8 score) = oracle.analyze("ambiguous text");
        assertEq(score, 0);
        // Unparseable results must not pollute the average.
        assertEq(oracle.averageScoreX100(), 0);
    }

    function test_RevertsOnEmptyText() public {
        vm.expectRevert(bytes("empty text"));
        oracle.analyze("");
    }

    function test_AverageAcrossMultiple() public {
        _mockLLM(bytes("8"));
        oracle.analyze("great");
        _mockLLM(bytes("4"));
        oracle.analyze("meh");
        // (8 + 4) / 2 = 6.00
        assertEq(oracle.averageScoreX100(), 600);
    }

    function test_StoresRawResponse() public {
        _mockLLM(bytes("6"));
        oracle.analyze("hello world");
        SentimentOracle.Analysis memory a = oracle.getAnalysis(0);
        assertEq(a.rawResponse, "6");
        assertEq(a.text, "hello world");
        assertEq(a.requester, address(this));
    }
}
