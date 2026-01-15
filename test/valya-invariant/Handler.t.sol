// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import { Test } from "forge-std/Test.sol";
import {console2} from "forge-std/console2.sol";
import {ContestManager} from "src/ContestManager.sol";
import {IERC20} from "lib/openzeppelin-contracts/contracts/token/ERC20/ERC20.sol";
import {ERC20Mock} from "../ERC20Mock.sol";


contract Handler is Test {
    IERC20 token;
    ContestManager manager;
    address owner;
    
    // ghost variables
    uint256 playersBalancesDeltas;
    uint256 sumOfTotalRewards;
    
    constructor(ContestManager _manager, IERC20 _token, address _owner) {
        manager = _manager;
        token = _token;
        owner = _owner;
    }

    //create(by owner) - input uint256 reward
    function createContest(uint256 totalRewards, uint256 playersAmount) public {
        //bound input
        playersAmount = bound(playersAmount, 0, totalRewards); //zero players is tested, 1 wei reward is tested

        // arrange owner
        ERC20Mock(address(token)).mint(owner, totalRewards);
        token.approve(address(manager), totalRewards);

        uint256 oneReward = playersAmount == 0 ? totalRewards : totalRewards / playersAmount;
        uint256 totalRewardsRounded = playersAmount == 0 ? totalRewards : oneReward * playersAmount;
        address[] memory players = new address[](playersAmount);
        uint256[] memory rewards = new uint256[](playersAmount);
        uint256[] memory playersBalancesStart = new uint256[](playersAmount);
        for(uint256 i = 0; i < playersAmount; i++){
            uint256 playerUint256;
            playerUint256 = bound(playerUint256, 1, type(uint160).max);
            address player = address(uint160(playerUint256));
            console2.log("player ", player);
            players[i] = player;
            rewards[i] = oneReward;

            //players balances before
            uint256 playerBalanceStart = token.balanceOf(player);
            playersBalancesStart[i] = playerBalanceStart;
        }
        
        //Act
        address contest = manager.createContest(players, rewards, token, totalRewardsRounded);

        // check players balances deltas
        for (uint256 i = 0; i < players.length; i++){
            uint256 playerBalanceEnd = token.balanceOf(players[i]);
            uint256 playerBalanceDelta = playerBalanceEnd - playersBalancesStart[i];
            
            //update ghost variable
            playersBalancesDeltas += playerBalanceDelta;
        }
        
        //update ghost variable
        sumOfTotalRewards += totalRewardsRounded;

        //function-level assertions
        uint256 contestTotalRewards = manager.getContestTotalRewards(contest);
        assertEq(contestTotalRewards, totalRewardsRounded);
    }

    function getPlayersBalancesDeltas() public view returns(uint256){
        return playersBalancesDeltas;
    }

    function getSumOfTotalRewards() public view returns(uint256){
        return sumOfTotalRewards;
    }
    //fund (by owner)
    //fund (by owner) with claims (by players)
    //closePot(by owner)
}






// createContest - creates Pots - save them

//claim - check balance before, check balance after - store actually transferred for a player
// closeContest - check balance before, check after and store actually transferred to a player
//map(player -> balance) = add here and check this in Invariant
//expose all sumOfPlayersBalances
//expose all sumOfTotalRewards