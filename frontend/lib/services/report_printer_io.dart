import 'dart:convert';
import 'dart:io';

Future<String> printClinicalReportHtml(String htmlContent, String fileName) async {
  Directory targetDir = Directory.systemTemp;
  final home = Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'];
  if (home != null && home.isNotEmpty) {
    final downloads = Directory('$home${Platform.pathSeparator}Downloads');
    if (downloads.existsSync()) {
      targetDir = downloads;
    }
  }
  final outPath = '${targetDir.path}${Platform.pathSeparator}$fileName';
  await File(outPath).writeAsBytes(utf8.encode(htmlContent), flush: true);
  return 'Printable report saved to $outPath (open in browser to Print / Save PDF)';
}
