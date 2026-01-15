// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import { Test } from "forge-std/Test.sol";
import {console2} from "forge-std/console2.sol";
import { StdInvariant } from "forge-std/StdInvariant.sol";

contract Invariand is StdInvariant, Test {
    ContestManager manager; //send it to handler


    function statefulFuzz_sumOfBalances_Eq_totalRewards() public view {
        //INVARIANT 1: `conManBalance + player1bal + player2bal + potBal = totalRewards`
        // get all created contests - manager.contests
        uint256 conManBalance = ERC20Mock(weth).balanceOf(manager);
        uint256 sumOfPlayersBalances = handler.getPlayersBalances(); //get from a handler
        uint256 sumOfPotsBalances;
        for(int i = 0; i < contests.length; i++){
           sumOfPotsBalances += ERC20Mock(weth).balanceOf(contests[i]);
        }
        uint256 sumOfTotalRewards = handler.getSumOfTotalRewards();
        
        assertEq(conManBalance + sumOfPlayersBalances + sumOfPotsBalances, sumOfTotalRewards);
    }

    fuction statfulFuzz_remainingRewards_Eq_potBalance() public view {
        // get all created contests - manager.contests
        for(int i = 0; i < contests.length; i++){
            uint256 remainingRewards = Pot(contests[i]).getRemainingRewards();
            uint256 potBalance = ERC20Mock(weth).balanceOf(contests[i]);
            assertEq(remainingRewards, potBalance);
         }
    }
}