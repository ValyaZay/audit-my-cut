// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {IERC20} from "lib/openzeppelin-contracts/contracts/token/ERC20/ERC20.sol";
import {Ownable} from "lib/openzeppelin-contracts/contracts/access/Ownable.sol";

contract Pot is Ownable(msg.sender) {
    error Pot__RewardNotFound();
    error Pot__InsufficientFunds();
    error Pot__StillOpenForClaim();

    address[] private i_players;
    uint256[] private i_rewards;
    address[] private claimants;
    uint256 private immutable i_totalRewards;
    uint256 private immutable i_deployedAt;
    IERC20 private immutable i_token;
    mapping(address => uint256) private playersToRewards;
    uint256 private remainingRewards;
    uint256 private constant managerCutPercent = 10;

    constructor(address[] memory players, uint256[] memory rewards, IERC20 token, uint256 totalRewards) {
        //@V:L no need in this value
        i_players = players;
        //@V:L no need in this value
        i_rewards = rewards;
        i_token = token;
        //@V:L no need in this value
        i_totalRewards = totalRewards;
        remainingRewards = totalRewards;
        i_deployedAt = block.timestamp;

        // i_token.transfer(address(this), i_totalRewards);

        //@V:M:4:COMPOSED what is the boundary for i_players? it may be too gas intensive to deploy this - possible DoS
        //@V:M:5:COMPOSED will revert if players.length > rewards.length - add check in ContestManager
        for (uint256 i = 0; i < i_players.length; i++) {            
            playersToRewards[i_players[i]] = i_rewards[i];
        }
    }

    function claimCut() public {
        address player = msg.sender;
        uint256 reward = playersToRewards[player];
        if (reward <= 0) {
            revert Pot__RewardNotFound();
        }
        playersToRewards[player] = 0;
        //@V:H:9:COMPOSED possible underflow because there is no check for totalRewards == sum of all rewards
        remainingRewards -= reward;
        claimants.push(player);
        _transferReward(player, reward);
    }

    //@V:H:3:COMPOSED closePot may be called several times
    function closePot() external onlyOwner {
        if (block.timestamp - i_deployedAt < 90 days) {
            revert Pot__StillOpenForClaim();
        }
        if (remainingRewards > 0) {
            //@V:H:10:COMPOSED may by economically impractical to closePot - gas may cost more that managerCut
            //@V:E consider to add min value for a reward
            //@V:E to test add a reward [500, 1] - claim 500, 0 manager cut, 0 claimCut - wasted gas
            //@V:E it is still not profitable if all players claim their cuts
            uint256 managerCut = remainingRewards / managerCutPercent;

            //@V:L:11:COMPOSED use safeTransfer
            i_token.transfer(msg.sender, managerCut);

            //@V:H:7:COMPOSED in doc - "the remainder is distributed equally to those who claimed in time!" but it is distributed not among claimants
            // it should be: uint256 claimantCut = (remainingRewards - managerCut) / claimants.length;
            uint256 claimantCut = (remainingRewards - managerCut) / i_players.length; //@V:H:7:COMPOSED - claimantCut is less then should be
            
            //@V:H:8:COMPOSED pot balance holds climantCuts for players that didn't claim -> no way to withdraw -> locked forever

            //@V:H:2:COMPOSED this balance breaks invariant that remainingRewards should be == potBalance

            //@V:M:4:COMPOSED how many claimant may be? possible DOS? 
            for (uint256 i = 0; i < claimants.length; i++) {
                _transferReward(claimants[i], claimantCut);
            }
        }
        //remainingRewards is not zeroed
        // remainingRewards = 0
        //@V:H:2:COMPOSED this breaks invariant 2 that remainingRewards should be == potBalance
        //@V:H:1 - breaks invariant 1 because closePot may be called several times because remainingRewards is not zeroed - try to test with 10 players and 1 claimer
    }

    function _transferReward(address player, uint256 reward) internal {
        //@V:L:11:COMPOSED may return false and not revert - > use safeTransfer
        i_token.transfer(player, reward);
    }

    function getToken() public view returns (IERC20) {
        return i_token;
    }

    function checkCut(address player) public view returns (uint256) {
        return playersToRewards[player];
    }

    function getRemainingRewards() public view returns (uint256) {
        return remainingRewards;
    }
}
