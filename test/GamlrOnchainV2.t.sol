// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "../contracts/v2/GamlrOnchainV2.sol";

interface Vm {
    function prank(address) external;
    function expectRevert() external;
}

contract GamlrOnchainV2Test {
    Vm private constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    GamlrPlayerIdentityRegistryV2 private identity;
    GamlrGameRegistryV2 private games;
    GamlrGameDataRegistryV2 private data;

    bytes32 private gameId;
    bytes32 private playerId;
    address private operator = address(0xBEEF);

    function setUp() public {
        identity = new GamlrPlayerIdentityRegistryV2();
        games = new GamlrGameRegistryV2();
        data = new GamlrGameDataRegistryV2(address(games), address(identity));

        playerId = identity.createIdentity();
        gameId = games.registerGame(
            "ipfs://game-metadata",
            keccak256("game metadata"),
            1,
            1
        );
        games.setOperatorPermissions(gameId, operator, games.ALL_PERMISSIONS());
        data.setOperatorConsent(gameId, playerId, operator, games.ALL_PERMISSIONS());
    }

    function testGameScopedSaveAndRevisionHistory() public {
        GamlrGameDataRegistryV2.StorageReference memory ref = GamlrGameDataRegistryV2.StorageReference({
            storageKind: 1,
            uri: "ipfs://bafy-save-v1",
            digest: keccak256("save-v1"),
            size: 128,
            schemaVersion: 1
        });

        data.setSave(gameId, playerId, keccak256("slot-1"), ref);

        ref.uri = "ipfs://bafy-save-v2";
        ref.digest = keccak256("save-v2");
        data.setSave(gameId, playerId, keccak256("slot-1"), ref);

        GamlrGameDataRegistryV2.SaveVersion memory latest =
            data.getLatestSave(gameId, playerId, keccak256("slot-1"));
        require(latest.revision == 2, "revision should increment");
        require(latest.reference.digest == keccak256("save-v2"), "latest digest mismatch");

        GamlrGameDataRegistryV2.SaveVersion[] memory history =
            data.getSaveVersions(gameId, playerId, keccak256("slot-1"), 0, 10);
        require(history.length == 2, "history should retain both versions");
    }

    function testOnlyGameOperatorCanRecordAchievements() public {
        bytes32 achievementId = keccak256("first-win");
        vm.prank(operator);
        data.unlockAchievement(gameId, playerId, achievementId);
        require(data.achievementUnlocked(gameId, playerId, achievementId), "achievement missing");
    }

    function testSessionIdPreventsDuplicatePlaytime() public {
        bytes32 sessionId = keccak256("session-1");
        vm.prank(operator);
        data.addPlaytime(gameId, playerId, sessionId, 60);
        require(data.totalPlaytimeSeconds(gameId, playerId) == 60, "playtime mismatch");
    }

    function testIdentityCanLinkAndUnlinkWallet() public {
        address secondary = address(0xCAFE);
        identity.proposeWalletLink(playerId, secondary);
        vm.prank(secondary);
        identity.acceptWalletLink(playerId);
        require(identity.walletBelongsTo(playerId, secondary), "wallet not linked");
        identity.unlinkWallet(playerId, secondary);
        require(!identity.walletBelongsTo(playerId, secondary), "wallet still linked");
    }
    function testPlayerCanRevokeOperatorConsent() public {
        data.setOperatorConsent(gameId, playerId, operator, 0);
        vm.expectRevert();
        vm.prank(operator);
        data.recordScore(gameId, playerId, keccak256("ranked"), 100);
    }

    function testPlayerCanGrantOnlySelectedCapabilities() public {
        games.setOperatorPermissions(gameId, operator, games.ALL_PERMISSIONS());
        data.setOperatorConsent(gameId, playerId, operator, games.PERMISSION_SCORE());
        vm.prank(operator);
        data.recordScore(gameId, playerId, keccak256("ranked"), 100);
        require(data.getScores(gameId, playerId, 0, 10).length == 1, "score not recorded");

        vm.expectRevert();
        vm.prank(operator);
        data.unlockAchievement(gameId, playerId, keccak256("first-win"));
    }


    function testOwnershipTransferRequiresDestinationAcceptance() public {
        address nextOwner = address(0xD00D);
        identity.proposeIdentityOwnership(playerId, nextOwner);
        vm.prank(nextOwner);
        identity.acceptIdentityOwnership(playerId);
        require(identity.ownerOf(playerId) == nextOwner, "ownership not transferred");
        require(!identity.walletBelongsTo(playerId, address(this)), "old owner still linked");
    }

    function testOwnershipRotationInvalidatesPendingWalletLinks() public {
        address pendingWallet = address(0xCAFE);
        address nextOwner = address(0xD00D);
        identity.proposeWalletLink(playerId, pendingWallet);
        identity.proposeIdentityOwnership(playerId, nextOwner);
        vm.prank(nextOwner);
        identity.acceptIdentityOwnership(playerId);

        vm.expectRevert();
        vm.prank(pendingWallet);
        identity.acceptWalletLink(playerId);
    }

    function testDuplicateAchievementAndSessionAreRejected() public {
        bytes32 achievementId = keccak256("first-win");
        vm.prank(operator);
        data.unlockAchievement(gameId, playerId, achievementId);
        vm.expectRevert();
        vm.prank(operator);
        data.unlockAchievement(gameId, playerId, achievementId);

        bytes32 sessionId = keccak256("session-duplicate");
        vm.prank(operator);
        data.addPlaytime(gameId, playerId, sessionId, 30);
        vm.expectRevert();
        vm.prank(operator);
        data.addPlaytime(gameId, playerId, sessionId, 30);
    }

}