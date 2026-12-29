/// Định nghĩa 66 sách Kinh Thánh tiếng Việt và bộ chuẩn hóa địa chỉ Kinh Thánh
/// sang cách đọc tiếng Việt tự nhiên cho TTS.
///
/// Ví dụ:
/// - `Ma-thi-ơ 5:16-18` → `Ma thi ơ đoạn năm câu mười sáu đến mười tám`
/// - `1 Cô-rinh-tô 13:4-8` → `Cô rinh tô nhất đoạn mười ba câu bốn đến tám`
/// - `I Các Vua` → `Các Vua nhất`, `II Ti-mô-thê` → `Ti mô thê nhì`
/// - `Thi Thiên 119:105` → `Thi Thiên đoạn một trăm mười chín câu một trăm lẻ năm`
///
/// Quy tắc:
/// - Hỗ trợ đầy đủ 66 sách (Cựu Ước 39 sách + Tân Ước 27 sách), cả dạng có gạch nối,
///   không gạch nối và viết tắt phổ biến.
/// - Số đứng trước dấu `:` đọc là `đoạn`.
/// - Số đứng sau dấu `:` đọc là `câu`.
/// - Dấu `-` / `–` / `—` ở giữa hai số đọc là `đến`.
class BibleBookEntry {
  const BibleBookEntry({
    required this.canonical,
    required this.spokenName,
    required this.aliases,
    this.isNewTestament = false,
  });

  final String canonical;
  final String spokenName;
  final List<String> aliases;
  final bool isNewTestament;
}

class SpokenTokenMap {
  const SpokenTokenMap({
    required this.spokenStart,
    required this.spokenEnd,
    required this.displayStart,
    required this.displayEnd,
  });

  final int spokenStart;
  final int spokenEnd;
  final int displayStart;
  final int displayEnd;
}

class NormalizedTtsResult {
  const NormalizedTtsResult({
    required this.originalText,
    required this.spokenText,
    required this.tokenMaps,
  });

  final String originalText;
  final String spokenText;
  final List<SpokenTokenMap> tokenMaps;

  /// Ánh xạ khoảng ký tự trong `spokenText` về khoảng ký tự hiển thị gốc.
  (int start, int end) mapToDisplayRange(int spokenStart, int spokenEnd) {
    if (tokenMaps.isEmpty || originalText.isEmpty) {
      return (0, originalText.length);
    }
    int? bestStart;
    int? bestEnd;
    for (final m in tokenMaps) {
      if (m.spokenEnd > spokenStart && m.spokenStart < spokenEnd) {
        bestStart = bestStart == null
            ? m.displayStart
            : (m.displayStart < bestStart ? m.displayStart : bestStart);
        bestEnd = bestEnd == null
            ? m.displayEnd
            : (m.displayEnd > bestEnd ? m.displayEnd : bestEnd);
      }
    }
    if (bestStart != null && bestEnd != null) {
      return (bestStart, bestEnd);
    }
    // Fallback an toàn: tìm token gần nhất.
    for (final m in tokenMaps) {
      if (m.spokenStart >= spokenStart) {
        return (m.displayStart, m.displayEnd);
      }
    }
    return (tokenMaps.last.displayStart, tokenMaps.last.displayEnd);
  }
}

abstract final class BibleReferenceTtsNormalizer {
  /// Danh sách đầy đủ 66 sách Kinh Thánh (39 Cựu Ước + 27 Tân Ước).
  static const List<BibleBookEntry> all66Books = [
    // --- Cựu Ước (39 sách) ---
    BibleBookEntry(
      canonical: 'Sáng-thế Ký',
      spokenName: 'Sáng thế Ký',
      aliases: ['Sáng-thế Ký', 'Sáng thế Ký', 'Sáng-thế', 'Sáng thế', 'Sáng.', 'Sáng', 'St.'],
    ),
    BibleBookEntry(
      canonical: 'Xuất Ê-díp-tô Ký',
      spokenName: 'Xuất Ê díp tô Ký',
      aliases: ['Xuất Ê-díp-tô Ký', 'Xuất Ê díp tô Ký', 'Xuất Ê-díp-tô', 'Xuất Ê díp tô', 'Xuất.', 'Xuất', 'Xh.'],
    ),
    BibleBookEntry(
      canonical: 'Lê-vi Ký',
      spokenName: 'Lê vi Ký',
      aliases: ['Lê-vi Ký', 'Lê vi Ký', 'Lê-vi', 'Lê vi', 'Lê.', 'Lv.'],
    ),
    BibleBookEntry(
      canonical: 'Dân-số Ký',
      spokenName: 'Dân số Ký',
      aliases: ['Dân-số Ký', 'Dân số Ký', 'Dân-số', 'Dân số', 'Dân.', 'Ds.'],
    ),
    BibleBookEntry(
      canonical: 'Phục-truyền Luật-lệ Ký',
      spokenName: 'Phục truyền Luật lệ Ký',
      aliases: [
        'Phục-truyền Luật-lệ Ký',
        'Phục truyền Luật lệ Ký',
        'Phục-truyền',
        'Phục truyền',
        'Phục.',
        'Đnl.',
      ],
    ),
    BibleBookEntry(
      canonical: 'Giô-suê',
      spokenName: 'Giô suê',
      aliases: ['Giô-suê', 'Giô suê', 'Giô.', 'Gs.'],
    ),
    BibleBookEntry(
      canonical: 'Các Quan Xét',
      spokenName: 'Các Quan Xét',
      aliases: ['Các Quan Xét', 'Các Quan-xét', 'Quan Xét', 'Cqx.', 'Tl.'],
    ),
    BibleBookEntry(
      canonical: 'Ru-tơ',
      spokenName: 'Ru tơ',
      aliases: ['Ru-tơ', 'Ru tơ', 'Ru.'],
    ),
    BibleBookEntry(
      canonical: '1 Sa-mu-ên',
      spokenName: 'Sa mu ên nhất',
      aliases: ['1 Sa-mu-ên', '1 Sa mu ên', 'I Sa-mu-ên', 'I Sa mu ên', '1Sa.', '1 Sm.'],
    ),
    BibleBookEntry(
      canonical: '2 Sa-mu-ên',
      spokenName: 'Sa mu ên nhì',
      aliases: ['2 Sa-mu-ên', '2 Sa mu ên', 'II Sa-mu-ên', 'II Sa mu ên', '2Sa.', '2 Sm.'],
    ),
    BibleBookEntry(
      canonical: '1 Các Vua',
      spokenName: 'Các Vua nhất',
      aliases: ['1 Các Vua', '1 Các-vua', 'I Các Vua', 'I Các-vua', '1Vua', '1 V.'],
    ),
    BibleBookEntry(
      canonical: '2 Các Vua',
      spokenName: 'Các Vua nhì',
      aliases: ['2 Các Vua', '2 Các-vua', 'II Các Vua', 'II Các-vua', '2Vua', '2 V.'],
    ),
    BibleBookEntry(
      canonical: '1 Sử-ký',
      spokenName: 'Sử ký nhất',
      aliases: ['1 Sử-ký', '1 Sử ký', 'I Sử-ký', 'I Sử ký', '1Sử.', '1 Sb.'],
    ),
    BibleBookEntry(
      canonical: '2 Sử-ký',
      spokenName: 'Sử ký nhì',
      aliases: ['2 Sử-ký', '2 Sử ký', 'II Sử-ký', 'II Sử ký', '2Sử.', '2 Sb.'],
    ),
    BibleBookEntry(
      canonical: 'Ê-xơ-ra',
      spokenName: 'Ê xơ ra',
      aliases: ['Ê-xơ-ra', 'Ê xơ ra', 'Êx-ra', 'Er.'],
    ),
    BibleBookEntry(
      canonical: 'Nê-hê-mi',
      spokenName: 'Nê hê mi',
      aliases: ['Nê-hê-mi', 'Nê hê mi', 'Nê.', 'Nkm.'],
    ),
    BibleBookEntry(
      canonical: 'Ê-xơ-tê',
      spokenName: 'Ê xơ tê',
      aliases: ['Ê-xơ-tê', 'Ê xơ tê', 'Êt.'],
    ),
    BibleBookEntry(
      canonical: 'Gióp',
      spokenName: 'Gióp',
      aliases: ['Gióp', 'G.'],
    ),
    BibleBookEntry(
      canonical: 'Thi Thiên',
      spokenName: 'Thi Thiên',
      aliases: ['Thi-thiên', 'Thi Thiên', 'Thánh Vịnh', 'Thi.', 'Tv.'],
    ),
    BibleBookEntry(
      canonical: 'Châm-ngôn',
      spokenName: 'Châm ngôn',
      aliases: ['Châm-ngôn', 'Châm ngôn', 'Châm.', 'Cn.'],
    ),
    BibleBookEntry(
      canonical: 'Truyền-đạo',
      spokenName: 'Truyền đạo',
      aliases: ['Truyền-đạo', 'Truyền đạo', 'Truyền.', 'Gv.'],
    ),
    BibleBookEntry(
      canonical: 'Nhã-ca',
      spokenName: 'Nhã ca',
      aliases: ['Nhã-ca', 'Nhã ca', 'Dc.'],
    ),
    BibleBookEntry(
      canonical: 'Ê-sai',
      spokenName: 'Ê sai',
      aliases: ['Ê-sai', 'Ê sai', 'Ês.', 'Is.'],
    ),
    BibleBookEntry(
      canonical: 'Giê-rê-mi',
      spokenName: 'Giê rê mi',
      aliases: ['Giê-rê-mi', 'Giê rê mi', 'Giê.', 'Gr.'],
    ),
    BibleBookEntry(
      canonical: 'Ca-thương',
      spokenName: 'Ca thương',
      aliases: ['Ca-thương', 'Ca thương', 'Ca.', 'Ac.'],
    ),
    BibleBookEntry(
      canonical: 'Ê-xê-chi-ên',
      spokenName: 'Ê xê chi ên',
      aliases: ['Ê-xê-chi-ên', 'Ê xê chi ên', 'Ê-xê.', 'Ed.'],
    ),
    BibleBookEntry(
      canonical: 'Đa-ni-ên',
      spokenName: 'Đa ni ên',
      aliases: ['Đa-ni-ên', 'Đa ni ên', 'Đa.', 'Đn.'],
    ),
    BibleBookEntry(
      canonical: 'Ô-sê',
      spokenName: 'Ô sê',
      aliases: ['Ô-sê', 'Ô sê', 'Ôs.', 'Hs.'],
    ),
    BibleBookEntry(
      canonical: 'Giô-ên',
      spokenName: 'Giô ên',
      aliases: ['Giô-ên', 'Giô ên', 'Ge.'],
    ),
    BibleBookEntry(
      canonical: 'A-mốt',
      spokenName: 'A mốt',
      aliases: ['A-mốt', 'A mốt', 'Am.'],
    ),
    BibleBookEntry(
      canonical: 'Áp-đia',
      spokenName: 'Áp đia',
      aliases: ['Áp-đia', 'Áp đia', 'Áp.', 'Op.'],
    ),
    BibleBookEntry(
      canonical: 'Giô-na',
      spokenName: 'Giô na',
      aliases: ['Giô-na', 'Giô na', 'Gn.'],
    ),
    BibleBookEntry(
      canonical: 'Mi-chê',
      spokenName: 'Mi chê',
      aliases: ['Mi-chê', 'Mi chê', 'Mi.', 'Mk.'],
    ),
    BibleBookEntry(
      canonical: 'Na-hum',
      spokenName: 'Na hum',
      aliases: ['Na-hum', 'Na hum', 'Na.'],
    ),
    BibleBookEntry(
      canonical: 'Ha-ba-cúc',
      spokenName: 'Ha ba cúc',
      aliases: ['Ha-ba-cúc', 'Ha ba cúc', 'Ha.', 'Kb.'],
    ),
    BibleBookEntry(
      canonical: 'Sô-phô-ni',
      spokenName: 'Sô phô ni',
      aliases: ['Sô-phô-ni', 'Sô phô ni', 'Sô.', 'Xp.'],
    ),
    BibleBookEntry(
      canonical: 'A-ghê',
      spokenName: 'A ghê',
      aliases: ['A-ghê', 'A ghê', 'Kg.'],
    ),
    BibleBookEntry(
      canonical: 'Xa-cha-ri',
      spokenName: 'Xa cha ri',
      aliases: ['Xa-cha-ri', 'Xa cha ri', 'Xa.', 'Dcr.'],
    ),
    BibleBookEntry(
      canonical: 'Ma-la-chi',
      spokenName: 'Ma la chi',
      aliases: ['Ma-la-chi', 'Ma la chi', 'Ma.', 'Ml.'],
    ),

    // --- Tân Ước (27 sách) ---
    BibleBookEntry(
      canonical: 'Ma-thi-ơ',
      spokenName: 'Ma thi ơ',
      aliases: ['Ma-thi-ơ', 'Ma thi ơ', 'Mat.', 'Mat', 'Mt.'],
      isNewTestament: true,
    ),
    BibleBookEntry(
      canonical: 'Mác',
      spokenName: 'Mác',
      aliases: ['Mác', 'Mc.'],
      isNewTestament: true,
    ),
    BibleBookEntry(
      canonical: 'Lu-ca',
      spokenName: 'Lu ca',
      aliases: ['Lu-ca', 'Lu ca', 'Lu.', 'Lc.'],
      isNewTestament: true,
    ),
    BibleBookEntry(
      canonical: 'Giăng',
      spokenName: 'Giăng',
      aliases: ['Giăng', 'Gi.', 'Ga.'],
      isNewTestament: true,
    ),
    BibleBookEntry(
      canonical: 'Công-vụ các Sứ-đồ',
      spokenName: 'Công vụ các Sứ đồ',
      aliases: [
        'Công-vụ các Sứ-đồ',
        'Công vụ các Sứ đồ',
        'Công-vụ',
        'Công vụ',
        'Công.',
        'Cv.',
      ],
      isNewTestament: true,
    ),
    BibleBookEntry(
      canonical: 'Rô-ma',
      spokenName: 'Rô ma',
      aliases: ['Rô-ma', 'Rô ma', 'Rô.', 'Rm.'],
      isNewTestament: true,
    ),
    BibleBookEntry(
      canonical: '1 Cô-rinh-tô',
      spokenName: 'Cô rinh tô nhất',
      aliases: ['1 Cô-rinh-tô', '1 Cô rinh tô', 'I Cô-rinh-tô', 'I Cô rinh tô', '1 Cô.', '1 Cr.'],
      isNewTestament: true,
    ),
    BibleBookEntry(
      canonical: '2 Cô-rinh-tô',
      spokenName: 'Cô rinh tô nhì',
      aliases: ['2 Cô-rinh-tô', '2 Cô rinh tô', 'II Cô-rinh-tô', 'II Cô rinh tô', '2 Cô.', '2 Cr.'],
      isNewTestament: true,
    ),
    BibleBookEntry(
      canonical: 'Ga-la-ti',
      spokenName: 'Ga la ti',
      aliases: ['Ga-la-ti', 'Ga la ti', 'Ga-la.', 'Gl.'],
      isNewTestament: true,
    ),
    BibleBookEntry(
      canonical: 'Ê-phê-sô',
      spokenName: 'Ê phê sô',
      aliases: ['Ê-phê-sô', 'Ê phê sô', 'Êph.', 'Ep.'],
      isNewTestament: true,
    ),
    BibleBookEntry(
      canonical: 'Phi-líp',
      spokenName: 'Phi líp',
      aliases: ['Phi-líp', 'Phi líp', 'Phi.', 'Pl.'],
      isNewTestament: true,
    ),
    BibleBookEntry(
      canonical: 'Cô-lô-se',
      spokenName: 'Cô lô se',
      aliases: ['Cô-lô-se', 'Cô lô se', 'Cô.', 'Cl.'],
      isNewTestament: true,
    ),
    BibleBookEntry(
      canonical: '1 Tê-sa-lô-ni-ca',
      spokenName: 'Tê sa lô ni ca nhất',
      aliases: [
        '1 Tê-sa-lô-ni-ca',
        '1 Tê sa lô ni ca',
        'I Tê-sa-lô-ni-ca',
        'I Tê sa lô ni ca',
        '1 Tê.',
        '1 Tx.',
      ],
      isNewTestament: true,
    ),
    BibleBookEntry(
      canonical: '2 Tê-sa-lô-ni-ca',
      spokenName: 'Tê sa lô ni ca nhì',
      aliases: [
        '2 Tê-sa-lô-ni-ca',
        '2 Tê sa lô ni ca',
        'II Tê-sa-lô-ni-ca',
        'II Tê sa lô ni ca',
        '2 Tê.',
        '2 Tx.',
      ],
      isNewTestament: true,
    ),
    BibleBookEntry(
      canonical: '1 Ti-mô-thê',
      spokenName: 'Ti mô thê nhất',
      aliases: ['1 Ti-mô-thê', '1 Ti mô thê', 'I Ti-mô-thê', 'I Ti mô thê', '1 Ti.', '1 Tm.'],
      isNewTestament: true,
    ),
    BibleBookEntry(
      canonical: '2 Ti-mô-thê',
      spokenName: 'Ti mô thê nhì',
      aliases: ['2 Ti-mô-thê', '2 Ti mô thê', 'II Ti-mô-thê', 'II Ti mô thê', '2 Ti.', '2 Tm.'],
      isNewTestament: true,
    ),
    BibleBookEntry(
      canonical: 'Tít',
      spokenName: 'Tít',
      aliases: ['Tít', 'Tt.'],
      isNewTestament: true,
    ),
    BibleBookEntry(
      canonical: 'Phi-lê-môn',
      spokenName: 'Phi lê môn',
      aliases: ['Phi-lê-môn', 'Phi lê môn', 'Plm.'],
      isNewTestament: true,
    ),
    BibleBookEntry(
      canonical: 'Hê-bơ-rơ',
      spokenName: 'Hê bơ rơ',
      aliases: ['Hê-bơ-rơ', 'Hê bơ rơ', 'Hê.', 'Dt.'],
      isNewTestament: true,
    ),
    BibleBookEntry(
      canonical: 'Gia-cơ',
      spokenName: 'Gia cơ',
      aliases: ['Gia-cơ', 'Gia cơ', 'Gia.', 'Gc.'],
      isNewTestament: true,
    ),
    BibleBookEntry(
      canonical: '1 Phi-e-rơ',
      spokenName: 'Phi e rơ nhất',
      aliases: ['1 Phi-e-rơ', '1 Phi e rơ', 'I Phi-e-rơ', 'I Phi e rơ', '1 Phi.', '1 Pr.'],
      isNewTestament: true,
    ),
    BibleBookEntry(
      canonical: '2 Phi-e-rơ',
      spokenName: 'Phi e rơ nhì',
      aliases: ['2 Phi-e-rơ', '2 Phi e rơ', 'II Phi-e-rơ', 'II Phi e rơ', '2 Phi.', '2 Pr.'],
      isNewTestament: true,
    ),
    BibleBookEntry(
      canonical: '1 Giăng',
      spokenName: 'Giăng nhất',
      aliases: ['1 Giăng', 'I Giăng', '1 Gi.', '1 Ga.'],
      isNewTestament: true,
    ),
    BibleBookEntry(
      canonical: '2 Giăng',
      spokenName: 'Giăng nhì',
      aliases: ['2 Giăng', 'II Giăng', '2 Gi.', '2 Ga.'],
      isNewTestament: true,
    ),
    BibleBookEntry(
      canonical: '3 Giăng',
      spokenName: 'Giăng ba',
      aliases: ['3 Giăng', 'III Giăng', '3 Gi.', '3 Ga.'],
      isNewTestament: true,
    ),
    BibleBookEntry(
      canonical: 'Giu-đe',
      spokenName: 'Giu đe',
      aliases: ['Giu-đe', 'Giu đe', 'Giu.', 'Gđ.'],
      isNewTestament: true,
    ),
    BibleBookEntry(
      canonical: 'Khải-huyền',
      spokenName: 'Khải huyền',
      aliases: ['Khải-huyền', 'Khải huyền', 'Khải.', 'Kh.'],
      isNewTestament: true,
    ),
  ];

  static final Map<String, String> _aliasToSpoken = _buildAliasMap();
  static final RegExp _referenceRegex = _buildReferenceRegex();
  static final RegExp _standaloneNumberedBookRegex =
      _buildStandaloneNumberedBookRegex();

  static Map<String, String> _buildAliasMap() {
    final map = <String, String>{};
    for (final book in all66Books) {
      for (final alias in book.aliases) {
        map[alias.toLowerCase()] = book.spokenName;
      }
    }
    return map;
  }

  static RegExp _buildReferenceRegex() {
    final sortedAliases = <String>[];
    for (final book in all66Books) {
      sortedAliases.addAll(book.aliases);
    }
    sortedAliases.sort((a, b) => b.length.compareTo(a.length));
    final bookAlt = sortedAliases.map(RegExp.escape).join('|');
    // Khớp: <Tên sách> <đoạn>:<câu>[-–—<câu hoặc đoạn:câu>][, <câu>[-<câu>]]*
    // Dùng lookbehind không cho phép dính chữ cái trước tên sách (tránh khớp nhầm giữa từ).
    return RegExp(
      '(?<![\\p{L}\\p{N}])($bookAlt)\\s+(\\d+)\\s*:\\s*(\\d+(?:\\s*[-–—]\\s*\\d+(?:\\s*:\\s*\\d+)?)?(?:\\s*,\\s*\\d+(?:\\s*[-–—]\\s*\\d+)?)*)',
      caseSensitive: false,
      unicode: true,
    );
  }

  /// Khớp riêng tên các sách Kinh Thánh đánh số (`1/2/3` hoặc `I/II/III`) khi đứng
  /// độc lập không kèm `:câu` (ví dụ: `I Các Vua` → `Các Vua nhất`).
  static RegExp _buildStandaloneNumberedBookRegex() {
    final numberedPrefix = RegExp(r'^(?:1|2|3|I|II|III)\s+');
    final aliases = <String>[];
    for (final book in all66Books) {
      if (!RegExp(r'^[123]\s+').hasMatch(book.canonical)) continue;
      for (final alias in book.aliases) {
        if (numberedPrefix.hasMatch(alias) && !alias.endsWith('.')) {
          aliases.add(alias);
        }
      }
    }
    aliases.sort((a, b) => b.length.compareTo(a.length));
    final alt = aliases.map(RegExp.escape).join('|');
    return RegExp(
      '(?<![\\p{L}\\p{N}])($alt)(?![\\p{L}\\p{N}])',
      caseSensitive: false,
      unicode: true,
    );
  }

  /// Chuyển đổi chuỗi chứa địa chỉ Kinh Thánh sang dạng chữ đọc tiếng Việt tự nhiên.
  static String normalize(String input) => normalizeWithSpans(input).spokenText;

  /// Từ mượn tiếng nước ngoài thường gặp trong sách Cơ Đốc mà bộ đọc TTS hay
  /// đọc theo kiểu tiếng Anh (vd: `Christ` → "Crai-st"). Chuyển sang cách đọc Việt:
  /// `Christ` → `Crít` (chữ i đọc là i), `Jesus/Jêsus` → `Giê-xu`.
  static const Map<String, String> foreignPronunciations = {
    'christ': 'Crít',
    'christs': 'Crít',
    'jesus': 'Giê-xu',
    'jêsus': 'Giê-xu',
    'jésus': 'Giê-xu',
    'christian': 'Cơ Đốc nhân',
    'christians': 'Cơ Đốc nhân',
    'amen': 'A-men',
    'hallelujah': 'Ha-lê-lu-gia',
    'alleluia': 'A-lê-lu-gia',
  };

  static final RegExp _foreignWordRe = RegExp(
    r"[A-Za-zÀ-ỹ]+",
    unicode: true,
  );

  /// Chữ cái viết tắt tiếng Anh/Việt dễ trùng chữ số La Mã (chỉ đọc thành số
  /// khi đứng ngay sau từ chỉ cấu trúc như `Chương`, `Phần`, `Thế kỷ`, `Tập`, `Mục`...).
  static const Set<String> _ambiguousRomanTokens = {
    'C',
    'D',
    'L',
    'M',
    'CD',
    'CM',
    'CV',
    'DC',
    'DL',
    'DM',
    'CL',
    'LV',
    'MC',
    'MD',
    'ML',
    'XL',
    'XC',
  };

  /// Các từ đứng trước báo hiệu chắc chắn token phía sau là số La Mã.
  static const Set<String> _romanContextPrevWords = {
    'chương',
    'phần',
    'mục',
    'tập',
    'quyển',
    'lục', // phụ lục
    'bài',
    'điều',
    'khoản',
    'kỷ', // thế kỷ
    'số',
    'bước',
    'đời',
    'triều',
    'đồng', // công đồng
    'hội', // đại hội
    'nghị', // hội nghị
    'năm',
    'trang',
    'bảng',
    'hình',
    'đồ', // sơ đồ
    'đoạn',
    'câu',
    'vua',
    'hoàng', // giáo hoàng
    'phẩm',
    'hạng',
    'loại',
    'phụ',
    'đại',
    'tiểu',
    'nhóm',
    'kỳ',
    'lớp',
    'thứ',
    'thư',
    'sách',
  };

  /// Các từ đứng trước báo hiệu `I`, `V`, `X` có thể là chữ cái/ký hiệu chứ không phải số.
  static const Set<String> _nonRomanPrevWords = {
    'tia',
    'chữ',
    'ký',
    'kí',
    'biến',
    'ẩn',
    'vitamin',
    'gen',
    'hệ', // thế hệ X
    'size',
    'cỡ',
  };

  static final RegExp _strictRomanRe = RegExp(
    r'^(?=[IVXLCDM]+$)M{0,3}(?:CM|CD|D?C{0,3})(?:XC|XL|L?X{0,3})(?:IX|IV|V?I{0,3})$',
  );

  static final RegExp _romanTokenWrapRe = RegExp(
    r'^([^A-Za-zÀ-ỹ0-9]*)([IVXLCDM]+)(?:\s*([-–—])\s*([IVXLCDM]+))?([^A-Za-zÀ-ỹ0-9]*)$',
  );

  static final RegExp _cleanLowerWordRe = RegExp(r'[a-zà-ỹ0-9]+', unicode: true);

  /// Chuyển chuỗi số La Mã hợp lệ (in hoa, `I`..`MMMCMXCIX`) thành số nguyên (1..3999).
  /// Trả về `null` nếu không phải số La Mã chuẩn.
  static int? romanToInt(String input) {
    if (input.isEmpty || !_strictRomanRe.hasMatch(input)) return null;
    const values = {
      'I': 1,
      'V': 5,
      'X': 10,
      'L': 50,
      'C': 100,
      'D': 500,
      'M': 1000,
    };
    var total = 0;
    for (var i = 0; i < input.length; i++) {
      final cur = values[input[i]]!;
      final next = i + 1 < input.length ? values[input[i + 1]]! : 0;
      if (cur < next) {
        total -= cur;
      } else {
        total += cur;
      }
    }
    return total > 0 ? total : null;
  }

  static bool _shouldConvertRoman(String token, String prevLowerWord) {
    if (romanToInt(token) == null) return false;
    if (_ambiguousRomanTokens.contains(token)) {
      return _romanContextPrevWords.contains(prevLowerWord);
    }
    if ((token == 'I' || token == 'V' || token == 'X') &&
        _nonRomanPrevWords.contains(prevLowerWord)) {
      return false;
    }
    return true;
  }

  /// Chuyển số La Mã (kể cả khoảng như `I-III`, `IV–VI`) trong một token sang số tự nhiên tiếng Việt.
  /// Trả về `null` nếu token không phải số La Mã cần chuyển.
  static String? fixRomanNumeralToken(
    String piece, {
    String prevLowerWord = '',
  }) {
    final m = _romanTokenWrapRe.firstMatch(piece);
    if (m == null) return null;
    final prefix = m.group(1) ?? '';
    final r1 = m.group(2)!;
    final dash = m.group(3);
    final r2 = m.group(4);
    final suffix = m.group(5) ?? '';

    final n1 = romanToInt(r1);
    if (n1 == null) return null;

    if (dash != null && r2 != null) {
      final n2 = romanToInt(r2);
      if (n2 == null) return null;
      return '$prefix${numberToVietnamese(n1)} đến ${numberToVietnamese(n2)}$suffix';
    }

    if (!_shouldConvertRoman(r1, prevLowerWord)) return null;
    return '$prefix${numberToVietnamese(n1)}$suffix';
  }

  /// Sửa cách đọc từng từ (giữ nguyên dấu câu, gạch nối: `Jêsus-Christ,` → `Giê-xu Crít,`).
  static String fixForeignPronunciation(String word) {
    if (!word.toLowerCase().contains(
      RegExp(r'christ|jesus|jêsus|jésus|amen|alleluia|hallelujah'),
    )) {
      return word;
    }
    var result = word.replaceAllMapped(_foreignWordRe, (m) {
      final hit = foreignPronunciations[m.group(0)!.toLowerCase()];
      return hit ?? m.group(0)!;
    });
    result = result.replaceAll('Giê-xu-Crít', 'Giê-xu Crít');
    return result;
  }

  /// Chuẩn hóa văn bản kèm bảng ánh xạ từ ngữ để tô sáng karaoke từng chữ luôn khớp
  /// chính xác ngay cả khi `Ma-thi-ơ 5:16-18` mở rộng thành 11 tiếng
  /// hoặc số La Mã `XXI` mở rộng thành `hai mươi mốt`.
  static NormalizedTtsResult normalizeWithSpans(String input) {
    if (input.isEmpty) {
      return const NormalizedTtsResult(
        originalText: '',
        spokenText: '',
        tokenMaps: [],
      );
    }

    final buffer = StringBuffer();
    final tokenMaps = <SpokenTokenMap>[];
    var cursor = 0;

    void appendRawSegment(String segment, int baseOffset) {
      if (segment.isEmpty) return;
      final pieceRe = RegExp(r'\S+|\s+');
      final matches = pieceRe.allMatches(segment).toList();
      final nonSpaceIndices = <int>[];
      for (var i = 0; i < matches.length; i++) {
        if (matches[i].group(0)!.trim().isNotEmpty) {
          nonSpaceIndices.add(i);
        }
      }

      final wordOrderOf = <int, int>{};
      for (var pos = 0; pos < nonSpaceIndices.length; pos++) {
        wordOrderOf[nonSpaceIndices[pos]] = pos;
      }

      String cleanPrevAt(int orderPos) {
        if (orderPos <= 0) return '';
        final prevPiece = matches[nonSpaceIndices[orderPos - 1]].group(0)!;
        final m = _cleanLowerWordRe.allMatches(prevPiece.toLowerCase());
        return m.isEmpty ? '' : m.last.group(0)!;
      }

      bool isRomanPieceAt(int orderPos) {
        if (orderPos < 0 || orderPos >= nonSpaceIndices.length) return false;
        final p = matches[nonSpaceIndices[orderPos]].group(0)!;
        final m = _romanTokenWrapRe.firstMatch(p);
        if (m == null || m.group(3) != null) return false;
        return _shouldConvertRoman(m.group(2)!, cleanPrevAt(orderPos));
      }

      for (var i = 0; i < matches.length; i++) {
        final pm = matches[i];
        final piece = pm.group(0)!;
        if (piece.trim().isEmpty) {
          buffer.write(piece);
          continue;
        }
        final orderPos = wordOrderOf[i]!;
        final prevWord = cleanPrevAt(orderPos);

        String spoken;
        if ((piece == '-' || piece == '–' || piece == '—') &&
            isRomanPieceAt(orderPos - 1) &&
            isRomanPieceAt(orderPos + 1)) {
          spoken = 'đến';
        } else {
          spoken =
              fixRomanNumeralToken(piece, prevLowerWord: prevWord) ??
              fixForeignPronunciation(piece);
        }

        final outStart = buffer.length;
        buffer.write(spoken);
        final wordRe = RegExp(r'\S+');
        for (final wm in wordRe.allMatches(spoken)) {
          tokenMaps.add(
            SpokenTokenMap(
              spokenStart: outStart + wm.start,
              spokenEnd: outStart + wm.end,
              displayStart: baseOffset + pm.start,
              displayEnd: baseOffset + pm.end,
            ),
          );
        }
      }
    }

    void appendWithStandaloneBooks(String segment, int baseOffset) {
      if (segment.isEmpty) return;
      var localCursor = 0;
      for (final bm in _standaloneNumberedBookRegex.allMatches(segment)) {
        if (bm.start > localCursor) {
          appendRawSegment(
            segment.substring(localCursor, bm.start),
            baseOffset + localCursor,
          );
        }
        final alias = bm.group(1)!;
        final spokenBook =
            _aliasToSpoken[alias.toLowerCase()] ?? alias.replaceAll('-', ' ');
        final outStart = buffer.length;
        buffer.write(spokenBook);
        final wordRe = RegExp(r'\S+');
        for (final wm in wordRe.allMatches(spokenBook)) {
          tokenMaps.add(
            SpokenTokenMap(
              spokenStart: outStart + wm.start,
              spokenEnd: outStart + wm.end,
              displayStart: baseOffset + bm.start,
              displayEnd: baseOffset + bm.end,
            ),
          );
        }
        localCursor = bm.end;
      }
      if (localCursor < segment.length) {
        appendRawSegment(
          segment.substring(localCursor),
          baseOffset + localCursor,
        );
      }
    }

    for (final match in _referenceRegex.allMatches(input)) {
      if (match.start > cursor) {
        appendWithStandaloneBooks(input.substring(cursor, match.start), cursor);
      }

      final alias = match.group(1)!;
      final chapterNum = int.tryParse(match.group(2)!) ?? 0;
      final tail = match.group(3)!;
      final spokenBook = _aliasToSpoken[alias.toLowerCase()] ?? alias.replaceAll('-', ' ');
      final spokenRef = _formatSpokenReference(spokenBook, chapterNum, tail);

      final outStart = buffer.length;
      buffer.write(spokenRef);
      final wordRe = RegExp(r'\S+');
      for (final wm in wordRe.allMatches(spokenRef)) {
        tokenMaps.add(
          SpokenTokenMap(
            spokenStart: outStart + wm.start,
            spokenEnd: outStart + wm.end,
            displayStart: match.start,
            displayEnd: match.end,
          ),
        );
      }
      cursor = match.end;
    }

    if (cursor < input.length) {
      appendWithStandaloneBooks(input.substring(cursor), cursor);
    }

    return NormalizedTtsResult(
      originalText: input,
      spokenText: buffer.toString(),
      tokenMaps: tokenMaps,
    );
  }

  static String _formatSpokenReference(
    String spokenBook,
    int chapterNum,
    String tail,
  ) {
    final parts = tail.split(RegExp(r'\s*,\s*'));
    final spokenParts = <String>[];

    for (var i = 0; i < parts.length; i++) {
      final p = parts[i].trim();
      final crossChap = RegExp(r'^(\d+)\s*[-–—]\s*(\d+)\s*:\s*(\d+)$').firstMatch(p);
      if (crossChap != null) {
        final v1 = int.parse(crossChap.group(1)!);
        final c2 = int.parse(crossChap.group(2)!);
        final v2 = int.parse(crossChap.group(3)!);
        spokenParts.add(
          '${i == 0 ? 'câu ' : ''}${numberToVietnamese(v1)} đến đoạn ${numberToVietnamese(c2)} câu ${numberToVietnamese(v2)}',
        );
        continue;
      }

      final rangeMatch = RegExp(r'^(\d+)\s*[-–—]\s*(\d+)$').firstMatch(p);
      if (rangeMatch != null) {
        final v1 = int.parse(rangeMatch.group(1)!);
        final v2 = int.parse(rangeMatch.group(2)!);
        spokenParts.add(
          '${i == 0 ? 'câu ' : ''}${numberToVietnamese(v1)} đến ${numberToVietnamese(v2)}',
        );
        continue;
      }

      final singleMatch = RegExp(r'^(\d+)$').firstMatch(p);
      if (singleMatch != null) {
        final v = int.parse(singleMatch.group(1)!);
        spokenParts.add('${i == 0 ? 'câu ' : ''}${numberToVietnamese(v)}');
        continue;
      }

      spokenParts.add(p);
    }

    return '$spokenBook đoạn ${numberToVietnamese(chapterNum)} ${spokenParts.join(', ')}';
  }

  /// Chuyển số nguyên không âm (0..9999) sang chữ tiếng Việt.
  static String numberToVietnamese(int n) {
    if (n < 0) return 'âm ${numberToVietnamese(-n)}';
    const ones = [
      'không',
      'một',
      'hai',
      'ba',
      'bốn',
      'năm',
      'sáu',
      'bảy',
      'tám',
      'chín',
    ];
    if (n < 10) return ones[n];
    if (n < 20) {
      if (n == 10) return 'mười';
      if (n == 15) return 'mười lăm';
      return 'mười ${ones[n % 10]}';
    }
    if (n < 100) {
      final tens = n ~/ 10;
      final unit = n % 10;
      final head = '${ones[tens]} mươi';
      if (unit == 0) return head;
      if (unit == 1) return '$head mốt';
      if (unit == 5) return '$head lăm';
      return '$head ${ones[unit]}';
    }
    if (n < 1000) {
      final hundreds = n ~/ 100;
      final rem = n % 100;
      final head = '${ones[hundreds]} trăm';
      if (rem == 0) return head;
      if (rem < 10) return '$head lẻ ${ones[rem]}';
      return '$head ${numberToVietnamese(rem)}';
    }
    final thousands = n ~/ 1000;
    final rem = n % 1000;
    final head = '${numberToVietnamese(thousands)} nghìn';
    if (rem == 0) return head;
    if (rem < 10) return '$head không trăm lẻ ${ones[rem]}';
    if (rem < 100) return '$head không trăm ${numberToVietnamese(rem)}';
    return '$head ${numberToVietnamese(rem)}';
  }
}
