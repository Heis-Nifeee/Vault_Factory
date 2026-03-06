// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

// Import ERC20 interface for interacting with tokens
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

// Import SafeERC20 library for safe token transfers
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

// Import the Vault contract that will be deployed by this factory
import {Vault} from "./Vault.sol";

// Import VaultNFT contract to mint NFTs representing vault ownership
import {VaultNFT} from "./VaultNFT.sol";

/// @title VaultFactory
/// @notice Factory contract to deploy Vaults for different ERC20 tokens
contract VaultFactory {
    // Attach SafeERC20 functions to IERC20 tokens
    using SafeERC20 for IERC20;

    // ----------------------
    // Custom errors for gas efficiency
    // ----------------------
    error ZeroAddress();        // Thrown when an address is 0x0
    error ZeroAmount();         // Thrown when amount is 0
    error VaultAlreadyExists(); // Thrown when trying to create a vault that already exists
    error VaultNotFound();      // Thrown when trying to interact with a vault that doesn't exist

    // ----------------------
    // State variables
    // ----------------------
    VaultNFT public immutable vaultNFT; // NFT contract that tracks vault ownership

    mapping(address => address) public vaultForToken; // Maps ERC20 token to its vault address
    mapping(address => address) public tokenForVault; // Maps vault address back to the ERC20 token

    // ----------------------
    // Events
    // ----------------------
    event VaultCreated(address indexed token, address indexed vault, uint256 nftId); 
    event Deposited(address indexed user, address indexed token, address indexed vault, uint256 amount);

    // ----------------------
    // Constructor
    // ----------------------
    constructor(address _vaultNFT) {
        if (_vaultNFT == address(0)) revert ZeroAddress(); // Ensure NFT contract address is valid
        vaultNFT = VaultNFT(_vaultNFT);                   // Set NFT contract
    }

    // ----------------------
    // Public functions
    // ----------------------
    /// @notice Deploy a vault for a token without depositing funds
    /// @param token The ERC20 token for the vault
    /// @return vault Address of the newly created vault
    function createVault(address token) external returns (address vault) {
        if (token == address(0)) revert ZeroAddress();                  // Check valid token address
        if (vaultForToken[token] != address(0)) revert VaultAlreadyExists(); // Check vault doesn't exist

        // Create a deterministic salt for CREATE2
        bytes32 salt = _saltForToken(token);

        // Deploy a new Vault contract for the token using CREATE2
        vault = address(new Vault{salt: salt}(token, address(this)));

        // Map token → vault and vault → token
        vaultForToken[token] = vault;
        tokenForVault[vault] = token;

        // Mint an NFT representing ownership of this vault
        uint256 nftId = vaultNFT.mint(msg.sender, vault, token, 0);

        // Emit event for vault creation
        emit VaultCreated(token, vault, nftId);
    }

    /// @notice Deploy a vault and deposit tokens in one transaction
    /// @param token The ERC20 token for the vault
    /// @param amount Amount to deposit into the vault
    /// @return vault Address of the newly created vault
    /// @return nftId NFT id representing vault ownership
    function createVaultAndDeposit(address token, uint256 amount) external returns (address vault, uint256 nftId) {
        if (token  == address(0)) revert ZeroAddress();        // Validate token address
        if (amount == 0)          revert ZeroAmount();         // Validate deposit amount
        if (vaultForToken[token] != address(0)) revert VaultAlreadyExists(); // Check vault doesn't exist

        bytes32 salt = _saltForToken(token);                   // Deterministic salt for CREATE2
        vault = address(new Vault{salt: salt}(token, address(this))); // Deploy vault

        // Map token ↔ vault
        vaultForToken[token] = vault;
        tokenForVault[vault] = token;

        // Transfer tokens from user to vault
        IERC20(token).safeTransferFrom(msg.sender, vault, amount);

        // Record the deposit in the vault
        Vault(vault).recordDeposit(msg.sender, amount);

        // Mint NFT representing ownership of the vault with initial deposit
        nftId = vaultNFT.mint(msg.sender, vault, token, amount);

        // Emit events
        emit VaultCreated(token, vault, nftId);
        emit Deposited(msg.sender, token, vault, amount);
    }

    /// @notice Add liquidity to an existing vault
    /// @param token The ERC20 token of the vault
    /// @param amount Amount to deposit
    function depositToExistingVault(address token, uint256 amount) external {
        if (token  == address(0)) revert ZeroAddress();   // Validate token
        if (amount == 0)          revert ZeroAmount();    // Validate amount

        address vault = vaultForToken[token];            // Find vault for this token
        if (vault == address(0)) revert VaultNotFound(); // Ensure vault exists

        // Transfer tokens from user to vault
        IERC20(token).safeTransferFrom(msg.sender, vault, amount);

        // Record deposit in vault
        Vault(vault).recordDeposit(msg.sender, amount);

        // Emit deposit event
        emit Deposited(msg.sender, token, vault, amount);
    }

    /// @notice Predict the vault address before deployment
    /// @param token Token for which the vault will be created
    /// @return predicted Predicted vault address
    function predictVaultAddress(address token) external view returns (address predicted) {
        if (token == address(0)) revert ZeroAddress(); // Validate token address

        bytes32 salt = _saltForToken(token);          // Deterministic salt

        // Compute init code hash for CREATE2
        bytes32 initCodeHash = keccak256(
            abi.encodePacked(type(Vault).creationCode, abi.encode(token, address(this)))
        );

        // Compute the deterministic vault address
        predicted = address(uint160(uint256(
            keccak256(abi.encodePacked(bytes1(0xff), address(this), salt, initCodeHash))
        )));
    }

    // ----------------------
    // Internal functions
    // ----------------------
    /// @notice Generate deterministic salt for CREATE2 deployment using token address
    function _saltForToken(address token) internal pure returns (bytes32) {
        return keccak256(abi.encodePacked(token));
    }
}