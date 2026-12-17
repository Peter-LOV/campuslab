String _dos(int n) => n.toString().padLeft(2, '0');

/// Fecha y hora local legible: 13/12/2026 15:04:09
String fechaHora(DateTime? f) {
  if (f == null) return 'nunca';
  final l = f.toLocal();
  return '${_dos(l.day)}/${_dos(l.month)}/${l.year} ${_dos(l.hour)}:${_dos(l.minute)}:${_dos(l.second)}';
}
