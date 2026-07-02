// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {PrecompileConsumer} from "./utils/PrecompileConsumer.sol";

/// @title SentimentOracle
/// @notice On-chain sentiment analysis powered by Ritual Chain's LLM precompile (0x0802).
///         A user submits any text; the contract prompts the TEE-hosted LLM to rate the
///         sentiment from 1 (very negative) to 10 (very positive), then stores the score
///         and the raw model response on-chain — all in a single transaction.
/// @dev    Built for Ritual Academy Bootcamp — Proof of Building submission.
///         Chain ID: 1979 (Ritual testnet). LLM precompile is short-running async:
///         the executor slots the completion into this same transaction, so from the
///         contract's perspective the call below returns the result directly.
contract SentimentOracle is PrecompileConsumer {
    // ---------------------------------------------------------------------
    // Types
    // ---------------------------------------------------------------------

    struct Analysis {
        address requester;
        uint64 timestamp;
        uint8 score;        // 1..10, 0 = could not parse
        string text;        // the text that was analyzed
        string rawResponse; // full LLM completion, kept for transparency/audit
    }

    // ---------------------------------------------------------------------
    // Storage
    // ---------------------------------------------------------------------

    Analysis[] public analyses;

    /// @notice Rolling aggregate so the "mood of the chain" is queryable in O(1).
    uint256 public totalScore;
    uint256 public scoredCount;

    // ---------------------------------------------------------------------
    // Events
    // ---------------------------------------------------------------------

    event SentimentAnalyzed(
        uint256 indexed id,
        address indexed requester,
        uint8 score,
        string text
    );

    // ---------------------------------------------------------------------
    // Public API
    // ---------------------------------------------------------------------

    /// @notice Analyze the sentiment of `text` using the on-chain LLM.
    /// @param  text The text to analyze (keep it short; it travels in calldata
    ///         and inside the LLM prompt).
    /// @return id    Index of the stored analysis.
    /// @return score Parsed sentiment score 1-10 (0 if the model reply was unparseable).
    function analyze(string calldata text)
        external
        returns (uint256 id, uint8 score)
    {
        require(bytes(text).length > 0, "empty text");
        require(bytes(text).length <= 2000, "text too long");

        // 1. Build the prompt. We instruct the model to answer with ONLY a number
        //    so on-chain parsing stays trivial and deterministic.
        string memory prompt = string.concat(
            "Rate the overall sentiment of the following text on a scale from 1 ",
            "(very negative) to 10 (very positive). Respond with ONLY the integer, ",
            "no words, no punctuation.\n\nText: ",
            text
        );

        // 2. Call the LLM precompile (0x0802). See PrecompileConsumer for encoding.
        bytes memory output = _callLLM(prompt);

        // 3. Parse the first integer found in the completion.
        score = _extractScore(output);

        // 4. Persist.
        id = analyses.length;
        analyses.push(
            Analysis({
                requester: msg.sender,
                timestamp: uint64(block.timestamp),
                score: score,
                text: text,
                rawResponse: string(output)
            })
        );

        if (score > 0) {
            totalScore += score;
            scoredCount += 1;
        }

        emit SentimentAnalyzed(id, msg.sender, score, text);
    }

    /// @notice Number of analyses stored.
    function count() external view returns (uint256) {
        return analyses.length;
    }

    /// @notice Average sentiment across all successfully scored analyses,
    ///         scaled by 100 (e.g. 725 = 7.25) to avoid floating point.
    function averageScoreX100() external view returns (uint256) {
        if (scoredCount == 0) return 0;
        return (totalScore * 100) / scoredCount;
    }

    /// @notice Fetch a single analysis.
    function getAnalysis(uint256 id) external view returns (Analysis memory) {
        require(id < analyses.length, "bad id");
        return analyses[id];
    }

    // ---------------------------------------------------------------------
    // Internal helpers
    // ---------------------------------------------------------------------

    /// @dev Scans the LLM output for the first integer and clamps it to 1..10.
    ///      Handles replies like "7", " 7 ", "7\n", "Score: 7". Returns 0 when
    ///      no digit is found so callers can distinguish parse failures.
    function _extractScore(bytes memory output) internal pure returns (uint8) {
        uint256 value = 0;
        bool found = false;

        for (uint256 i = 0; i < output.length; i++) {
            uint8 c = uint8(output[i]);
            if (c >= 0x30 && c <= 0x39) {
                found = true;
                value = value * 10 + (c - 0x30);
                if (value > 10) {
                    value = 10; // clamp runaway numbers
                    break;
                }
            } else if (found) {
                break; // stop at first non-digit after the number
            }
        }

        if (!found) return 0;
        if (value == 0) return 1; // model said "0" — clamp into range
        return uint8(value);
    }
}
