# SentimentOracle — On-Chain AI Sentiment Analysis on Ritual Chain

**Ritual Academy Bootcamp — Proof of Building submission.**

A smart contract that performs sentiment analysis *entirely on-chain* using Ritual
Chain's LLM precompile (`0x0802`). A user submits any text; within a single
transaction the contract prompts the TEE-hosted open-weight LLM, receives the
completion, parses a 1–10 sentiment score, and stores it on-chain. No oracles,
no API keys, no off-chain relayers.

## Why this is only possible on Ritual

Traditional EVMs are deterministic: they cannot call an LLM mid-transaction, so
AI results must be pushed in by off-chain oracle networks across multiple
transactions. Ritual enshrines AI inference as a precompile — the executor runs
the model inside a TEE and slots the result back into the same transaction. This
contract demonstrates that primitive in its simplest useful form.

## Architecture

```
User tx ──> SentimentOracle.analyze(text)
              │ 1. builds a "respond with only a number" prompt
              │ 2. staticly-known precompile call ──> 0x0802 (LLM in TEE)
              │ 3. parses first integer from completion (clamped 1–10)
              │ 4. stores Analysis{requester, score, text, rawResponse}
              └─ emits SentimentAnalyzed(id, requester, score, text)
```

On-chain state keeps a rolling `totalScore / scoredCount`, so
`averageScoreX100()` exposes the "mood of the contract" in O(1).

## Quick start

### 0. Prerequisites
- [Foundry](https://book.getfoundry.sh/getting-started/installation) (`curl -L https://foundry.paradigm.xyz | bash && foundryup`)
- A wallet funded with testnet RITUAL from the faucet: https://faucet.ritualfoundation.org

### 1. Install & test locally
```bash
forge install foundry-rs/forge-std
forge build
forge test -vv     # LLM precompile is mocked with vm.mockCall
```

### 2. ⚠️ Verify the precompile encoding (important)
`src/utils/PrecompileConsumer.sol` follows the pattern in Ritual's public docs,
but before deploying, diff it against the canonical version in the official
skills repo (which this repo should be forked alongside):

- `skills/ritual-dapp-precompiles/SKILL.md` — all 16 precompile ABIs
- `skills/ritual-dapp-llm/SKILL.md` — exact LLM request schema
- `templates/hardhat-starter/` — reference `PrecompileConsumer.sol`

If you use Claude Code / Cursor, the fastest way is to point it at the skills
and say: *"Verify PrecompileConsumer.sol against ritual-dapp-llm and fix any
encoding mismatch."*

### 3. Deploy to Ritual testnet
```bash
cp .env.example .env   # fill in PRIVATE_KEY
source .env

forge script script/Deploy.s.sol:Deploy \
  --rpc-url $RITUAL_RPC --broadcast --private-key $PRIVATE_KEY
```
Record the deployed address and the deploy transaction hash from the output
(also visible at https://explorer.ritualfoundation.org).

### 4. Run an analysis
```bash
ORACLE=0xYourDeployedAddress \
TEXT="Ritual Academy bootcamp is amazing, learning so much!" \
forge script script/Analyze.s.sol:Analyze \
  --rpc-url $RITUAL_RPC --broadcast --private-key $PRIVATE_KEY
```

Or query state directly:
```bash
cast call $ORACLE "count()(uint256)"            --rpc-url $RITUAL_RPC
cast call $ORACLE "averageScoreX100()(uint256)" --rpc-url $RITUAL_RPC
```

## Proof of Building checklist

| Item | Where to get it |
|---|---|
| Fork URL | Your GitHub fork of this repo / ritual-dapp-skills |
| Deployed contract | Address printed by `Deploy.s.sol` |
| Deploy transaction | Tx hash from broadcast output / explorer |
| What you built | "SentimentOracle: single-tx on-chain sentiment analysis via the LLM precompile (0x0802), with on-chain score parsing, per-analysis audit trail (raw completions stored), and O(1) rolling average." |

## Chain reference

| Property | Value |
|---|---|
| Chain ID | 1979 |
| RPC | https://rpc.ritualfoundation.org |
| Explorer | https://explorer.ritualfoundation.org |
| Faucet | https://faucet.ritualfoundation.org |
| LLM precompile | 0x0802 (open-weight model in TEE) |

## Ideas for iteration (later sessions)
- Pull live data with the HTTP precompile (0x0801) and score news headlines.
- Use the Scheduler system contract to auto-analyze a feed on an interval.
- Add a Next.js frontend with SSE streaming of the LLM tokens (EIP-712 signed).
- Pay-per-analysis via x402 micropayments.

## License
MIT
