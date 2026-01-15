// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import { Test } from "forge-std/Test.sol";
import {console2} from "forge-std/console2.sol";
import { StdInvariant } from "forge-std/StdInvariant.sol";
import {ContestManager} from "src/ContestManager.sol";
import {IERC20} from "lib/openzeppelin-contracts/contracts/token/ERC20/ERC20.sol";
import {ERC20Mock} from "../ERC20Mock.sol";
import {Handler} from "./Handler.t.sol";

contract Invariant is StdInvariant, Test {
    uint256 public constant STARTING_OWNER_BALANCE = 10 ether;
    ContestManager manager; //send it to handler
    address owner = makeAddr("owner");
    Handler handler;
    IERC20 weth;

    function setUp() public {
        vm.prank(owner);
        manager = new ContestManager();
        weth = new ERC20Mock("WETH", "WETH", owner, STARTING_OWNER_BALANCE);
        

        ////////// HANDLER SETUP ///////////// 
        handler = new Handler(manager, IERC20(weth), owner);

        bytes4[] memory handlerSelectors = new bytes4[](1);
        handlerSelectors[0] = handler.createContest.selector;
        targetSelector(FuzzSelector({ addr: address(handler), selectors: handlerSelectors}));
        targetContract(address(handler));
        targetSender(owner);
    }

    function invariant_sumOfBalances_Eq_totalRewards() public view {
        //INVARIANT 1: `conManBalance + player1bal + player2bal + potBal = totalRewards`
        uint256 sumOfPotsBalances;
        address[] memory contests = manager.getContests();
        for(uint256 i = 0; i < contests.length; i++){
           sumOfPotsBalances += weth.balanceOf(contests[i]);
        }
        uint256 sumOfTotalRewards = handler.getSumOfTotalRewards();
        uint256 conManBalance = weth.balanceOf(address(manager));
        uint256 sumOfPlayersBalances = handler.getPlayersBalancesDeltas();
        assertEq(conManBalance + sumOfPlayersBalances + sumOfPotsBalances, sumOfTotalRewards);
    }
/*
    function invariant_remainingRewards_Eq_potBalance() public view {
        //conditional invariant
        // get all created contests - manager.contests
        for(int i = 0; i < contests.length; i++){
            uint256 remainingRewards = Pot(contests[i]).getRemainingRewards();
            uint256 potBalance = ERC20Mock(weth).balanceOf(contests[i]);
            if(!funded) {
                assertGt(remainingRewards, potBalance);
                return;
            }
            assertEq(remainingRewards, potBalance);            
         }
    }

    function afterInvariant_fundsCanExitSystem() public view {
        // put statistics here
        // pot.withdraw()... - does not exist
        // conMan.withdraw()... - does not exist
    }
    */
}