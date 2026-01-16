// SPDX-License-Identifier: MIT

pragma solidity ^0.8.20;

import {ContestManager} from "../src/ContestManager.sol";
import {Test, console} from "lib/forge-std/src/Test.sol";
import {IERC20} from "lib/openzeppelin-contracts/contracts/token/ERC20/ERC20.sol";
import {ERC20Mock} from "./ERC20Mock.sol";
import {Pot} from "../src/Pot.sol";
import {Strings} from "@openzeppelin/contracts/utils/Strings.sol";
import {stdError} from "forge-std/StdError.sol";

contract TestMyCut is Test {
    using Strings for uint256;

    address conMan;
    address player1 = makeAddr("player1");
    address player2 = makeAddr("player2");
    address[] players = [player1, player2];
    uint256 public constant STARTING_USER_BALANCE = 1000 ether;
    ERC20Mock weth;
    address contest;
    address[] totalContests;
    uint256[] rewards = [3, 1];
    address user = makeAddr("user");
    uint256 totalRewards = 4;

    function setUp() public {
        vm.startPrank(user);
        // DeployContestManager deploy = new DeployContestManager();
        conMan = address(new ContestManager());
        weth = new ERC20Mock("WETH", "WETH", msg.sender, 1000e8);
        // console.log("WETH Address: ", address(weth));
        // console.log("Test Address: ", address(this));
        console.log("User Address: ", user);
        // (conMan) = deploy.run();
        console.log("Contest Manager Address 1: ", address(conMan));
        vm.stopPrank();
    }

    modifier mintAndApproveTokens() {
        console.log("Minting tokens to: ", user);
        vm.startPrank(user);
        ERC20Mock(weth).mint(user, STARTING_USER_BALANCE);
        ERC20Mock(weth).approve(conMan, STARTING_USER_BALANCE);
        console.log("Approved tokens to: ", address(conMan));
        vm.stopPrank();
        _;
    }

    function testCanCreatePot() public mintAndApproveTokens {
        console.log("Contest Manager Owner: ", ContestManager(conMan).owner());
        console.log("msg.sender: ", msg.sender);
        vm.startPrank(user);
        contest = ContestManager(conMan).createContest(players, rewards, IERC20(ERC20Mock(weth)), 4);
        totalContests = ContestManager(conMan).getContests();
        vm.stopPrank();
        assertEq(totalContests.length, 1);
    }

    function test_unboundPlayersAmount_causeOutOfGas_unit() public {
        uint256 playersAmount    = 14430;
        uint256 totalRewardLocal = 29944268698381597;
                            //     551220510825990797528

        address[] memory playersLocal = new address[](playersAmount);
        uint256[] memory rewardsLocal = new uint256[](playersAmount);
        uint256 oneReward = totalRewardLocal / playersAmount;
        console.log("oneReward ", oneReward.toString());
        //2075859181863
        //2075859181863
        uint256 totalRewardsRounded = oneReward * playersAmount;

         for(uint256 i = 0; i < playersAmount; i++){
            address player = vm.randomAddress();
            //console.log("player ", player);
            playersLocal[i] = player;
            rewardsLocal[i] = oneReward;
         }
         uint256 length = playersLocal.length;
         console.log("playersLocal.length ", length.toString());
        vm.prank(user);
        ContestManager(conMan).createContest(playersLocal, rewardsLocal, IERC20(ERC20Mock(weth)), totalRewardsRounded);
        
    }

    function test_unboundPlayersAmount_causeOutOfGas_fuzzTotalReward(uint256 totalRewardsFuzz) public {
        uint256 playersAmount = 1400;
        
        totalRewardsFuzz = bound(totalRewardsFuzz, playersAmount, type(uint96).max);
        //playersAmount = bound(playersAmount, 0, playersAmountWhenOutOfGaz); //zero players is tested, 1 wei reward is tested
      
        // arrange owner
        uint256 currentUserBalance = ERC20Mock(address(weth)).balanceOf(user); //to prevent overflow on mint
        console.log("totalRewardsFuzz ", totalRewardsFuzz);
        uint256 wethTotalSupply = weth.totalSupply();
        console.log("totalSupply ", wethTotalSupply);
        if(currentUserBalance + wethTotalSupply < totalRewardsFuzz){
            ERC20Mock(address(weth)).mint(user, totalRewardsFuzz - currentUserBalance - wethTotalSupply);
        }
        
        weth.approve(address(conMan), totalRewardsFuzz);

        uint256 oneReward = playersAmount == 0 ? totalRewardsFuzz : totalRewardsFuzz / playersAmount;
        uint256 totalRewardsRounded = playersAmount == 0 ? totalRewardsFuzz : oneReward * playersAmount;
      
        address[] memory playersLocal = new address[](playersAmount);
        uint256[] memory rewardsLocal = new uint256[](playersAmount);

         for(uint256 i = 0; i < playersAmount; i++){
            address player = vm.randomAddress();
            //console.log("player ", player);
            playersLocal[i] = player;
            rewardsLocal[i] = oneReward;
         }
        vm.prank(user);
        ContestManager(conMan).createContest(playersLocal, rewardsLocal, IERC20(ERC20Mock(weth)), totalRewardsRounded);
        
    }

    function test_unboundPlayersAmount_cause_OutOfGas_and_memoryOOG_fuzz(uint256 totalRewardsFuzz, uint256 playersAmount) public {
        uint256 playersAmountWhenOutOfGaz = 14430; //test will not fail when 14429
        
        totalRewardsFuzz = bound(totalRewardsFuzz, playersAmountWhenOutOfGaz, type(uint96).max);
        playersAmount = bound(playersAmount, 0, playersAmountWhenOutOfGaz); //zero players is tested, 1 wei reward is tested
      
        // arrange owner
        uint256 currentUserBalance = ERC20Mock(address(weth)).balanceOf(user); 
        uint256 wethTotalSupply = weth.totalSupply();
        
        //to prevent overflow on mint consider totalSupply as well
        if(currentUserBalance + wethTotalSupply < totalRewardsFuzz){
            ERC20Mock(address(weth)).mint(user, totalRewardsFuzz - currentUserBalance - wethTotalSupply);
        }
        
        weth.approve(address(conMan), totalRewardsFuzz);

        uint256 oneReward = playersAmount == 0 ? totalRewardsFuzz : totalRewardsFuzz / playersAmount;
        uint256 totalRewardsRounded = playersAmount == 0 ? totalRewardsFuzz : oneReward * playersAmount;
      
        address[] memory playersLocal = new address[](playersAmount);
        uint256[] memory rewardsLocal = new uint256[](playersAmount);

         for(uint256 i = 0; i < playersAmount; i++){
            address player = vm.randomAddress();
            playersLocal[i] = player;
            rewardsLocal[i] = oneReward;
         }
        vm.prank(user);
        ContestManager(conMan).createContest(playersLocal, rewardsLocal, IERC20(ERC20Mock(weth)), totalRewardsRounded);
    }

    function testCanFundPot() public mintAndApproveTokens {
        vm.startPrank(user);
        contest = ContestManager(conMan).createContest(players, rewards, IERC20(ERC20Mock(weth)), 4);
        ContestManager(conMan).fundContest(0);
        vm.stopPrank();
        assertEq(ERC20Mock(weth).balanceOf(contest), 4);
    }

    function testCanClaimCut() public mintAndApproveTokens {
        vm.startPrank(user);
        contest = ContestManager(conMan).createContest(players, rewards, IERC20(ERC20Mock(weth)), 4);
        ContestManager(conMan).fundContest(0);
        vm.stopPrank();
        // player balance before
        uint256 balanceBefore = ERC20Mock(weth).balanceOf(player1);
        vm.startPrank(player1);
        Pot(contest).claimCut();
        vm.stopPrank();
        // player balance after
        uint256 balanceAfter = ERC20Mock(weth).balanceOf(player1);
        console.log("balanceBefore ", balanceBefore);
        console.log("balanceAfter ", balanceAfter);
        assert(balanceAfter > balanceBefore);
    }

    function testCantCloseContestEarly() public mintAndApproveTokens {
        vm.startPrank(user);
        contest = ContestManager(conMan).createContest(players, rewards, IERC20(ERC20Mock(weth)), 4);
        ContestManager(conMan).fundContest(0);
        vm.expectRevert();
        ContestManager(conMan).closeContest(contest);
        vm.stopPrank();
    }

    function testGetRemainingRewards() public mintAndApproveTokens {
        vm.startPrank(user);
        contest = ContestManager(conMan).createContest(players, rewards, IERC20(ERC20Mock(weth)), 4);
        ContestManager(conMan).fundContest(0);
        uint256 balanceContest = ERC20Mock(weth).balanceOf(conMan);
        console.log("balanceContest ", balanceContest);
        vm.stopPrank();

        uint256 balanceBefore = ERC20Mock(weth).balanceOf(player1);
        vm.startPrank(player1);
        Pot(contest).claimCut();
        vm.stopPrank();
        uint256 balanceAfter = ERC20Mock(weth).balanceOf(player1);
        console.log("balanceBefore ", balanceBefore.toString());
        console.log("balanceAfter ", balanceAfter.toString());

        uint256 remainingRewards = Pot(contest).getRemainingRewards();
        console.log("remainingRewards ", remainingRewards.toString());
        assert(remainingRewards < 4);
    }

    function testGetTotalRewards() public mintAndApproveTokens {
        vm.startPrank(user);
        contest = ContestManager(conMan).createContest(players, rewards, IERC20(ERC20Mock(weth)), 4);
        ContestManager(conMan).fundContest(0);
        vm.stopPrank();

        uint256 rewardsSum = ContestManager(conMan).getContestTotalRewards(contest);
        assertEq(rewardsSum, 4);
    }

    function testCanAddMultipleContests() public mintAndApproveTokens {
        vm.startPrank(user);
        contest = ContestManager(conMan).createContest(players, rewards, IERC20(ERC20Mock(weth)), 4);
        ContestManager(conMan).fundContest(0);
        contest = ContestManager(conMan).createContest(players, rewards, IERC20(ERC20Mock(weth)), 4);
        ContestManager(conMan).fundContest(1);
        vm.stopPrank();

        address[] memory contests = ContestManager(conMan).getContests();
        uint256 totalBalance = 0;
        for (uint256 i = 0; i < contests.length; i++) {
            totalBalance += ERC20Mock(weth).balanceOf(contests[i]);
        }
        console.log("Total Balance: ", totalBalance);
        assertEq(totalBalance, 8);
    }

    function testCanGetContests() public mintAndApproveTokens {
        vm.startPrank(user);
        contest = ContestManager(conMan).createContest(players, rewards, IERC20(ERC20Mock(weth)), 4);
        ContestManager(conMan).fundContest(0);
        contest = ContestManager(conMan).createContest(players, rewards, IERC20(ERC20Mock(weth)), 4);
        ContestManager(conMan).fundContest(1);
        vm.stopPrank();

        address[] memory contests = ContestManager(conMan).getContests();
        assertEq(contests.length, 2);
    }

    function testCanCloseContest() public mintAndApproveTokens {
        vm.startPrank(user);
        contest = ContestManager(conMan).createContest(players, rewards, IERC20(ERC20Mock(weth)), 4);
        ContestManager(conMan).fundContest(0);
        vm.stopPrank();

        vm.startPrank(player1);
        Pot(contest).claimCut();
        vm.stopPrank();
        vm.startPrank(player2);
        Pot(contest).claimCut();
        vm.stopPrank();

        vm.warp(91 days);

        vm.startPrank(user);
        ContestManager(conMan).closeContest(contest);
        vm.stopPrank();
    }

    function testUnclaimedRewardDistribution() public mintAndApproveTokens {
        vm.startPrank(user);
        rewards = [500, 500];
        totalRewards = 1000;
        contest = ContestManager(conMan).createContest(players, rewards, IERC20(ERC20Mock(weth)), totalRewards);
        console.log("------------------------------");
        uint256 conManBalanceAfterCreateContest = ERC20Mock(weth).balanceOf(conMan);
        console.log("conManBalanceAfterCreateContest ", conManBalanceAfterCreateContest.toString());       

        uint256 claimantBalanceAfterCreateContest = ERC20Mock(weth).balanceOf(player1);
        console.log("claimantBalanceAfterCreateContest ", claimantBalanceAfterCreateContest.toString());

        uint256 claimantBalanceAfterCreateContest2 = ERC20Mock(weth).balanceOf(player2);
        console.log("claimantBalanceAfterCreateContest2 ", claimantBalanceAfterCreateContest2.toString());

        uint256 remainingRewardsAfterCreateContest = Pot(contest).getRemainingRewards();
        console.log("remainingRewardsAfterCreateContest ", remainingRewardsAfterCreateContest.toString());

        uint256 potBalAfterCreateContest = ERC20Mock(weth).balanceOf(contest);
        console.log("potBalAfterCreateContest ", potBalAfterCreateContest.toString());
        
        ContestManager(conMan).fundContest(0);
        vm.stopPrank();
        
        console.log("------------------------------");
        uint256 conManBalanceBeforeClaim = ERC20Mock(weth).balanceOf(conMan);
        console.log("conManBalanceBeforeClaim ", conManBalanceBeforeClaim.toString());       

        uint256 claimantBalanceBeforeClaim = ERC20Mock(weth).balanceOf(player1);
        console.log("claimantBalanceBeforeClaim ", claimantBalanceBeforeClaim.toString());

        uint256 claimantBalanceBeforeClaim2 = ERC20Mock(weth).balanceOf(player2);
        console.log("claimantBalanceBeforeClaim2 ", claimantBalanceBeforeClaim2.toString());

        uint256 remainingRewardsBeforeClaim = Pot(contest).getRemainingRewards();
        console.log("remainingRewardsBeforeClaim ", remainingRewardsBeforeClaim.toString());
        
        uint256 potBalBeforeClaim = ERC20Mock(weth).balanceOf(contest);
        console.log("potBalBeforeClaim ", potBalBeforeClaim.toString());

        vm.startPrank(player1);
        Pot(contest).claimCut();
        vm.stopPrank();

        console.log("------------------------------");
        uint256 conManBalanceAfterClaim = ERC20Mock(weth).balanceOf(conMan);
        console.log("conManBalanceAfterClaim ", conManBalanceAfterClaim.toString());

        uint256 claimantBalanceAfterClaim = ERC20Mock(weth).balanceOf(player1);
        console.log("claimantBalanceAfterClaim ", claimantBalanceAfterClaim.toString());

        uint256 claimantBalanceAfterClaim2 = ERC20Mock(weth).balanceOf(player2);
        console.log("claimantBalanceAfterClaim2 ", claimantBalanceAfterClaim2.toString());        
        
        uint256 remainingRewardsAfterClaim = Pot(contest).getRemainingRewards();
        console.log("remainingRewardsAfterClaim ", remainingRewardsAfterClaim.toString());

        uint256 potBalAfterClaim = ERC20Mock(weth).balanceOf(contest);
        console.log("potBalAfterClaim ", potBalAfterClaim.toString());
        console.log("-----------------");
        vm.warp(91 days);

        vm.startPrank(user);
        ContestManager(conMan).closeContest(contest);
        vm.stopPrank();
        
        uint256 conManBalanceAfterCloseContest = ERC20Mock(weth).balanceOf(conMan);
        console.log("conManBalanceAfterCloseContest ", conManBalanceAfterCloseContest.toString());
        
        uint256 claimantBalanceAfterCloseContest = ERC20Mock(weth).balanceOf(player1);
        console.log("claimantBalanceAfterCloseContest ", claimantBalanceAfterCloseContest.toString());

        uint256 claimantBalanceAfterCloseContest2 = ERC20Mock(weth).balanceOf(player2);
        console.log("claimantBalanceAfterCloseContest2 ", claimantBalanceAfterCloseContest2.toString());        

        uint256 remainingRewardsAfterCloseContest = Pot(contest).getRemainingRewards();
        console.log("remainingRewardsAfterCloseContest ", remainingRewardsAfterCloseContest.toString()); 

         uint256 potBalAfterCloseContest = ERC20Mock(weth).balanceOf(contest);
        console.log("potBalAfterCloseContest ", potBalAfterCloseContest.toString());      

        assert(claimantBalanceAfterCloseContest > claimantBalanceAfterClaim);
    }

    function test_economicallyImpracticalToCloseContest_whenAllPlayersClaimed() public mintAndApproveTokens {
        vm.startPrank(user);
        rewards = [500, 500];
        totalRewards = 1000;
        contest = ContestManager(conMan).createContest(players, rewards, IERC20(ERC20Mock(weth)), totalRewards);        
        ContestManager(conMan).fundContest(0);
        vm.stopPrank();

        // all players claimed
        uint256 playersAmount = players.length;
        for(uint256 i = 0; i < playersAmount; i++){
            vm.startPrank(players[i]);
            Pot(contest).claimCut();
            vm.stopPrank();
        }
        uint256 conManBalanceBeforeCloseContest = ERC20Mock(weth).balanceOf(conMan);
        console.log("conManBalanceBeforeCloseContest ", conManBalanceBeforeCloseContest.toString());        
        vm.warp(91 days);

        vm.startPrank(user);
        ContestManager(conMan).closeContest(contest);
        vm.stopPrank();
        
        uint256 conManBalanceAfterCloseContest = ERC20Mock(weth).balanceOf(conMan);
        console.log("conManBalanceAfterCloseContest ", conManBalanceAfterCloseContest.toString());
        
        assertEq(conManBalanceAfterCloseContest - conManBalanceBeforeCloseContest, 0);
    }

    function test_economicallyImpracticalToCloseContest_whenRewardIsLessThanGasUsed() public mintAndApproveTokens {
        vm.startPrank(user);
        rewards = [500, 500];
        totalRewards = 1000;
        contest = ContestManager(conMan).createContest(players, rewards, IERC20(ERC20Mock(weth)), totalRewards);        
        ContestManager(conMan).fundContest(0);
        vm.stopPrank();
               
        // one player claimed
        vm.startPrank(player1);
        Pot(contest).claimCut(); // one reward is left -> is 10% is more than  gas used?
        vm.stopPrank();
        
        vm.warp(91 days);

        uint256 conManBalanceBeforeCloseContest = ERC20Mock(weth).balanceOf(conMan);

        //gas
        uint256 gasStart = gasleft();
        vm.txGasPrice(960000000);//0.96 gwei per unit of gas
        vm.prank(user);
        ContestManager(conMan).closeContest(contest);
        uint256 gasEnd = gasleft();
        uint256 gasUsed = (gasStart - gasEnd) * tx.gasprice;
        console.log("gas units used ", (gasStart - gasEnd).toString());
        console.log("gasUsed ", gasUsed.toString());

        uint256 comManBalanceAfterCloseContest = ERC20Mock(weth).balanceOf(conMan);

        uint256 managerCut = comManBalanceAfterCloseContest - conManBalanceBeforeCloseContest;
        console.log("managerCut ", managerCut.toString());

        assertGt(gasUsed, managerCut);
    }

    function test_economicallyImpracticalToCloseContest_tryMinReward() public mintAndApproveTokens {
        vm.startPrank(user);
        rewards = [0.0005 ether, 0.0005 ether];
        totalRewards = 0.001 ether;
        contest = ContestManager(conMan).createContest(players, rewards, IERC20(ERC20Mock(weth)), totalRewards);        
        ContestManager(conMan).fundContest(0);
        vm.stopPrank();
               
        // one player claimed
        vm.startPrank(player1);
        Pot(contest).claimCut(); // one reward is left -> is 10% is more than  gas used?
        vm.stopPrank();
        
        vm.warp(91 days);

        uint256 conManBalanceBeforeCloseContest = ERC20Mock(weth).balanceOf(conMan);

        //gas
        uint256 gasStart = gasleft();
        vm.txGasPrice(960000000);//0.96 gwei per unit of gas
        vm.prank(user);
        ContestManager(conMan).closeContest(contest);
        uint256 gasEnd = gasleft();
        uint256 gasUsed = (gasStart - gasEnd) * tx.gasprice;
        console.log("gas units used ", (gasStart - gasEnd).toString());
        console.log("gasUsed ", gasUsed.toString());

        uint256 comManBalanceAfterCloseContest = ERC20Mock(weth).balanceOf(conMan);

        uint256 managerCut = comManBalanceAfterCloseContest - conManBalanceBeforeCloseContest;
        console.log("managerCut ", managerCut.toString());

        assertLt(gasUsed, managerCut);
    }

    function test_totalRewardAndRewardsSumDiscrepancy() public mintAndApproveTokens {
        // contest with totalRewards < sum of rewards
        vm.startPrank(user);
        rewards = [500, 500];
        totalRewards = 950;
        contest = ContestManager(conMan).createContest(players, rewards, IERC20(ERC20Mock(weth)), totalRewards);        
        ContestManager(conMan).fundContest(0);
        vm.stopPrank();

        vm.startPrank(player1);
        Pot(contest).claimCut();
        vm.stopPrank();

        vm.startPrank(player2);
        vm.expectRevert(stdError.arithmeticError); // reverts with 'panic: arithmetic underflow or overflow'
        Pot(contest).claimCut();
        vm.stopPrank();

        // contest2 with totalRewards > sum of rewards
        vm.startPrank(user);
        rewards = [500, 500];
        totalRewards = 1950;
        address contest2 = ContestManager(conMan).createContest(players, rewards, IERC20(ERC20Mock(weth)), totalRewards);        
        ContestManager(conMan).fundContest(1);
        vm.stopPrank();

        vm.startPrank(player1);
        Pot(contest2).claimCut();
        vm.stopPrank();

        uint256 expectedRemainingRewards = 500;
        uint256 actualRemainingRewards = Pot(contest2).getRemainingRewards();
        assertGt(actualRemainingRewards, expectedRemainingRewards);

        vm.warp(91 days);

        // contest manager balance before close contest
        uint256 conManBalanceBeforeCloseContest = ERC20Mock(weth).balanceOf(conMan);

        vm.prank(user);
        ContestManager(conMan).closeContest(contest2);

        // contest manager balance after close contest
        uint256 conManBalanceAfterCloseContest = ERC20Mock(weth).balanceOf(conMan);

        uint256 managerCutPercent = 10;
        uint256 expectedManagerCut = expectedRemainingRewards / managerCutPercent;
        uint256 actualManagerCut = conManBalanceAfterCloseContest - conManBalanceBeforeCloseContest;
        assertGt(actualManagerCut, expectedManagerCut);
    }
    address player3 = makeAddr("player3");
    address player4 = makeAddr("player4");
    address[] playersLocal = [player1, player2, player3, player4];
    function test_closeContestSeveralTimes_callClaimAfterCloseContest() public mintAndApproveTokens {
        vm.startPrank(user);
        rewards = [500, 500, 500, 500];
        totalRewards = 2000;
        
        contest = ContestManager(conMan).createContest(playersLocal, rewards, IERC20(ERC20Mock(weth)), totalRewards);        
        ContestManager(conMan).fundContest(0);
        vm.stopPrank();
               
        // one player claimed
        vm.startPrank(player1);
        Pot(contest).claimCut(); // 3 rewards are left
        vm.stopPrank();
        
        vm.warp(91 days);

        // close contest first time
        uint256 conManBalanceBeforeCloseContest1 = ERC20Mock(weth).balanceOf(conMan);
        uint256 playerBalanceBeforeCloseContest1 = ERC20Mock(weth).balanceOf(player1);
        vm.prank(user);
        ContestManager(conMan).closeContest(contest);
        uint256 conManBalanceAfterCloseContest1 = ERC20Mock(weth).balanceOf(conMan);
        uint256 playerBalanceAfterCloseContest1 = ERC20Mock(weth).balanceOf(player1);
        
        uint256 managerCut1 = conManBalanceAfterCloseContest1 - conManBalanceBeforeCloseContest1;
        console.log("managerCut1 ", managerCut1.toString());

        uint256 playerProfit1 = playerBalanceAfterCloseContest1 - playerBalanceBeforeCloseContest1;
        console.log("playerProfit1 ", playerProfit1.toString());

        // close contest second time
        uint256 conManBalanceBeforeCloseContest2 = ERC20Mock(weth).balanceOf(conMan);
        uint256 playerBalanceBeforeCloseContest2 = ERC20Mock(weth).balanceOf(player1);
        vm.prank(user);
        ContestManager(conMan).closeContest(contest);
        uint256 comManBalanceAfterCloseContest2 = ERC20Mock(weth).balanceOf(conMan);
        uint256 playerBalanceAfterCloseContest2 = ERC20Mock(weth).balanceOf(player1);

        uint256 managerCut2 = comManBalanceAfterCloseContest2 - conManBalanceBeforeCloseContest2;
        console.log("managerCut2 ", managerCut2.toString());

        uint256 playerProfit2 = playerBalanceAfterCloseContest2 - playerBalanceBeforeCloseContest2;
        console.log("playerProfit2 ", playerProfit2.toString());

        assertLt(managerCut1, managerCut1 + managerCut2);
        assertLt(playerProfit1, playerProfit1 + playerProfit2);

        // second player claimed
        uint256 player2BalanceBeforeClaim = ERC20Mock(weth).balanceOf(player2);
        vm.prank(player2);
        Pot(contest).claimCut(); 
        uint256 player2BalanceAfterClaim = ERC20Mock(weth).balanceOf(player2);
        uint256 player2ProfitAfterClaim = player2BalanceAfterClaim - player2BalanceBeforeClaim;
        console.log("player2ProfitAfterClaim ", player2ProfitAfterClaim.toString());
        assertGt(player2ProfitAfterClaim, 0);
    }

    
    function test_revertsWhen_playersAndRewardsArraysLengthIsDifferent() public mintAndApproveTokens {
        uint256 playersLocalLength = playersLocal.length;
        rewards = [500, 500, 500];
        uint256 rewardsLength = rewards.length;
        console.log("playersLocalLength ", playersLocalLength.toString());
        console.log("rewardsLength ", rewardsLength.toString());
        
        assertLt(rewardsLength, playersLocalLength);
        totalRewards = 2500;

        vm.prank(user);
        vm.expectRevert(stdError.indexOOBError);// fail with 'panic: array out-of-bounds access'
        contest = ContestManager(conMan).createContest(playersLocal, rewards, IERC20(ERC20Mock(weth)), totalRewards);
    }

    function test_tokensStayInPot_whenContestIsClosed() public mintAndApproveTokens {
        vm.startPrank(user);
        rewards = [500, 500];
        totalRewards = 1000;
        contest = ContestManager(conMan).createContest(players, rewards, IERC20(ERC20Mock(weth)), totalRewards);
        
        uint256 potBalBefore = ERC20Mock(weth).balanceOf(contest);
        console.log("potBalBefore ", potBalBefore.toString());
        
        ContestManager(conMan).fundContest(0); // + 1000 
        vm.stopPrank();        
        
        uint256 potBalBeforeClaim = ERC20Mock(weth).balanceOf(contest);
        console.log("potBalBeforeClaim ", potBalBeforeClaim.toString());

        vm.startPrank(player1);
        Pot(contest).claimCut(); // -500 
        vm.stopPrank();

        uint256 potBalAfterClaim = ERC20Mock(weth).balanceOf(contest);
        console.log("potBalAfterClaim ", potBalAfterClaim.toString());

        vm.prank(user);
        ContestManager(conMan).fundContest(0); // + 1000 

        uint256 potBalAfterFund2 = ERC20Mock(weth).balanceOf(contest);
        console.log("potBalAfterFund2 ", potBalAfterFund2.toString());

        vm.warp(91 days);

        vm.startPrank(user);
        ContestManager(conMan).closeContest(contest); // (500 - 50) / 2 = 225, i.e. -225 as claimantCut
        vm.stopPrank();

        uint256 expectedPotBalanceAfter = 1225;
        uint256 potBalAfter = ERC20Mock(weth).balanceOf(contest);
        console.log("potBalAfter ", potBalAfter.toString());

        assertEq(potBalBefore, 0);
        assertEq(expectedPotBalanceAfter, potBalAfter);
        assertGt(potBalAfter, potBalBefore);
    }

    function test_claimantReceiveLess_potHoldsDifference() public mintAndApproveTokens {
        vm.startPrank(user);
        rewards = [500, 500];
        totalRewards = 1000;
        contest = ContestManager(conMan).createContest(players, rewards, IERC20(ERC20Mock(weth)), totalRewards);
        
        uint256 potBalBefore = ERC20Mock(weth).balanceOf(contest);
        console.log("potBalBefore ", potBalBefore.toString());
        
        ContestManager(conMan).fundContest(0);
        vm.stopPrank();

        // only one claimant
        vm.startPrank(player1);
        Pot(contest).claimCut();
        vm.stopPrank();

        vm.warp(91 days);

        vm.startPrank(user);
        ContestManager(conMan).closeContest(contest); 
        vm.stopPrank();

        uint256 remainingRewards = Pot(contest).getRemainingRewards();
        uint256 managerPercent = 10;
        uint256 amountOfClaimers = 1;
        uint256 managerCut = remainingRewards / managerPercent;
        uint256 userClaimCutExpected = (remainingRewards - managerCut) / amountOfClaimers;
        uint256 userClaimCutActual = (remainingRewards - managerCut) / players.length;

        assertGt(userClaimCutExpected, userClaimCutActual);

        uint256 potBalAfter = ERC20Mock(weth).balanceOf(contest);
        console.log("potBalAfter ", potBalAfter.toString());

        assertEq(potBalBefore, 0);
        assertEq(potBalAfter, userClaimCutActual);
    }

    function test_remainingRewardsIsNotEqualToPotBalance() public mintAndApproveTokens {
        vm.startPrank(user);
        rewards = [500, 500];
        totalRewards = 1000;
        contest = ContestManager(conMan).createContest(players, rewards, IERC20(ERC20Mock(weth)), totalRewards);
        
        uint256 potBalInitial = ERC20Mock(weth).balanceOf(contest);
        uint256 remainingRewardsInitial = Pot(contest).getRemainingRewards();
        // remainingRewards != pot balance
        assertGt(remainingRewardsInitial, potBalInitial);
        
        ContestManager(conMan).fundContest(0);
        vm.stopPrank();

        uint256 potBalFunded = ERC20Mock(weth).balanceOf(contest);
        uint256 remainingRewardsFunded = Pot(contest).getRemainingRewards();
        // remainingRewards == pot balance
        assertEq(potBalFunded, remainingRewardsFunded);

        vm.startPrank(player1);
        Pot(contest).claimCut();
        vm.stopPrank();

        uint256 potBalClaimed = ERC20Mock(weth).balanceOf(contest);
        uint256 remainingRewardsClaimed = Pot(contest).getRemainingRewards();
        // remainingRewards == pot balance
        assertEq(potBalClaimed, remainingRewardsClaimed);

        vm.warp(91 days);

        vm.startPrank(user);
        ContestManager(conMan).closeContest(contest); 
        vm.stopPrank();

        uint256 potBalFinal = ERC20Mock(weth).balanceOf(contest);
        uint256 remainingRewardsFinal = Pot(contest).getRemainingRewards();
        // remainingRewards != pot balance
        assertGt(remainingRewardsFinal, potBalFinal);
    }
}
