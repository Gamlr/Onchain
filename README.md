# Gamlr Onchain

Gamlr Onchain is an interoperable game-data infrastructure project. It separates player identity, game ownership/permissions, game-scoped progression, and off-chain content storage.

## Current implementation status

- **Original prototype:** contracts/GamlrOnchainRegistry.sol and sdk/src/index.js are retained for historical compatibility and experimentation. The original prototype is not recommended for new deployments: its data is keyed only by wallet, the deployer can mutate any player's records, and several methods append records despite names implying updates.
- **Current contracts:** contracts/GamlrOnchainRegistries.sol introduces separate game, player-identity, and game-data registries. The ethers v6 SDK is in sdk/src/onchain.js with ABIs in sdk/src/abi-onchain.js.

This is a foundation, not a production certification. Audit, deployment scripts, end-to-end storage adapters, indexer, replay verifier, and broader test coverage remain outstanding.

## Contract model

1. GamlrGameRegistry: game IDs, metadata versioning, game ownership, and per-game operator permissions.
2. GamlrPlayerIdentityRegistry: stable player IDs with explicitly linked wallet addresses and ownership rotation.
3. GamlrGameDataRegistry: game-scoped profiles, versioned save references, scores, achievements, missions, playtime, and XP events.

See docs/ARCHITECTURE.md for trust boundaries and deployment order.

## Storage references

Large payloads remain off-chain. Save references include storage kind (1 = IPFS, 2 = Arweave, 3 = HTTPS), URI matching the selected kind, a 32-byte content digest, byte size, and schema version.

A digest proves byte-level integrity when independently recomputed. It does not prove who created the content, whether gameplay was legitimate, or whether the object will remain available. IPFS requires pinning/availability operations; HTTPS is mutable and must always be checked against the digest.

## Development

The Solidity sources target Solidity ^0.8.24. Foundry configuration and a dependency-free smoke test are included.

    forge test

The SDK expects ethers v6 and an application-provided signer or provider:

    import { GamlrOnchainSDK } from './sdk/src/onchain.js';

    const gamlr = new GamlrOnchainV2SDK({
      ethers,
      gameRegistryAddress,
      identityRegistryAddress,
      gameDataRegistryAddress,
      signerOrProvider,
    });

Create a player identity and a game before writing game-scoped data. A game owner must grant capability-specific permissions to the game server/writer, and each player must separately consent to those capabilities for that game/operator pair. The player can revoke consent. The player wallet can always write their own save reference and game-specific profile.

## Security and product boundaries

- Public-chain data and events are public and permanent. Do not put personal data, private social graphs, raw saves, credentials, or information about minors on-chain.
- Game operators are trusted to attest gameplay events. Operator authorization is not anti-cheat and does not prove an event is true.
- Wallet linking and identity-owner rotation use two-step proposals that require acceptance by the destination wallet. This proves control of both wallet keys, but does not verify external Steam/Xbox/Discord account ownership.
- No token, NFT, wallet, or transaction is required by the conceptual product for every gameplay action. Applications should batch or defer settlement where appropriate.
- Social following, private messaging, moderation, external account attestations, tournament logic, and replay validation are deliberately not represented as complete features in this contract version.

## Roadmap

See docs/ARCHITECTURE_V2.md and docs/REPLAY_PACKAGE_SPEC.md. Roadmap items are proposals until implemented and tested end-to-end.
