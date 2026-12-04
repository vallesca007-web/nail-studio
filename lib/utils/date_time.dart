DateTime? parseStudioDateTime(String fecha, String hora) {
  final day = fecha.length >= 10 ? fecha.substring(0, 10) : fecha;
  final time = hora.length >= 5 ? hora.substring(0, 5) : hora;
  try {
    return DateTime.parse('${day}T$time:00');
  } on FormatException {
    return null;
  }
}
