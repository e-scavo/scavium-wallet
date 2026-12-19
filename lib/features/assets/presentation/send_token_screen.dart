import 'package:flutter/material.dart';
import 'package:scavium_wallet/features/assets/domain/token_info.dart';
import 'package:scavium_wallet/features/blockchain/presentation/wallet_send_screen.dart';

class SendTokenScreen extends StatelessWidget {
  final TokenInfo token;
  const SendTokenScreen({super.key, required this.token});
  @override
  Widget build(BuildContext context) => WalletSendScreen(token: token);
}
