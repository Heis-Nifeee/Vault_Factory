// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

// Import Foundry Test utilities
import "forge-std/Test.sol";

// Import console2 so we can print values during tests
import {console2} from "forge-std/console2.sol";

// Import your contracts
import {VaultFactory} from "../src/VaultFactory.sol";
import {VaultNFT}     from "../src/VaultNFT.sol";
import {Vault}        from "../src/Vault.sol";

// Import ERC721Holder so this test contract can hold NFTs
import {ERC721Holder} from "@openzeppelin/contracts/token/ERC721/utils/ERC721Holder.sol";

// Minimal ERC20 interface for approve
interface IERC20 {
    function approve(address spender, uint256 amount) external returns (bool);
}

// Test contract, inherits Test and ERC721Holder
contract VaultFactoryForkTest is Test, ERC721Holder {

    VaultFactory factory; // The factory that creates vaults
    VaultNFT     nft;     // The NFT contract that represents vaults

    // Token addresses for testing
    address USDC = 0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48;
    address WETH = 0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2;

    // ----------------------
    // Runs before every test
    // ----------------------
    function setUp() public {
        // Create a fork of Ethereum mainnet using Alchemy RPC
        vm.createSelectFork("https://eth-mainnet.g.alchemy.com/v2/31mieUDzeF2kYoOcA-Ijr");

        // Deploy a fresh VaultNFT contract
        nft     = new VaultNFT();

        // Deploy VaultFactory and pass the NFT contract address
        factory = new VaultFactory(address(nft));

        // Tell NFT contract who the factory is (so only factory can mint)
        nft.setFactory(address(factory));
    }

    // ----------------------
    // Test: create a vault and deposit tokens in one step
    // ----------------------
    function testCreateVault() public {
        // Give this test account 1000 USDC (using Foundry cheat code)
        deal(USDC, address(this), 1000e6);

        // Approve factory to spend 1000 USDC on behalf of this contract
        IERC20(USDC).approve(address(factory), 1000e6);

        // Create vault and deposit 100 USDC
        factory.createVaultAndDeposit(USDC, 100e6);
    }

    // ----------------------
    // Test: deposit into a vault from a whale account
    // ----------------------
    function testDepositUSDC() public {
        // A USDC whale address with lots of tokens
        address whale = 0x55FE002aefF02F77364de339a1292923A15844B8;

        // Create a new vault for USDC (no deposit yet)
        address vault = factory.createVault(USDC);

        // Simulate actions from the whale account
        vm.startPrank(whale);

        // Approve vault to take 1000 USDC from whale
        IERC20(USDC).approve(vault, 1000e6);

        // Deposit 1000 USDC into the vault
        Vault(vault).deposit(1000e6);

        // Stop simulating whale actions
        vm.stopPrank();

        // Print NFT metadata (tokenURI) to console
        console2.log("tokenURI:", nft.tokenURI(0));

        // Print total liquidity inside the vault
        console2.log("total liquidity:", Vault(vault).totalLiquidity());

        // Print how much the whale deposited
        console2.log("whale deposit:  ", Vault(vault).userDeposits(whale));
    }
}