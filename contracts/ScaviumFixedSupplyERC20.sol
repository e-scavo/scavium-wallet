// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

/// @title SCAVIUM fixed-supply ERC-20 template
/// @notice No mint, burn, tax, blacklist, proxy, pausing, or upgrade capability.
///         The deployer receives all initial supply and becomes the owner for
///         on-chain Faucet authority checks. Ownership conveys no mint power.
contract ScaviumFixedSupplyERC20 {
    string public name;
    string public symbol;
    uint8 public immutable decimals;
    uint256 public immutable totalSupply;
    address private _owner;
    mapping(address => uint256) private _balances;
    mapping(address => mapping(address => uint256)) private _allowances;

    event Transfer(address indexed from, address indexed to, uint256 value);
    event Approval(address indexed owner, address indexed spender, uint256 value);
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);

    constructor(string memory tokenName, string memory tokenSymbol, uint8 tokenDecimals, uint256 wholeSupply) {
        require(bytes(tokenName).length > 0 && bytes(tokenName).length <= 64, "invalid name");
        require(bytes(tokenSymbol).length > 0 && bytes(tokenSymbol).length <= 16, "invalid symbol");
        require(tokenDecimals <= 18, "decimals > 18");
        require(wholeSupply > 0, "zero supply");
        uint256 units = wholeSupply * (10 ** uint256(tokenDecimals));
        name = tokenName;
        symbol = tokenSymbol;
        decimals = tokenDecimals;
        totalSupply = units;
        _owner = msg.sender;
        _balances[msg.sender] = units;
        emit OwnershipTransferred(address(0), msg.sender);
        emit Transfer(address(0), msg.sender, units);
    }

    function owner() external view returns (address) { return _owner; }

    function transferOwnership(address nextOwner) external {
        require(msg.sender == _owner, "not owner");
        require(nextOwner != address(0), "zero owner");
        address previous = _owner;
        _owner = nextOwner;
        emit OwnershipTransferred(previous, nextOwner);
    }

    function balanceOf(address account) external view returns (uint256) { return _balances[account]; }
    function allowance(address tokenOwner, address spender) external view returns (uint256) {
        return _allowances[tokenOwner][spender];
    }

    function approve(address spender, uint256 amount) external returns (bool) {
        require(spender != address(0), "zero spender");
        _allowances[msg.sender][spender] = amount;
        emit Approval(msg.sender, spender, amount);
        return true;
    }

    function transfer(address to, uint256 amount) external returns (bool) {
        _transfer(msg.sender, to, amount);
        return true;
    }

    function transferFrom(address from, address to, uint256 amount) external returns (bool) {
        uint256 approved = _allowances[from][msg.sender];
        if (approved != type(uint256).max) {
            require(approved >= amount, "allowance exceeded");
            unchecked { _allowances[from][msg.sender] = approved - amount; }
            emit Approval(from, msg.sender, _allowances[from][msg.sender]);
        }
        _transfer(from, to, amount);
        return true;
    }

    function _transfer(address from, address to, uint256 amount) private {
        require(to != address(0), "zero recipient");
        uint256 balance = _balances[from];
        require(balance >= amount, "balance exceeded");
        unchecked { _balances[from] = balance - amount; }
        _balances[to] += amount;
        emit Transfer(from, to, amount);
    }
}
