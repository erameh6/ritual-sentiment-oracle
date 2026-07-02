// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title PrecompileConsumer
/// @notice Minimal base contract for calling Ritual Chain's AI precompiles.
///
/// @dev ⚠️ VERIFY BEFORE DEPLOY ⚠️
///      This file follows the pattern shown in Ritual's public docs
///      (contracts import PrecompileConsumer and call _executePrecompile with
///      the LLM input bytes), but the canonical implementation and the exact
///      request-encoding for each precompile live in the official skills repo:
///
///          github.com/ritual-foundation/ritual-dapp-skills
///            └─ skills/ritual-dapp-precompiles/SKILL.md  (all 16 ABIs)
///            └─ skills/ritual-dapp-llm/SKILL.md          (LLM request format)
///            └─ templates/hardhat-starter/               (reference contracts)
///
///      After forking, replace this file with (or diff it against) the official
///      PrecompileConsumer.sol from the templates, and confirm the JSON request
///      schema in _encodeLLMRequest matches the ritual-dapp-llm skill. The
///      _executePrecompile call pattern itself matches the documented example.
abstract contract PrecompileConsumer {
    /// @dev Ritual Chain LLM inference precompile.
    address internal constant LLM_INFERENCE = address(0x0802);

    /// @dev Convenience wrapper: encode a single-turn prompt, execute, return output.
    function _callLLM(string memory prompt) internal returns (bytes memory) {
        return _executePrecompile(LLM_INFERENCE, _encodeLLMRequest(prompt));
    }

    /// @dev Executes a precompile call and bubbles up failures.
    ///      On Ritual, short-running async precompiles (like the LLM at 0x0802)
    ///      are re-executed by the node with the TEE result slotted in, so from
    ///      the contract's perspective this returns the completion directly.
    function _executePrecompile(address precompile, bytes memory input)
        internal
        returns (bytes memory output)
    {
        bool ok;
        (ok, output) = precompile.call(input);
        require(ok, "precompile call failed");
    }

    /// @dev Encodes a single-user-message chat request.
    ///      ⚠️ VERIFY: confirm this schema against skills/ritual-dapp-llm/SKILL.md.
    ///      Quotes/backslashes in the prompt are escaped so the JSON stays valid.
    function _encodeLLMRequest(string memory prompt)
        internal
        pure
        returns (bytes memory)
    {
        return abi.encodePacked(
            '{"messages":[{"role":"user","content":"',
            _escapeJSON(prompt),
            '"}]}'
        );
    }

    /// @dev Escapes the characters that would break a JSON string literal.
    function _escapeJSON(string memory s) internal pure returns (string memory) {
        bytes memory b = bytes(s);
        // Worst case every char needs escaping: allocate 2x.
        bytes memory out = new bytes(b.length * 2);
        uint256 j = 0;
        for (uint256 i = 0; i < b.length; i++) {
            bytes1 c = b[i];
            if (c == '"' || c == "\\") {
                out[j++] = "\\";
                out[j++] = c;
            } else if (c == 0x0A) { // newline
                out[j++] = "\\";
                out[j++] = "n";
            } else if (c == 0x0D) { // carriage return
                out[j++] = "\\";
                out[j++] = "r";
            } else if (c == 0x09) { // tab
                out[j++] = "\\";
                out[j++] = "t";
            } else {
                out[j++] = c;
            }
        }
        // Shrink to actual length.
        bytes memory trimmed = new bytes(j);
        for (uint256 k = 0; k < j; k++) trimmed[k] = out[k];
        return string(trimmed);
    }
}
