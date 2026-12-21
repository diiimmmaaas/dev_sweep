String size(int n) {
  var v = n.toDouble();
  var i = 0;
  while (v >= 1000 && i < 4) {
    i++;
    v /= 1000;
  }
  return '${v.toStringAsFixed(i == 0 || v >= 100 ? 0 : 1).replaceAll('.', ',')} ${['Б', 'КБ', 'МБ', 'ГБ', 'ТБ'][i]}';
}
