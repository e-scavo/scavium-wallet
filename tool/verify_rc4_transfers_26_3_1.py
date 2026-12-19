"""Read-only Testnet acceptance of two operator-initiated transactions.

No credentials, signing, balance changes, retrying broadcasts or Faucet calls.
"""
import argparse
from datetime import datetime, timezone
import json
import re
import time
import urllib.request

CHAIN = 1987374788
NODES = ("https://r01.testnet.scavium.network", "https://r02.testnet.scavium.network")
A = "0x22d35d752a4204cc58e3fa93e944a8cced35c310"
B = "0xd627627cb1105abf016c25a798a0ff04bf08b8f7"
TOKEN = "0xe8169c2f1285302629a0a99cb852a9f9829047e9"
TRANSFER = "0xddf252ad1be2c89b69c2b068fc378daa952ba7f163c4a11628f55a4df523b3ef"
DEPLOYED_AT = int(datetime(2026, 12, 19, 8, 9, 42, tzinfo=timezone.utc).timestamp())
NATIVE_AMOUNT = 10**14  # 0.0001 SCV
TOKEN_AMOUNT = 123 * 10**15  # 0.123 SCTEST1


def require(condition, message):
    if not condition:
        raise ValueError(message)


def quantity(value):
    require(isinstance(value, str) and re.fullmatch(r"0x(?:0|[1-9a-fA-F][0-9a-fA-F]*)", value), "invalid JSON-RPC quantity")
    return int(value, 16)


def lower(value):
    require(isinstance(value, str), "missing string field")
    return value.lower()


def valid_hash(value):
    return isinstance(value, str) and re.fullmatch(r"0x[0-9a-fA-F]{64}", value)


def topic(address):
    return "0x" + address[2:].rjust(64, "0")


def rpc(url, method, params):
    request = urllib.request.Request(
        url, data=json.dumps({"jsonrpc": "2.0", "id": 1, "method": method, "params": params}).encode(),
        headers={"Content-Type": "application/json"}, method="POST")
    with urllib.request.urlopen(request, timeout=20) as response:
        obj = json.load(response)
    require(obj.get("id") == 1 and obj.get("jsonrpc") == "2.0" and "error" not in obj and "result" in obj,
            f"{method}: unsuccessful JSON-RPC response")
    return obj["result"]


def inspect(call, tx_hash, kind, min_confirmations):
    h = tx_hash.lower()
    require(quantity(call("eth_chainId", [])) == CHAIN, "wrong chain")
    tx = call("eth_getTransactionByHash", [h])
    receipt = call("eth_getTransactionReceipt", [h])
    require(isinstance(tx, dict) and isinstance(receipt, dict), "transaction or receipt unavailable")
    require(lower(tx.get("hash")) == h and lower(receipt.get("transactionHash")) == h, "hash mismatch")
    require(quantity(receipt.get("status")) == 1, "receipt not successful")
    source, dest = (A, B) if kind == "native" else (B, A)
    target = dest if kind == "native" else TOKEN
    require(lower(tx.get("from")) == source and lower(receipt.get("from")) == source, "sender mismatch")
    require(lower(tx.get("to")) == target and lower(receipt.get("to")) == target, "recipient/contract mismatch")
    require(quantity(tx.get("value")) == (NATIVE_AMOUNT if kind == "native" else 0), "value mismatch")
    data = lower(tx.get("input"))
    if kind == "native":
        require(data == "0x", "native transfer contains calldata")
    else:
        encoding = "0xa9059cbb" + dest[2:].rjust(64, "0") + format(TOKEN_AMOUNT, "064x")
        require(data == encoding, "ERC-20 calldata mismatch")
        matches = [log for log in receipt.get("logs", [])
                   if lower(log.get("address")) == TOKEN
                   and [str(t).lower() for t in log.get("topics", [])] == [TRANSFER, topic(source), topic(dest)]
                   and lower(log.get("data")) == "0x" + format(TOKEN_AMOUNT, "064x")
                   and log.get("removed") is not True
                   and lower(log.get("transactionHash")) == h
                   and lower(log.get("blockHash")) == lower(receipt.get("blockHash"))]
        require(len(matches) == 1, "expected exactly one matching ERC-20 Transfer event")
    height = quantity(receipt.get("blockNumber"))
    bh = lower(receipt.get("blockHash"))
    require(valid_hash(bh) and lower(tx.get("blockHash")) == bh
            and quantity(tx.get("blockNumber")) == height, "transaction/receipt block mismatch")
    block = call("eth_getBlockByNumber", [hex(height), False])
    require(isinstance(block, dict) and lower(block.get("hash")) == bh
            and quantity(block.get("number")) == height
            and h in [str(item).lower() for item in block.get("transactions", [])], "not in canonical block")
    timestamp = quantity(block.get("timestamp"))
    require(timestamp >= DEPLOYED_AT, "transaction predates accepted 26.3 deploy")
    head = quantity(call("eth_blockNumber", []))
    confirmations = head - height + 1
    require(confirmations >= min_confirmations, "insufficient confirmations")
    gas = quantity(tx.get("gas"))
    used = quantity(receipt.get("gasUsed"))
    price = quantity(tx.get("gasPrice"))
    effective = quantity(receipt.get("effectiveGasPrice"))
    require(0 < used <= gas and 0 < effective == price, "gas/price mismatch")
    if tx.get("chainId") is not None:
        require(quantity(tx["chainId"]) == CHAIN, "signed chain mismatch")
    else:
        require(quantity(tx.get("v")) in (2 * CHAIN + 35, 2 * CHAIN + 36), "signed legacy chain mismatch")
    result = dict(kind=kind, tx_hash=h, sender=source, recipient=dest, contract=TOKEN if kind == "erc20" else None,
                  amount_wei=str(NATIVE_AMOUNT if kind == "native" else TOKEN_AMOUNT), block=height, block_hash=bh,
                  block_timestamp_utc=datetime.fromtimestamp(timestamp, timezone.utc).isoformat(),
                  nonce=quantity(tx.get("nonce")), gas_limit=gas, gas_used=used, gas_price_wei=str(price),
                  fee_wei=str(used * effective), status=1)
    return result, confirmations


def verify_pair(native_hash, token_hash, min_confirmations, reader=rpc):
    require(valid_hash(native_hash) and valid_hash(token_hash) and native_hash.lower() != token_hash.lower(), "provide two distinct transaction hashes")
    reports = []
    for kind, h in (("native", native_hash), ("erc20", token_hash)):
        results = [inspect(lambda m, p: reader(node, m, p), h, kind, min_confirmations) for node in NODES]
        require(results[0][0] == results[1][0], f"{kind}: RPC disagreement")
        reports.append(dict(**results[0][0], confirmations_by_rpc=dict(zip(NODES, (x[1] for x in results)))))
    return reports


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--native", required=True, help="Desktop A -> B, 0.0001 SCV")
    parser.add_argument("--erc20", required=True, help="Web B -> A, 0.123 SCTEST1")
    parser.add_argument("--confirmations", type=int, default=3)
    args = parser.parse_args()
    try:
        require(args.confirmations >= 3, "minimum three confirmations")
        reports = verify_pair(args.native, args.erc20, args.confirmations)
    except Exception as exc:
        print(f"RC4 TRANSFER VERIFICATION: NOT PASS ({exc})")
        return 1
    print(json.dumps({"chain_id": CHAIN, "verified_at_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()), "transactions": reports}, indent=2))
    print("RC4 TRANSFER VERIFICATION: PASS (two RPCs, read-only)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
