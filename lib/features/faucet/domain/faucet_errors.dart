class FaucetException implements Exception {
  final String message;
  final String? code;
  final int? statusCode;

  /// Sanitized backend correlation ID, never a wallet challenge identifier.
  final String? requestId;

  /// Request path without a query string (which may contain wallet proof).
  final String? endpointPath;

  /// HTTP verb only (never query parameters or raw request).
  final String? httpMethod;
  final Map<String, dynamic> details;

  const FaucetException(
    this.message, {
    this.code,
    this.statusCode,
    this.requestId,
    this.endpointPath,
    this.httpMethod,
    this.details = const <String, dynamic>{},
  });

  bool get isRecoverableChallengeError =>
      this is FaucetExpiredChallengeError ||
      this is FaucetInvalidChallengeError;

  @override
  String toString() => message;
}

class FaucetNetworkError extends FaucetException {
  const FaucetNetworkError(
    super.message, {
    super.code,
    super.statusCode,
    super.requestId,
    super.endpointPath,
    super.httpMethod,
    super.details,
  });
}

class FaucetTimeoutError extends FaucetException {
  const FaucetTimeoutError(
    super.message, {
    super.code,
    super.statusCode,
    super.requestId,
    super.endpointPath,
    super.httpMethod,
    super.details,
  });
}

class FaucetInvalidChallengeError extends FaucetException {
  const FaucetInvalidChallengeError(
    super.message, {
    super.code,
    super.statusCode,
    super.requestId,
    super.endpointPath,
    super.httpMethod,
    super.details,
  });
}

class FaucetExpiredChallengeError extends FaucetException {
  const FaucetExpiredChallengeError(
    super.message, {
    super.code,
    super.statusCode,
    super.requestId,
    super.endpointPath,
    super.httpMethod,
    super.details,
  });
}

class FaucetInvalidSignatureError extends FaucetException {
  const FaucetInvalidSignatureError(
    super.message, {
    super.code,
    super.statusCode,
    super.requestId,
    super.endpointPath,
    super.httpMethod,
    super.details,
  });
}

class FaucetOriginNotAllowedError extends FaucetException {
  const FaucetOriginNotAllowedError(
    super.message, {
    super.code,
    super.statusCode,
    super.requestId,
    super.endpointPath,
    super.httpMethod,
    super.details,
  });
}

class FaucetRateLimitedError extends FaucetException {
  const FaucetRateLimitedError(
    super.message, {
    super.code,
    super.statusCode,
    super.requestId,
    super.endpointPath,
    super.httpMethod,
    super.details,
  });
}

class FaucetCooldownError extends FaucetException {
  const FaucetCooldownError(
    super.message, {
    super.code,
    super.statusCode,
    super.requestId,
    super.endpointPath,
    super.httpMethod,
    super.details,
  });
}

class FaucetBudgetExceededError extends FaucetException {
  const FaucetBudgetExceededError(
    super.message, {
    super.code,
    super.statusCode,
    super.requestId,
    super.endpointPath,
    super.httpMethod,
    super.details,
  });
}

class FaucetCaptchaRequiredError extends FaucetException {
  const FaucetCaptchaRequiredError(
    super.message, {
    super.code,
    super.statusCode,
    super.requestId,
    super.endpointPath,
    super.httpMethod,
    super.details,
  });
}

class FaucetInvalidTokenError extends FaucetException {
  const FaucetInvalidTokenError(
    super.message, {
    super.code,
    super.statusCode,
    super.requestId,
    super.endpointPath,
    super.httpMethod,
    super.details,
  });
}

class FaucetInvalidResponseError extends FaucetException {
  const FaucetInvalidResponseError(
    super.message, {
    super.code,
    super.statusCode,
    super.requestId,
    super.endpointPath,
    super.httpMethod,
    super.details,
  });
}

class FaucetServerError extends FaucetException {
  const FaucetServerError(
    super.message, {
    super.code,
    super.statusCode,
    super.requestId,
    super.endpointPath,
    super.httpMethod,
    super.details,
  });
}

String faucetUserMessage(Object error) {
  if (error is FaucetOriginNotAllowedError) {
    return 'This Wallet origin is not allowed by the Faucet deployment.';
  }
  if (error is FaucetRateLimitedError &&
      error.code == 'wallet_challenge_rate_limited') {
    final seconds = error.details['retry_after_seconds'];
    return seconds is int && seconds > 0
        ? 'Faucet challenge rate limited. Wait $seconds seconds before trying manually.'
        : 'Faucet challenge rate limited. Wait before trying manually.';
  }
  if (error is FaucetCooldownError || error is FaucetRateLimitedError) {
    return 'The Faucet is rate limited or this address is still cooling down.';
  }
  if (error is FaucetBudgetExceededError) {
    return 'The Faucet budget is exhausted for now.';
  }
  if (error is FaucetCaptchaRequiredError) {
    return 'The Faucet requires a valid captcha token.';
  }
  if (error is FaucetInvalidTokenError) {
    return 'The selected Faucet token is no longer available. Refresh the catalog and try again.';
  }
  if (error is FaucetInvalidSignatureError) {
    return 'The Faucet rejected the wallet signature. Check the active account and try again.';
  }
  if (error is FaucetTimeoutError) {
    return 'The Faucet request timed out. Try again manually.';
  }
  if (error is FaucetNetworkError || error is FaucetServerError) {
    return 'The Faucet is unavailable. Try again manually.';
  }
  if (error is FaucetException) {
    return error.message;
  }
  return 'The Faucet request failed. Try again manually.';
}

// Only controlled categories and numeric HTTP statuses. Never raw messages,
// URLs, queries, proof/challenge values, response bodies or local secrets.
String ownerRegistrationReadDiagnostic(Object error) {
  final String reason;
  if (error is FaucetInvalidResponseError) {
    reason = switch (error.message) {
      'Invalid owner registration' => 'invalid registration identity/status',
      'Invalid owner registration economics' =>
        'invalid registration economics',
      'Missing Faucet catalog records' => 'missing registration records',
      'Invalid Faucet catalog record' => 'invalid registration record shape',
      _ => 'invalid registration response',
    };
  } else if (error is FaucetTimeoutError) {
    reason = 'timeout';
  } else if (error is FaucetNetworkError) {
    reason = 'network failure';
  } else if (error is FaucetException &&
      error.statusCode != null &&
      error.statusCode! >= 100 &&
      error.statusCode! <= 599) {
    reason = 'HTTP ${error.statusCode}';
  } else {
    reason = 'local context or authentication unavailable';
  }
  return 'Owner registration list unavailable ($reason). No resource was changed.';
}
