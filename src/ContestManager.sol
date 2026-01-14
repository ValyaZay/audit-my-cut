// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Pot} from "./Pot.sol";
import {Ownable} from "lib/openzeppelin-contracts/contracts/access/Ownable.sol";
import {IERC20} from "lib/openzeppelin-contracts/contracts/token/ERC20/ERC20.sol";

contract ContestManager is Ownable {
    //@V:Q - are these two syncronized?
    address[] public contests;
    mapping(address => uint256) public contestToTotalRewards;

    error ContestManager__InsufficientFunds();

    constructor() Ownable(msg.sender) {}

    function createContest(address[] memory players, uint256[] memory rewards, IERC20 token, uint256 totalRewards)
        public
        onlyOwner
        returns (address)
    {
        //@V:Q sum of rewards should be == totalRewards
        //@V:Q players.length should be == rewards.length
        // Create a new Pot contract
        Pot pot = new Pot(players, rewards, token, totalRewards);
        contests.push(address(pot));
        contestToTotalRewards[address(pot)] = totalRewards;
        return address(pot);
    }

    //@V:Q how to know index?
    function fundContest(uint256 index) public onlyOwner {
        //@V:Q what if there is no contest?
        Pot pot = Pot(contests[index]);
        IERC20 token = pot.getToken();
        uint256 totalRewards = contestToTotalRewards[address(pot)];

        if (token.balanceOf(msg.sender) < totalRewards) {
            revert ContestManager__InsufficientFunds();
        }

        //@V:H this may return false, not revert - use safeTransfer
        token.transferFrom(msg.sender, address(pot), totalRewards);
    }

    function getContests() public view returns (address[] memory) {
        return contests;
    }

    function getContestTotalRewards(address contest) public view returns (uint256) {
        return contestToTotalRewards[contest];
    }

    function getContestRemainingRewards(address contest) public view returns (uint256) {
        Pot pot = Pot(contest);
        return pot.getRemainingRewards();
    }

    function closeContest(address contest) public onlyOwner {
        _closeContest(contest);
    }

    function _closeContest(address contest) internal {
        Pot pot = Pot(contest);
        pot.closePot();
    }

    //@V:H funds are transfered here when pot is closed -> no way to withdraw funds from this contract -> trapped forever
    // should be smth like withdraw function for onlyOwner: token.transfer(msg.sender, balanceofthis);
}
