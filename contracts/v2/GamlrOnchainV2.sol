// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @title Gamlr Onchain v2 foundations
/// @notice Game-scoped registries with player-controlled identities and scoped game operators.
/// @dev This is a new deployment model. The legacy GamlrOnchainRegistry is intentionally untouched.

interface IGameRegistryV2 {
    function isOperator(bytes32 gameId, address account) external view returns (bool);
    function hasPermission(bytes32 gameId, address account, uint256 permission) external view returns (bool);
    function gameExists(bytes32 gameId) external view returns (bool);
}

interface IPlayerIdentityRegistryV2 {
    function ownerOf(bytes32 playerId) external view returns (address);
    function walletBelongsTo(bytes32 playerId, address wallet) external view returns (bool);
}

/// @notice Registers games and grants narrowly-scoped write access to their operators.
contract GamlrGameRegistryV2 is IGameRegistryV2 {
    uint256 public constant MAX_METADATA_URI_LENGTH = 512;

    error ZeroAddress();
    error UnknownGame();
    error NotGameOwner();
    error NotAuthorized();
    error InvalidMetadata();

    struct Game {
        address owner;
        string metadataURI;
        bytes32 metadataDigest;
        uint32 schemaVersion;
        uint32 gameVersion;
        bool exists;
    }

    mapping(bytes32 => Game) private games;
    uint256 public constant PERMISSION_SAVE = 1 << 0;
    uint256 public constant PERMISSION_SCORE = 1 << 1;
    uint256 public constant PERMISSION_ACHIEVEMENT = 1 << 2;
    uint256 public constant PERMISSION_MISSION = 1 << 3;
    uint256 public constant PERMISSION_PLAYTIME = 1 << 4;
    uint256 public constant PERMISSION_EXPERIENCE = 1 << 5;
    uint256 public constant ALL_PERMISSIONS = (1 << 6) - 1;

    mapping(bytes32 => mapping(address => uint256)) private operatorPermissions;
    uint256 private nonce;

    event GameRegistered(bytes32 indexed gameId, address indexed owner, string metadataURI, bytes32 metadataDigest);
    event GameMetadataUpdated(bytes32 indexed gameId, string metadataURI, bytes32 metadataDigest, uint32 schemaVersion, uint32 gameVersion);
    event GameOperatorPermissionsUpdated(bytes32 indexed gameId, address indexed operator, uint256 permissions);
    event GameOwnershipTransferred(bytes32 indexed gameId, address indexed previousOwner, address indexed newOwner);

    modifier onlyGameOwner(bytes32 gameId) {
        if (!games[gameId].exists) revert UnknownGame();
        if (games[gameId].owner != msg.sender) revert NotGameOwner();
        _;
    }

    function registerGame(
        string calldata metadataURI,
        bytes32 metadataDigest,
        uint32 schemaVersion,
        uint32 gameVersion
    ) external returns (bytes32 gameId) {
        if (bytes(metadataURI).length == 0 || bytes(metadataURI).length > MAX_METADATA_URI_LENGTH || metadataDigest == bytes32(0) || schemaVersion == 0 || gameVersion == 0) {
            revert InvalidMetadata();
        }
        gameId = keccak256(abi.encode("GAMLR_GAME_V2", block.chainid, msg.sender, nonce++));
        games[gameId] = Game(msg.sender, metadataURI, metadataDigest, schemaVersion, gameVersion, true);
        emit GameRegistered(gameId, msg.sender, metadataURI, metadataDigest);
    }

    function updateGameMetadata(
        bytes32 gameId,
        string calldata metadataURI,
        bytes32 metadataDigest,
        uint32 schemaVersion,
        uint32 gameVersion
    ) external onlyGameOwner(gameId) {
        if (bytes(metadataURI).length == 0 || bytes(metadataURI).length > MAX_METADATA_URI_LENGTH || metadataDigest == bytes32(0) || schemaVersion == 0 || gameVersion == 0) {
            revert InvalidMetadata();
        }
        Game storage game = games[gameId];
        game.metadataURI = metadataURI;
        game.metadataDigest = metadataDigest;
        game.schemaVersion = schemaVersion;
        game.gameVersion = gameVersion;
        emit GameMetadataUpdated(gameId, metadataURI, metadataDigest, schemaVersion, gameVersion);
    }

    function setOperatorPermissions(bytes32 gameId, address operator, uint256 permissions) external onlyGameOwner(gameId) {
        if (operator == address(0)) revert ZeroAddress();
        if ((permissions & ~ALL_PERMISSIONS) != 0) revert NotAuthorized();
        operatorPermissions[gameId][operator] = permissions;
        emit GameOperatorPermissionsUpdated(gameId, operator, permissions);
    }

    function transferGameOwnership(bytes32 gameId, address newOwner) external onlyGameOwner(gameId) {
        if (newOwner == address(0)) revert ZeroAddress();
        address previous = games[gameId].owner;
        delete operatorPermissions[gameId][previous];
        games[gameId].owner = newOwner;
        emit GameOwnershipTransferred(gameId, previous, newOwner);
    }

    function isOperator(bytes32 gameId, address account) external view returns (bool) {
        return games[gameId].exists &&
            (games[gameId].owner == account || operatorPermissions[gameId][account] != 0);
    }

    function hasPermission(bytes32 gameId, address account, uint256 permission) external view returns (bool) {
        if (!games[gameId].exists || permission == 0) return false;
        if (games[gameId].owner == account) return true;
        return (operatorPermissions[gameId][account] & permission) == permission;
    }

    function getOperatorPermissions(bytes32 gameId, address operator) external view returns (uint256) {
        return operatorPermissions[gameId][operator];
    }

    function gameExists(bytes32 gameId) external view returns (bool) {
        return games[gameId].exists;
    }

    function getGame(bytes32 gameId) external view returns (Game memory) {
        return games[gameId];
    }
}

/// @notice Wallet-independent player IDs with explicit wallet linking and owner rotation.
contract GamlrPlayerIdentityRegistryV2 is IPlayerIdentityRegistryV2 {
    error ZeroAddress();
    error IdentityAlreadyExists();
    error IdentityNotFound();
    error NotIdentityOwner();
    error WalletAlreadyLinked();
    error CannotUnlinkOwner();

    struct Identity {
        address owner;
        bool exists;
    }

    mapping(bytes32 => Identity) private identities;
    mapping(address => bytes32) private walletToPlayerId;
    mapping(address => uint256) private nonces;
    mapping(bytes32 => mapping(address => bool)) public pendingWalletLinks;
    mapping(bytes32 => mapping(address => uint256)) public pendingWalletLinkEpoch;
    mapping(bytes32 => uint256) public identityEpoch;
    mapping(bytes32 => address) public pendingIdentityOwner;

    event IdentityCreated(bytes32 indexed playerId, address indexed owner);
    event WalletLinkProposed(bytes32 indexed playerId, address indexed wallet);
    event WalletLinked(bytes32 indexed playerId, address indexed wallet);
    event WalletUnlinked(bytes32 indexed playerId, address indexed wallet);
    event IdentityOwnershipProposed(bytes32 indexed playerId, address indexed proposedOwner);
    event IdentityOwnershipTransferred(bytes32 indexed playerId, address indexed previousOwner, address indexed newOwner);

    modifier onlyIdentityOwner(bytes32 playerId) {
        if (!identities[playerId].exists) revert IdentityNotFound();
        if (identities[playerId].owner != msg.sender) revert NotIdentityOwner();
        _;
    }

    function createIdentity() external returns (bytes32 playerId) {
        if (walletToPlayerId[msg.sender] != bytes32(0)) revert WalletAlreadyLinked();
        playerId = keccak256(abi.encode("GAMLR_PLAYER_V2", msg.sender, nonces[msg.sender]++));
        if (identities[playerId].exists) revert IdentityAlreadyExists();
        identities[playerId] = Identity(msg.sender, true);
        walletToPlayerId[msg.sender] = playerId;
        emit IdentityCreated(playerId, msg.sender);
    }

    /// @notice Identity owner proposes a link; the target wallet must accept it itself.
    function proposeWalletLink(bytes32 playerId, address wallet) external onlyIdentityOwner(playerId) {
        if (wallet == address(0)) revert ZeroAddress();
        if (walletToPlayerId[wallet] != bytes32(0)) revert WalletAlreadyLinked();
        pendingWalletLinks[playerId][wallet] = true;
        pendingWalletLinkEpoch[playerId][wallet] = identityEpoch[playerId];
        emit WalletLinkProposed(playerId, wallet);
    }

    function acceptWalletLink(bytes32 playerId) external {
        if (!identities[playerId].exists) revert IdentityNotFound();
        if (
            !pendingWalletLinks[playerId][msg.sender] ||
            pendingWalletLinkEpoch[playerId][msg.sender] != identityEpoch[playerId]
        ) revert NotIdentityOwner();
        if (walletToPlayerId[msg.sender] != bytes32(0)) revert WalletAlreadyLinked();
        delete pendingWalletLinks[playerId][msg.sender];
        delete pendingWalletLinkEpoch[playerId][msg.sender];
        walletToPlayerId[msg.sender] = playerId;
        emit WalletLinked(playerId, msg.sender);
    }

    function unlinkWallet(bytes32 playerId, address wallet) external onlyIdentityOwner(playerId) {
        if (wallet == identities[playerId].owner) revert CannotUnlinkOwner();
        if (walletToPlayerId[wallet] != playerId) revert IdentityNotFound();
        delete walletToPlayerId[wallet];
        emit WalletUnlinked(playerId, wallet);
    }

    /// @notice Ownership changes are two-step so the destination wallet must consent.
    function proposeIdentityOwnership(bytes32 playerId, address newOwner) external onlyIdentityOwner(playerId) {
        if (newOwner == address(0)) revert ZeroAddress();
        bytes32 existing = walletToPlayerId[newOwner];
        if (existing != bytes32(0) && existing != playerId) revert WalletAlreadyLinked();
        pendingIdentityOwner[playerId] = newOwner;
        emit IdentityOwnershipProposed(playerId, newOwner);
    }

    function acceptIdentityOwnership(bytes32 playerId) external {
        if (!identities[playerId].exists) revert IdentityNotFound();
        if (pendingIdentityOwner[playerId] != msg.sender) revert NotIdentityOwner();
        bytes32 existing = walletToPlayerId[msg.sender];
        if (existing != bytes32(0) && existing != playerId) revert WalletAlreadyLinked();
        address previous = identities[playerId].owner;
        delete walletToPlayerId[previous];
        identities[playerId].owner = msg.sender;
        walletToPlayerId[msg.sender] = playerId;
        delete pendingIdentityOwner[playerId];
        identityEpoch[playerId] += 1;
        emit IdentityOwnershipTransferred(playerId, previous, msg.sender);
    }

    function cancelWalletLink(bytes32 playerId, address wallet) external onlyIdentityOwner(playerId) {
        delete pendingWalletLinks[playerId][wallet];
        delete pendingWalletLinkEpoch[playerId][wallet];
    }

    function cancelIdentityOwnership(bytes32 playerId) external onlyIdentityOwner(playerId) {
        delete pendingIdentityOwner[playerId];
    }

    function ownerOf(bytes32 playerId) external view returns (address) {
        return identities[playerId].owner;
    }

    function playerIdOf(address wallet) external view returns (bytes32) {
        return walletToPlayerId[wallet];
    }

    function walletBelongsTo(bytes32 playerId, address wallet) external view returns (bool) {
        return identities[playerId].exists && walletToPlayerId[wallet] == playerId;
    }
}

/// @notice Game-scoped saves and progression. Large payloads stay off-chain; only typed commitments are stored here.
contract GamlrGameDataRegistryV2 {
    uint256 public constant MAX_METADATA_URI_LENGTH = 512;
    uint256 public constant MAX_STORAGE_URI_LENGTH = 512;

    error UnknownGame();
    error UnknownPlayer();
    error NotAuthorized();
    error InvalidReference();
    error InvalidPage();
    error DuplicateEvent();

    uint8 public constant STORAGE_IPFS = 1;
    uint8 public constant STORAGE_ARWEAVE = 2;
    uint8 public constant STORAGE_HTTPS = 3;

    struct StorageReference {
        uint8 storageKind;
        string uri;
        bytes32 digest;
        uint64 size;
        uint32 schemaVersion;
    }

    struct SaveVersion {
        StorageReference reference;
        uint64 updatedAt;
        uint64 revision;
    }

    struct Score {
        bytes32 leaderboardId;
        uint256 value;
        uint64 recordedAt;
    }

    struct Mission {
        bytes32 status;
        uint64 updatedAt;
    }

    struct GameProfile {
        string metadataURI;
        bytes32 metadataDigest;
        uint64 updatedAt;
    }

    IGameRegistryV2 public immutable gameRegistry;
    IPlayerIdentityRegistryV2 public immutable identityRegistry;

    mapping(bytes32 => mapping(bytes32 => GameProfile)) private gameProfiles;
    mapping(bytes32 => mapping(bytes32 => mapping(bytes32 => SaveVersion[]))) private saveHistory;
    mapping(bytes32 => mapping(bytes32 => Score[])) private scores;
    mapping(bytes32 => mapping(bytes32 => mapping(bytes32 => bool))) public achievementUnlocked;
    mapping(bytes32 => mapping(bytes32 => bytes32[])) private achievementKeys;
    mapping(bytes32 => mapping(bytes32 => mapping(bytes32 => Mission))) private missions;
    mapping(bytes32 => mapping(bytes32 => uint256)) public totalPlaytimeSeconds;
    mapping(bytes32 => mapping(bytes32 => mapping(address => uint256))) public playerOperatorConsent;
    mapping(bytes32 => mapping(bytes32 => mapping(bytes32 => bool))) private consumedSessionIds;

    event GameProfileUpdated(bytes32 indexed gameId, bytes32 indexed playerId, string metadataURI, bytes32 metadataDigest);
    event PlayerOperatorConsentUpdated(bytes32 indexed gameId, bytes32 indexed playerId, address indexed operator, uint256 permissions);
    event SaveVersionAdded(bytes32 indexed gameId, bytes32 indexed playerId, bytes32 indexed slotId, uint64 revision, bytes32 digest, string uri);
    event ScoreRecorded(bytes32 indexed gameId, bytes32 indexed playerId, bytes32 indexed leaderboardId, uint256 value);
    event AchievementUnlocked(bytes32 indexed gameId, bytes32 indexed playerId, bytes32 indexed achievementId);
    event MissionUpdated(bytes32 indexed gameId, bytes32 indexed playerId, bytes32 indexed missionId, bytes32 status);
    event PlaytimeAdded(bytes32 indexed gameId, bytes32 indexed playerId, bytes32 indexed sessionId, uint256 secondsAdded);
    event ExperienceRecorded(bytes32 indexed gameId, bytes32 indexed playerId, uint256 amount, bytes32 indexed reasonId);

    constructor(address gameRegistryAddress, address identityRegistryAddress) {
        if (gameRegistryAddress == address(0) || identityRegistryAddress == address(0)) revert NotAuthorized();
        gameRegistry = IGameRegistryV2(gameRegistryAddress);
        identityRegistry = IPlayerIdentityRegistryV2(identityRegistryAddress);
    }

    modifier validGame(bytes32 gameId) {
        if (!gameRegistry.gameExists(gameId)) revert UnknownGame();
        _;
    }

    modifier playerOrSaveOperator(bytes32 gameId, bytes32 playerId) {
        if (identityRegistry.ownerOf(playerId) == address(0)) revert UnknownPlayer();
        if (
            !identityRegistry.walletBelongsTo(playerId, msg.sender) &&
            !_operatorAuthorized(gameId, playerId, msg.sender, 1 << 0)
        ) revert NotAuthorized();
        _;
    }

    modifier onlyGameOperator(bytes32 gameId, bytes32 playerId, uint256 permission) {
        if (identityRegistry.ownerOf(playerId) == address(0)) revert UnknownPlayer();
        if (!_operatorAuthorized(gameId, playerId, msg.sender, permission)) revert NotAuthorized();
        _;
    }

    /// @notice The player explicitly consents to a game's operator writing selected data categories.
    /// @dev Consent is per game, player, operator, and capability; the player can revoke it at any time.
    function setOperatorConsent(
        bytes32 gameId,
        bytes32 playerId,
        address operator,
        uint256 permissions
    ) external validGame(gameId) {
        if (identityRegistry.ownerOf(playerId) == address(0)) revert UnknownPlayer();
        if (!identityRegistry.walletBelongsTo(playerId, msg.sender) || operator == address(0)) revert NotAuthorized();
        if ((permissions & ~uint256(63)) != 0) revert NotAuthorized();
        for (uint256 permission = 1; permission <= (1 << 5); permission <<= 1) {
            if ((permissions & permission) != 0 && !gameRegistry.hasPermission(gameId, operator, permission)) {
                revert NotAuthorized();
            }
        }
        playerOperatorConsent[gameId][playerId][operator] = permissions;
        emit PlayerOperatorConsentUpdated(gameId, playerId, operator, permissions);
    }

    function _operatorAuthorized(
        bytes32 gameId,
        bytes32 playerId,
        address operator,
        uint256 permission
    ) private view returns (bool) {
        return gameRegistry.hasPermission(gameId, operator, permission) &&
            (playerOperatorConsent[gameId][playerId][operator] & permission) == permission;
    }

    function setGameProfile(
        bytes32 gameId,
        bytes32 playerId,
        string calldata metadataURI,
        bytes32 metadataDigest
    ) external validGame(gameId) {
        if (identityRegistry.ownerOf(playerId) == address(0)) revert UnknownPlayer();
        if (!identityRegistry.walletBelongsTo(playerId, msg.sender)) revert NotAuthorized();
        if (bytes(metadataURI).length == 0 || bytes(metadataURI).length > MAX_METADATA_URI_LENGTH || metadataDigest == bytes32(0)) revert InvalidReference();
        gameProfiles[gameId][playerId] = GameProfile(metadataURI, metadataDigest, uint64(block.timestamp));
        emit GameProfileUpdated(gameId, playerId, metadataURI, metadataDigest);
    }

    function setSave(
        bytes32 gameId,
        bytes32 playerId,
        bytes32 slotId,
        StorageReference calldata reference_
    ) external validGame(gameId) playerOrSaveOperator(gameId, playerId) {
        if (slotId == bytes32(0)) revert InvalidReference();
        _validateReference(reference_);
        SaveVersion[] storage versions = saveHistory[gameId][playerId][slotId];
        uint64 revision = uint64(versions.length + 1);
        versions.push(SaveVersion(reference_, uint64(block.timestamp), revision));
        emit SaveVersionAdded(gameId, playerId, slotId, revision, reference_.digest, reference_.uri);
    }

    function recordScore(
        bytes32 gameId,
        bytes32 playerId,
        bytes32 leaderboardId,
        uint256 value
    ) external validGame(gameId) onlyGameOperator(gameId, playerId, 1 << 1) {
        if (leaderboardId == bytes32(0)) revert InvalidReference();
        scores[gameId][playerId].push(Score(leaderboardId, value, uint64(block.timestamp)));
        emit ScoreRecorded(gameId, playerId, leaderboardId, value);
    }

    function unlockAchievement(
        bytes32 gameId,
        bytes32 playerId,
        bytes32 achievementId
    ) external validGame(gameId) onlyGameOperator(gameId, playerId, 1 << 2) {
        if (achievementId == bytes32(0)) revert InvalidReference();
        if (achievementUnlocked[gameId][playerId][achievementId]) revert DuplicateEvent();
        achievementUnlocked[gameId][playerId][achievementId] = true;
        achievementKeys[gameId][playerId].push(achievementId);
        emit AchievementUnlocked(gameId, playerId, achievementId);
    }

    function updateMission(
        bytes32 gameId,
        bytes32 playerId,
        bytes32 missionId,
        bytes32 status
    ) external validGame(gameId) onlyGameOperator(gameId, playerId, 1 << 3) {
        if (missionId == bytes32(0) || status == bytes32(0)) revert InvalidReference();
        missions[gameId][playerId][missionId] = Mission(status, uint64(block.timestamp));
        emit MissionUpdated(gameId, playerId, missionId, status);
    }

    function addPlaytime(
        bytes32 gameId,
        bytes32 playerId,
        bytes32 sessionId,
        uint64 secondsAdded
    ) external validGame(gameId) onlyGameOperator(gameId, playerId, 1 << 4) {
        if (sessionId == bytes32(0) || secondsAdded == 0) revert InvalidReference();
        if (consumedSessionIds[gameId][playerId][sessionId]) revert DuplicateEvent();
        consumedSessionIds[gameId][playerId][sessionId] = true;
        totalPlaytimeSeconds[gameId][playerId] += secondsAdded;
        emit PlaytimeAdded(gameId, playerId, sessionId, secondsAdded);
    }

    function recordExperience(
        bytes32 gameId,
        bytes32 playerId,
        uint256 amount,
        bytes32 reasonId
    ) external validGame(gameId) onlyGameOperator(gameId, playerId, 1 << 5) {
        if (reasonId == bytes32(0)) revert InvalidReference();
        emit ExperienceRecorded(gameId, playerId, amount, reasonId);
    }

    function getGameProfile(bytes32 gameId, bytes32 playerId) external view returns (GameProfile memory) {
        return gameProfiles[gameId][playerId];
    }

    function getLatestSave(bytes32 gameId, bytes32 playerId, bytes32 slotId) external view returns (SaveVersion memory) {
        SaveVersion[] storage versions = saveHistory[gameId][playerId][slotId];
        if (versions.length == 0) revert InvalidReference();
        return versions[versions.length - 1];
    }

    function getSaveVersions(
        bytes32 gameId,
        bytes32 playerId,
        bytes32 slotId,
        uint256 offset,
        uint256 limit
    ) external view returns (SaveVersion[] memory page) {
        if (limit == 0 || limit > 100) revert InvalidPage();
        SaveVersion[] storage versions = saveHistory[gameId][playerId][slotId];
        if (offset >= versions.length) return new SaveVersion[](0);
        uint256 end = offset + limit;
        if (end > versions.length) end = versions.length;
        page = new SaveVersion[](end - offset);
        for (uint256 i; i < page.length; ++i) page[i] = versions[offset + i];
    }

    function getScores(
        bytes32 gameId,
        bytes32 playerId,
        uint256 offset,
        uint256 limit
    ) external view returns (Score[] memory page) {
        if (limit == 0 || limit > 100) revert InvalidPage();
        Score[] storage entries = scores[gameId][playerId];
        if (offset >= entries.length) return new Score[](0);
        uint256 end = offset + limit;
        if (end > entries.length) end = entries.length;
        page = new Score[](end - offset);
        for (uint256 i; i < page.length; ++i) page[i] = entries[offset + i];
    }

    function getAchievementIds(
        bytes32 gameId,
        bytes32 playerId,
        uint256 offset,
        uint256 limit
    ) external view returns (bytes32[] memory page) {
        if (limit == 0 || limit > 100) revert InvalidPage();
        bytes32[] storage entries = achievementKeys[gameId][playerId];
        if (offset >= entries.length) return new bytes32[](0);
        uint256 end = offset + limit;
        if (end > entries.length) end = entries.length;
        page = new bytes32[](end - offset);
        for (uint256 i; i < page.length; ++i) page[i] = entries[offset + i];
    }

    function getMission(bytes32 gameId, bytes32 playerId, bytes32 missionId) external view returns (Mission memory) {
        return missions[gameId][playerId][missionId];
    }

    function _validateReference(StorageReference calldata reference_) private pure {
        if (
            reference_.storageKind < STORAGE_IPFS ||
            reference_.storageKind > STORAGE_HTTPS ||
            bytes(reference_.uri).length > MAX_STORAGE_URI_LENGTH ||
            reference_.digest == bytes32(0) ||
            reference_.size == 0 ||
            reference_.schemaVersion == 0 ||
            !_uriMatchesKind(reference_.uri, reference_.storageKind)
        ) revert InvalidReference();
    }

    function _uriMatchesKind(string calldata uri, uint8 storageKind) private pure returns (bool) {
        bytes memory value = bytes(uri);
        if (storageKind == STORAGE_IPFS) return _startsWith(value, "ipfs://");
        if (storageKind == STORAGE_ARWEAVE) return _startsWith(value, "ar://");
        if (storageKind == STORAGE_HTTPS) return _startsWith(value, "https://");
        return false;
    }

    function _startsWith(bytes memory value, string memory prefix) private pure returns (bool) {
        bytes memory expected = bytes(prefix);
        if (value.length <= expected.length) return false;
        for (uint256 i; i < expected.length; ++i) {
            if (value[i] != expected[i]) return false;
        }
        return true;
    }
}
