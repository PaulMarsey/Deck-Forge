/// The outcome of an operation that can fail in an expected way.
///
/// Switch over it exhaustively: `Ok` carries the value, `Err` carries a
/// typed failure with a stable code.
sealed class Result<T, F> {
  const Result();
}

/// A success carrying [value].
final class Ok<T, F> extends Result<T, F> {
  /// Creates a success.
  const Ok(this.value);

  /// The value produced.
  final T value;
}

/// A failure carrying [failure].
final class Err<T, F> extends Result<T, F> {
  /// Creates a failure.
  const Err(this.failure);

  /// What went wrong.
  final F failure;
}
