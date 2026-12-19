import copy
import unittest
from verify_rc4_transfers_26_3_1 import (
    A, B, TOKEN, CHAIN, TRANSFER, NODES, NATIVE_AMOUNT, TOKEN_AMOUNT, DEPLOYED_AT,
    topic, verify_pair,
)

H1 = "0x" + "1" * 64
H2 = "0x" + "2" * 64
BH = "0x" + "3" * 64


def fixture():
    txs, receipts = {}, {}
    for h, sender, target, amount, data in (
        (H1, A, B, NATIVE_AMOUNT, "0x"),
        (H2, B, TOKEN, 0, "0xa9059cbb" + A[2:].rjust(64, "0") + format(TOKEN_AMOUNT, "064x")),
    ):
        txs[h] = dict(hash=h, **{"from": sender, "to": target}, value=hex(amount), input=data,
                      blockHash=BH, blockNumber="0x10", nonce="0x7", gas="0x10000", gasPrice="0x3e8", chainId=hex(CHAIN))
        receipts[h] = dict(transactionHash=h, **{"from": sender, "to": target}, status="0x1",
                           blockHash=BH, blockNumber="0x10", gasUsed="0x5208", effectiveGasPrice="0x3e8", logs=[])
    receipts[H2]["logs"] = [dict(address=TOKEN, topics=[TRANSFER, topic(B), topic(A)],
                                 data="0x" + format(TOKEN_AMOUNT, "064x"), removed=False, transactionHash=H2, blockHash=BH)]
    return dict(eth_chainId=hex(CHAIN), eth_getTransactionByHash=txs,
                eth_getTransactionReceipt=receipts, eth_getBlockByNumber={"0x10": dict(hash=BH, number="0x10", timestamp=hex(DEPLOYED_AT+60), transactions=[H1, H2])},
                eth_blockNumber="0x12")


class ReceiptTest(unittest.TestCase):
    def setUp(self):
        self.nodes = {node: fixture() for node in NODES}

    def reader(self, node, method, params):
        value = self.nodes[node][method]
        return copy.deepcopy(value[params[0]] if params else value)

    def verify(self):
        return verify_pair(H1, H2, 3, self.reader)

    def mutate(self, method, key, field, value):
        self.nodes[NODES[1]][method][key][field] = value

    def test_success(self):
        result = self.verify()
        self.assertEqual(len(result), 2)
        self.assertEqual(result[0]["amount_wei"], str(NATIVE_AMOUNT))
        self.assertEqual(result[1]["fee_wei"], str(21000 * 1000))

    def test_chain(self):
        self.nodes[NODES[1]]["eth_chainId"] = "0x1"
        with self.assertRaisesRegex(ValueError, "wrong chain"):
            self.verify()

    def test_failed(self):
        self.mutate("eth_getTransactionReceipt", H2, "status", "0x0")
        with self.assertRaisesRegex(ValueError, "not successful"):
            self.verify()

    def test_amount(self):
        self.mutate("eth_getTransactionByHash", H1, "value", "0x1")
        with self.assertRaisesRegex(ValueError, "value mismatch"):
            self.verify()

    def test_calldata(self):
        self.mutate("eth_getTransactionByHash", H2, "input", "0x")
        with self.assertRaisesRegex(ValueError, "calldata mismatch"):
            self.verify()

    def test_event(self):
        self.mutate("eth_getTransactionReceipt", H2, "logs", [])
        with self.assertRaisesRegex(ValueError, "Transfer event"):
            self.verify()

    def test_canonical(self):
        self.mutate("eth_getBlockByNumber", "0x10", "hash", H1)
        with self.assertRaisesRegex(ValueError, "canonical block"):
            self.verify()

    def test_old_transaction(self):
        self.mutate("eth_getBlockByNumber", "0x10", "timestamp", hex(DEPLOYED_AT-1))
        with self.assertRaisesRegex(ValueError, "predates"):
            self.verify()

    def test_confirmations(self):
        self.nodes[NODES[1]]["eth_blockNumber"] = "0x11"
        with self.assertRaisesRegex(ValueError, "insufficient confirmations"):
            self.verify()

    def test_disagree(self):
        self.mutate("eth_getTransactionByHash", H1, "nonce", "0x8")
        with self.assertRaisesRegex(ValueError, "RPC disagreement"):
            self.verify()

    def test_gas(self):
        self.mutate("eth_getTransactionReceipt", H1, "gasUsed", "0x10001")
        with self.assertRaisesRegex(ValueError, "gas/price mismatch"):
            self.verify()

    def test_invalid_hash(self):
        with self.assertRaisesRegex(ValueError, "two distinct"):
            verify_pair(H1, H1, 3, self.reader)


if __name__ == "__main__":
    unittest.main()
