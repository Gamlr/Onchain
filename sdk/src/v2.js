import { GAMLR_ONCHAIN_V2_ABI } from './abi-v2.js';

export const OPERATOR_PERMISSIONS = Object.freeze({
  SAVE: 1n << 0n,
  SCORE: 1n << 1n,
  ACHIEVEMENT: 1n << 2n,
  MISSION: 1n << 3n,
  PLAYTIME: 1n << 4n,
  EXPERIENCE: 1n << 5n,
  ALL: (1n << 6n) - 1n,
});

/**
 * Thin ethers v6 client for the Gamlr Onchain v2 contracts.
 *
 * The SDK deliberately does not upload files or claim that a digest proves
 * gameplay validity. Applications upload content to their chosen storage
 * provider, hash the exact bytes, then submit the resulting reference.
 */
export class GamlrOnchainV2SDK {
  constructor({
    ethers,
    gameRegistryAddress,
    identityRegistryAddress,
    gameDataRegistryAddress,
    signerOrProvider,
  }) {
    if (!ethers?.Contract) throw new Error('ethers v6 is required');
    for (const [name, address] of Object.entries({
      gameRegistryAddress,
      identityRegistryAddress,
      gameDataRegistryAddress,
    })) {
      if (!ethers.isAddress(address)) throw new Error(`Invalid ${name}`);
    }

    this.gameRegistry = new ethers.Contract(
      gameRegistryAddress,
      GAMLR_ONCHAIN_V2_ABI.gameRegistry,
      signerOrProvider
    );
    this.identityRegistry = new ethers.Contract(
      identityRegistryAddress,
      GAMLR_ONCHAIN_V2_ABI.identityRegistry,
      signerOrProvider
    );
    this.gameData = new ethers.Contract(
      gameDataRegistryAddress,
      GAMLR_ONCHAIN_V2_ABI.gameData,
      signerOrProvider
    );
  }

  // Identity operations
  createIdentity() {
    return this.identityRegistry.createIdentity();
  }

  proposeWalletLink(playerId, wallet) {
    return this.identityRegistry.proposeWalletLink(playerId, wallet);
  }

  acceptWalletLink(playerId) {
    return this.identityRegistry.acceptWalletLink(playerId);
  }

  cancelWalletLink(playerId, wallet) {
    return this.identityRegistry.cancelWalletLink(playerId, wallet);
  }

  unlinkWallet(playerId, wallet) {
    return this.identityRegistry.unlinkWallet(playerId, wallet);
  }

  proposeIdentityOwnership(playerId, newOwner) {
    return this.identityRegistry.proposeIdentityOwnership(playerId, newOwner);
  }

  acceptIdentityOwnership(playerId) {
    return this.identityRegistry.acceptIdentityOwnership(playerId);
  }

  cancelIdentityOwnership(playerId) {
    return this.identityRegistry.cancelIdentityOwnership(playerId);
  }

  playerIdOf(wallet) {
    return this.identityRegistry.playerIdOf(wallet);
  }

  // Game registration and operator permissions
  registerGame({ metadataURI, metadataDigest, schemaVersion = 1, gameVersion = 1 }) {
    return this.gameRegistry.registerGame(
      metadataURI,
      metadataDigest,
      schemaVersion,
      gameVersion
    );
  }

  setGameOperatorPermissions(gameId, operator, permissions) {
    return this.gameRegistry.setOperatorPermissions(gameId, operator, permissions);
  }

  getGameOperatorPermissions(gameId, operator) {
    return this.gameRegistry.getOperatorPermissions(gameId, operator);
  }

  updateGameMetadata(gameId, metadata) {
    return this.gameRegistry.updateGameMetadata(
      gameId,
      metadata.metadataURI,
      metadata.metadataDigest,
      metadata.schemaVersion,
      metadata.gameVersion
    );
  }

  // Game-scoped player data
  setOperatorConsent(gameId, playerId, operator, permissions) {
    return this.gameData.setOperatorConsent(gameId, playerId, operator, permissions);
  }

  getOperatorConsent(gameId, playerId, operator) {
    return this.gameData.playerOperatorConsent(gameId, playerId, operator);
  }

  setGameProfile(gameId, playerId, { metadataURI, metadataDigest }) {
    return this.gameData.setGameProfile(gameId, playerId, metadataURI, metadataDigest);
  }

  setSave(gameId, playerId, slotId, reference) {
    return this.gameData.setSave(gameId, playerId, slotId, {
      storageKind: reference.storageKind,
      uri: reference.uri,
      digest: reference.digest,
      size: reference.size,
      schemaVersion: reference.schemaVersion,
    });
  }

  recordScore(gameId, playerId, leaderboardId, value) {
    return this.gameData.recordScore(gameId, playerId, leaderboardId, value);
  }

  unlockAchievement(gameId, playerId, achievementId) {
    return this.gameData.unlockAchievement(gameId, playerId, achievementId);
  }

  updateMission(gameId, playerId, missionId, status) {
    return this.gameData.updateMission(gameId, playerId, missionId, status);
  }

  addPlaytime(gameId, playerId, sessionId, secondsAdded) {
    return this.gameData.addPlaytime(gameId, playerId, sessionId, secondsAdded);
  }

  recordExperience(gameId, playerId, amount, reasonId) {
    return this.gameData.recordExperience(gameId, playerId, amount, reasonId);
  }

  // Bounded reads
  getGame(gameId) {
    return this.gameRegistry.getGame(gameId);
  }

  getGameProfile(gameId, playerId) {
    return this.gameData.getGameProfile(gameId, playerId);
  }

  getLatestSave(gameId, playerId, slotId) {
    return this.gameData.getLatestSave(gameId, playerId, slotId);
  }

  getSaveVersions(gameId, playerId, slotId, offset = 0, limit = 25) {
    return this.gameData.getSaveVersions(gameId, playerId, slotId, offset, limit);
  }

  getScores(gameId, playerId, offset = 0, limit = 25) {
    return this.gameData.getScores(gameId, playerId, offset, limit);
  }

  getMission(gameId, playerId, missionId) {
    return this.gameData.getMission(gameId, playerId, missionId);
  }

  getAchievementIds(gameId, playerId, offset = 0, limit = 25) {
    return this.gameData.getAchievementIds(gameId, playerId, offset, limit);
  }
}
