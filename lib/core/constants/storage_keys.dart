abstract final class StorageKeys {
  static const onboardingCompleted = 'onboarding_completed';
  static const walletCreated = 'wallet_created';
  static const lockEnabled = 'lock_enabled';
  static const hideBalances = 'hide_balances';
  static const themeModePreference = 'theme_mode_preference';
  static const appPin = 'app_pin';

  static const walletType = 'wallet_type';
  static const walletMnemonic = 'wallet_mnemonic';
  static const walletPrivateKey = 'wallet_private_key';
  static const walletAddress = 'wallet_address';
  static const walletAccountName = 'wallet_account_name';
  static const biometricEnabled = 'biometric_enabled';

  static const walletAccountsJson = 'wallet_accounts_json';
  static const walletActiveAccountId = 'wallet_active_account_id';
  static const walletDefaultAccountId = 'wallet_default_account_id';
  static const walletStorageVersion = 'wallet_storage_version';
  static const walletImportedPrivateKeysJson =
      'wallet_imported_private_keys_json';

  static const tokenRegistryJson = 'token_registry_json';
  static const trackedErc20ContractsJson = 'tracked_erc20_contracts_v1';
  static const ownerRegistrationJournalJson = 'owner_registration_journal_v1';
  static const contractDeploymentJournalJson = 'contract_deployments_v1';
  static const txHistoryJson = 'tx_history_json';

  static const rpcActiveIndex = 'rpc_active_index';
  static const rpcCooldownUntilByUrl = 'rpc_cooldown_until_by_url';
}
