/// Keeps recipe cards and their loading placeholders
/// consistent across screen sizes and accessibility settings.
int dishGridColumnCount({
  required double width,
  required bool compact,
  required double scaledTextSize,
}) {
  // Give enlarged accessibility text more horizontal space.
  if (scaledTextSize > 17) {
    return width >= 720 && scaledTextSize <= 28 ? 2 : 1;
  }

  final twoColumns = compact ? width >= 300 : width >= 360;

  return width >= 560 ? 3 : (twoColumns ? 2 : 1);
}
