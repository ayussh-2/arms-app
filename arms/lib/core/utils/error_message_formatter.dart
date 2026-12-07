class ErrorMessageFormatter {
  ErrorMessageFormatter._();

  static const String genericErrorMessage =
      'Something went wrong. Please try again later.';

  static final RegExp _technicalErrorPattern = RegExp(
    r'^\s*[\{\[]|^\s*[\w.]*(?:Exception|Error)\s*:|'
    r'(?:OperationException|GraphQLError|SocketException|TimeoutException|'
    r'ServerException|HttpException|FormatException|stacktrace|'
    r'connection error|status code|failed to (?:load|save|upload|update|delete|'
    r'fetch|create|generate|process)|'
    r'\b(?:error|failed|failure|connection|graphql|request|unable|could not)\b'
    r'[^:\n]*:|^\s*(?:unauthorized|forbidden|internal server error|'
    r'service unavailable|bad gateway)\b)',
    caseSensitive: false,
  );

  static String format(Object? error) {
    if (error is! String) return genericErrorMessage;

    final message = error.trim();
    if (message.isEmpty || _technicalErrorPattern.hasMatch(message)) {
      return genericErrorMessage;
    }
    return message;
  }
}
