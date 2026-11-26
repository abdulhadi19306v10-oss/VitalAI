import 'dart:js_interop';

import 'package:web/web.dart' as web;

Future<String> printClinicalReportHtml(String htmlContent, String fileName) async {
  final popup = web.window.open('', '_blank', 'width=900,height=780');
  if (popup != null) {
    popup.document.open();
    popup.document.write(htmlContent.toJS);
    popup.document.close();
    popup.focus();
    popup.print();
    return 'Opened printable clinical report';
  }
  final blob = web.Blob(
    <JSAny>[htmlContent.toJS].toJS,
    web.BlobPropertyBag(type: 'text/html;charset=utf-8'),
  );
  final url = web.URL.createObjectURL(blob);
  final anchor = web.document.createElement('a') as web.HTMLAnchorElement
    ..href = url
    ..download = fileName
    ..style.display = 'none';
  web.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  web.URL.revokeObjectURL(url);
  return 'Downloaded printable report $fileName';
}
