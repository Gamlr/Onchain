export const GAMLR_ONCHAIN_V2_ABI = {
  gameRegistry: [
    'function registerGame(string metadataURI, bytes32 metadataDigest, uint32 schemaVersion, uint32 gameVersion) returns (bytes32 gameId)',
    'function updateGameMetadata(bytes32 gameId, string metadataURI, bytes32 metadataDigest, uint32 schemaVersion, uint32 gameVersion)',
    'function setOperator(bytes32 gameId, address operator, bool enabled)',
    'function transferGameOwnership(bytes32 gameId, address newOwner)',
    'function isOperator(bytes32 gameId, address account) view returns (bool)',
    'function gameExists(bytes32 gameId) view returns (bool)',
    'function getGame(bytes32 gameId) view returns ((address owner, string metadataURI, bytes32 metadataDigest, uint32 schemaVersion, uint32 gameVersion, bool exists))',
    'event GameRegistered(bytes32 indexed gameId, address indexed owner, string metadataURI, bytes32 metadataDigest)',
    'event GameOperatorUpdated(bytes32 indexed gameId, address indexed operator, bool enabled)'
  ],
  identityRegistry: [
    'function createIdentity() returns (bytes32 playerId)',
    'function linkWallet(bytes32 playerId, address wallet)',
    'function unlinkWallet(bytes32 playerId, address wallet)',
    'function transferIdentityOwnership(bytes32 playerId, address newOwner)',
    'function ownerOf(bytes32 playerId) view returns (address)',
    'function playerIdOf(address wallet) view returns (bytes32)',
    'function walletBelongsTo(bytes32 playerId, address wallet) view returns (bool)',
    'event IdentityCreated(bytes32 indexed playerId, address indexed owner)',
    'event WalletLinked(bytes32 indexed playerId, address indexed wallet)',
    'event WalletUnlinked(bytes32 indexed playerId, address indexed wallet)'
  ],
  gameData: [
    'function setGameProfile(bytes32 gameId, bytes32 playerId, string metadataURI, bytes32 metadataDigest)',
    'function setSave(bytes32 gameId, bytes32 playerId, bytes32 slotId, (uint8 storageKind, string uri, bytes32 digest, uint64 size, uint32 schemaVersion) reference_)',
    'function recordScore(bytes32 gameId, bytes32 playerId, bytes32 leaderboardId, uint256 value)',
    'function unlockAchievement(bytes32 gameId, bytes32 playerId, bytes32 achievementId)',
    'function updateMission(bytes32 gameId, bytes32 playerId, bytes32 missionId, bytes32 status)',
    'function addPlaytime(bytes32 gameId, bytes32 playerId, bytes32 sessionId, uint64 secondsAdded)',
    'function recordExperience(bytes32 gameId, bytes32 playerId, uint256 amount, bytes32 reasonId)',
    'function achievementUnlocked(bytes32 gameId, bytes32 playerId, bytes32 achievementId) view returns (bool)',
    'function totalPlaytimeSeconds(bytes32 gameId, bytes32 playerId) view returns (uint256)',
    'function getGameProfile(bytes32 gameId, bytes32 playerId) view returns ((string metadataURI, bytes32 metadataDigest, uint64 updatedAt))',
    'function getLatestSave(bytes32 gameId, bytes32 playerId, bytes32 slotId) view returns (((uint8 storageKind, string uri, bytes32 digest, uint64 size, uint32 schemaVersion) reference_, uint64 updatedAt, uint64 revision))',
    'function getSaveVersions(bytes32 gameId, bytes32 playerId, bytes32 slotId, uint256 offset, uint256 limit) view returns (((uint8 storageKind, string uri, bytes32 digest, uint64 size, uint32 schemaVersion) reference_, uint64 updatedAt, uint64 revision)[])',
    'function getScores(bytes32 gameId, bytes32 playerId, uint256 offset, uint256 limit) view returns ((bytes32 leaderboardId, uint256 value, uint64 recordedAt)[])',
    'function getMission(bytes32 gameId, bytes32 playerId, bytes32 missionId) view returns ((bytes32 status, uint64 updatedAt))',
    'event SaveVersionAdded(bytes32 indexed gameId, bytes32 indexed playerId, bytes32 indexed slotId, uint64 revision, bytes32 digest, string uri)',
    'event ScoreRecorded(bytes32 indexed gameId, bytes32 indexed playerId, bytes32 indexed leaderboardId, uint256 value)',
    'event AchievementUnlocked(bytes32 indexed gameId, bytes32 indexed playerId, bytes32 indexed achievementId)',
    'event PlaytimeAdded(bytes32 indexed gameId, bytes32 indexed playerId, bytes32 indexed sessionId, uint256 secondsAdded)'
  ]
};
