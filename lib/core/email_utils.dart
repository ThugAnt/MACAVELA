/// E-poçt ünvanının sadə yoxlaması (server yenə də özü yoxlayır).
bool isValidEmail(String input) {
  final s = input.trim();
  if (s.isEmpty || s.contains(' ') || s.length > 254) return false;
  if (s.contains('@') == false) return false;
  final parts = s.split('@');
  if (parts.length != 2) return false;
  final local = parts[0];
  final domain = parts[1];
  if (local.isEmpty || domain.isEmpty) return false;
  if (!domain.contains('.')) return false;
  if (domain.startsWith('.') || domain.endsWith('.')) return false;
  if (domain.contains('..')) return false;
  return true;
}
