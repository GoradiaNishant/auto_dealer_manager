import '../models/price_list_item.dart';

class PriceMatchCandidate {
  const PriceMatchCandidate({
    required this.item,
    required this.score,
  });

  final PriceListItem item;
  final int score;
}

class PriceMatchResult {
  const PriceMatchResult({
    required this.bestMatch,
    required this.candidates,
    required this.isHighConfidence,
  });

  final PriceListItem? bestMatch;
  final List<PriceMatchCandidate> candidates;
  final bool isHighConfidence;
}

class PriceMatcherService {
  const PriceMatcherService();

  static const Set<String> _noiseTokens = {
    'alcazar',
    'facelift',
    'aura',
    'bayon',
    'creta',
    'new',
    'exter',
    'grand',
    'i10',
    'nios',
    'i20',
    'venue',
    'fmc',
    'verna',
    'prime',
    'pe',
    'edition',
    'addition',
    'pl',
    'kappa',
    'mpi',
    'crdi',
    'turbo',
    'gdi',
    '1.0',
    '1.0l',
    '1.2',
    '1.2l',
    '1.5',
    '1.5l',
    '1.5t',
    'petrol',
    'diesel',
    'cng',
    'ev',
    'electric',
    'dual',
  };

  static const Set<String> _transmissionTokens = {
    'mt',
    'at',
    'ivt',
    'dct',
    'amt',
  };

  static const Set<String> _seatingTokens = {'5s', '6s', '7s'};

  static String stockUnitKey(String model, String variant) =>
      '${model.trim().toLowerCase()}\u0000${variant.trim().toLowerCase()}';

  /// Builds a lookup map of `stockUnitKey(model, variant) -> best PriceListItem`
  /// for every unique `(model, variant)` pair found in stock items.
  Map<String, PriceListItem> mapStockVariants({
    required Iterable<({String model, String variant, String newTrim})> pairs,
    required List<PriceListItem> catalog,
  }) {
    if (catalog.isEmpty) return const {};
    final mapped = <String, PriceListItem>{};
    for (final pair in pairs) {
      final key = stockUnitKey(pair.model, pair.variant);
      if (mapped.containsKey(key)) continue;
      final res = findBestMatch(
        stockModel: pair.model,
        stockVariant: pair.variant,
        newTrim: pair.newTrim,
        catalog: catalog,
      );
      if (res.bestMatch != null) {
        mapped[key] = res.bestMatch!;
      }
    }
    return mapped;
  }

  /// Fail-safe lookup for the Quotation screen: when the user types e.g. "Creta"
  /// or "New Creta P" in Car Model, return all price list variants in that model
  /// family (or matching the typed keyword), ranked closest-first.
  List<PriceListItem> variantsForCarModelQuery(
    String query,
    List<PriceListItem> catalog,
  ) {
    final trimmed = query.trim();
    if (trimmed.isEmpty || catalog.isEmpty) return const [];

    final queryFamily = detectFamily(trimmed);
    final queryTokens = _tokenize(trimmed);

    final matched = <PriceMatchCandidate>[];
    for (final item in catalog) {
      final itemFamily = detectFamily('${item.model} ${item.variant}');
      if (queryFamily != null) {
        if (itemFamily != queryFamily) continue;
        final score = _scoreCandidate(
          stockModel: trimmed,
          stockVariant: trimmed,
          color: '',
          newTrim: trimmed,
          item: item,
        );
        matched.add(PriceMatchCandidate(item: item, score: score));
      } else {
        final haystack =
            '${item.model} ${item.variant} ${item.fuelType}'.toLowerCase();
        final lowerQ = trimmed.toLowerCase();
        final tokenHit = queryTokens.any(haystack.contains);
        if (haystack.contains(lowerQ) || (lowerQ.length >= 2 && tokenHit)) {
          final score = _scoreCandidate(
            stockModel: trimmed,
            stockVariant: trimmed,
            color: '',
            newTrim: '',
            item: item,
          );
          matched.add(PriceMatchCandidate(item: item, score: score));
        }
      }
    }

    matched.sort((a, b) => b.score.compareTo(a.score));
    return matched.map((c) => c.item).toList();
  }

  PriceMatchResult findBestMatch({
    required String stockModel,
    required String stockVariant,
    String color = '',
    String newTrim = '',
    required List<PriceListItem> catalog,
  }) {
    if (catalog.isEmpty) {
      return const PriceMatchResult(
        bestMatch: null,
        candidates: [],
        isHighConfidence: false,
      );
    }

    final stockFamily = detectFamily('$stockModel $stockVariant');
    final scored = <PriceMatchCandidate>[];

    for (final item in catalog) {
      final itemFamily = detectFamily('${item.model} ${item.variant}');
      if (stockFamily != null && itemFamily != null && stockFamily != itemFamily) {
        continue;
      }
      final score = _scoreCandidate(
        stockModel: stockModel,
        stockVariant: stockVariant,
        color: color,
        newTrim: newTrim,
        item: item,
      );
      scored.add(PriceMatchCandidate(item: item, score: score));
    }

    if (scored.isEmpty) {
      return const PriceMatchResult(
        bestMatch: null,
        candidates: [],
        isHighConfidence: false,
      );
    }

    scored.sort((a, b) => b.score.compareTo(a.score));
    final best = scored.first;
    final secondScore = scored.length > 1 ? scored[1].score : -999;

    // Require positive core score and meaningful margin over ties unless single hit.
    final isHighConfidence =
        best.score >= 45 && (scored.length == 1 || (best.score - secondScore) >= 8);

    return PriceMatchResult(
      bestMatch: best.score >= 25 ? best.item : null,
      candidates: scored.take(15).toList(),
      isHighConfidence: isHighConfidence,
    );
  }

  String? detectFamily(String text) {
    final lower = text.toLowerCase();
    if (lower.contains('prime') || lower.contains('taxi')) {
      return 'prime';
    }
    if (lower.contains('alcazar')) return 'alcazar';
    if (lower.contains('bayon')) return 'bayon';
    if (lower.contains('creta')) return 'creta';
    if (lower.contains('exter')) return 'exter';
    if (lower.contains('nios') || lower.contains('i10')) return 'nios';
    if (lower.contains('i20')) return 'i20';
    if (lower.contains('venue')) return 'venue';
    if (lower.contains('verna')) return 'verna';
    if (lower.contains('aura')) return 'aura';
    return null;
  }

  String? _detectFuel({
    required String model,
    required String variant,
  }) {
    final modelUpper = model.toUpperCase().trim();
    final variantUpper = variant.toUpperCase().trim();
    final combined = '$modelUpper $variantUpper';

    if (RegExp(r'\bCNG\b').hasMatch(combined)) return 'CNG';
    if (RegExp(r'\bEV\b').hasMatch(combined) ||
        combined.contains('ELECTRIC')) {
      return 'EV';
    }
    if (RegExp(r'\bDIESEL\b').hasMatch(combined) ||
        RegExp(r'\bCRDI\b').hasMatch(combined) ||
        RegExp(r'\bD$').hasMatch(modelUpper)) {
      return 'DIESEL';
    }
    if (RegExp(r'\bPETROL\b').hasMatch(combined) ||
        RegExp(r'\bMPI\b').hasMatch(combined) ||
        RegExp(r'\bKAPPA\b').hasMatch(combined) ||
        RegExp(r'\bGDI\b').hasMatch(combined) ||
        RegExp(r'\bP$').hasMatch(modelUpper)) {
      return 'PETROL';
    }
    return null;
  }

  int _scoreCandidate({
    required String stockModel,
    required String stockVariant,
    required String color,
    required String newTrim,
    required PriceListItem item,
  }) {
    var score = 0;

    final stockFamily = detectFamily('$stockModel $stockVariant');
    final itemFamily = detectFamily('${item.model} ${item.variant}');
    if (stockFamily != null && stockFamily == itemFamily) {
      score += 30;
    }

    // Fuel match
    final expectedFuel = _detectFuel(model: stockModel, variant: stockVariant);
    final itemFuel = _detectFuel(model: item.model, variant: '${item.variant} ${item.fuelType}');
    if (expectedFuel != null && itemFuel != null) {
      if (expectedFuel == itemFuel) {
        score += 40;
      } else {
        score -= 100;
      }
    }

    // Edition hints (Summer, Lounge, Knight, N Line, Electric)
    final trimLower = newTrim.toLowerCase();
    final stockAllLower = '$stockModel $stockVariant $newTrim'.toLowerCase();
    final itemAllLower = '${item.model} ${item.variant}'.toLowerCase();

    final stockIsSummer = stockAllLower.contains('summer');
    final itemIsSummer = itemAllLower.contains('summer');
    if (stockIsSummer && itemIsSummer) {
      score += 30;
    } else if (!stockIsSummer && itemIsSummer) {
      score -= 8; // Prefer standard edition unless trim isn't there.
    }

    final stockIsKnight = stockAllLower.contains('knight');
    final itemIsKnight = itemAllLower.contains('knight');
    if (stockIsKnight && itemIsKnight) {
      score += 30;
    } else if (stockIsKnight != itemIsKnight) {
      score -= 45;
    }

    final stockIsLounge = stockAllLower.contains('lounge');
    final itemIsLounge = itemAllLower.contains('lounge');
    if (stockIsLounge && itemIsLounge) {
      score += 30;
    } else if (stockIsLounge != itemIsLounge) {
      score -= 40;
    }

    final stockIsNLine =
        stockAllLower.contains('n line') || RegExp(r'\bn(6|8|10)\b').hasMatch(stockAllLower);
    final itemIsNLine =
        itemAllLower.contains('n line') || RegExp(r'\bn(6|8|10)\b').hasMatch(itemAllLower);
    if (stockIsNLine && itemIsNLine) {
      score += 25;
    } else if (stockIsNLine != itemIsNLine) {
      score -= 45;
    }

    // Dual Tone (DT) detection from variant OR dual-tone colour text
    final colorLower = color.toLowerCase();
    final stockIsDt = RegExp(r'\bdt\b').hasMatch(stockAllLower) ||
        trimLower.contains('dual tone') ||
        colorLower.contains('dual tone') ||
        colorLower.contains('black roof') ||
        colorLower.contains('+');
    final itemIsDt = RegExp(r'\bdt\b').hasMatch(itemAllLower);
    if (stockIsDt && itemIsDt) {
      score += 25;
    } else if (stockIsDt != itemIsDt) {
      score -= 22;
    }

    // Normalized variant core token comparison
    final sTokens = _coreTokens(stockVariant);
    final iTokens = _coreTokens(item.variant);

    final sSet = sTokens.toSet();
    final iSet = iTokens.toSet();

    // Transmission match
    final sTrans = sSet.intersection(_transmissionTokens);
    final iTrans = iSet.intersection(_transmissionTokens);
    if (sTrans.isNotEmpty && iTrans.isNotEmpty) {
      if (sTrans.intersection(iTrans).isNotEmpty) {
        score += 25;
      } else if (_areAutoTransmissionsCompatible(sTrans, iTrans)) {
        // Dealership stock often writes "AT" generically for iVT/DCT.
        score += 10;
      } else {
        score -= 45;
      }
    }

    // Seating capacity match (5S / 6S / 7S)
    final sSeats = sSet.intersection(_seatingTokens);
    final iSeats = iSet.intersection(_seatingTokens);
    if (sSeats.isNotEmpty && iSeats.isNotEmpty) {
      if (sSeats.intersection(iSeats).isNotEmpty) {
        score += 25;
      } else {
        score -= 55;
      }
    }

    // Core trim / grade tokens (excluding noise/transmission/seating/dt)
    final sGrades = sSet
        .difference(_transmissionTokens)
        .difference(_seatingTokens)
        .difference({'dt'});
    final iGrades = iSet
        .difference(_transmissionTokens)
        .difference(_seatingTokens)
        .difference({'dt'});

    if (sGrades.isNotEmpty && iGrades.isNotEmpty) {
      final matches = sGrades.intersection(iGrades).length;
      final missingFromItem = sGrades.difference(iGrades).length;
      final extraInItem = iGrades.difference(sGrades).length;

      score += matches * 32;
      score -= missingFromItem * 18;
      score -= extraInItem * 16;

      if (sGrades.length == iGrades.length && matches == sGrades.length) {
        score += 25;
      }
    }

    // Turbo distinction (e.g. Verna 1.5 Petrol HX 8 vs 1.5 Turbo Petrol HX 8)
    final stockTurbo = RegExp(r'\bturbo\b|\b1\.5t\b|\b1\.0t\b').hasMatch(stockAllLower);
    final itemTurbo = RegExp(r'\bturbo\b|\b1\.5t\b|\b1\.0t\b').hasMatch(
      '$itemAllLower ${item.fuelType.toLowerCase()}',
    );
    if (stockTurbo == itemTurbo) {
      score += 6;
    } else {
      score -= 8;
    }

    // Raw normalized variant equality tie-breaker
    if (sTokens.join(' ') == iTokens.join(' ')) {
      score += 15;
    }

    return score;
  }

  bool _areAutoTransmissionsCompatible(Set<String> a, Set<String> b) {
    const autoGroup = {'at', 'dct', 'ivt', 'amt'};
    return a.every(autoGroup.contains) && b.every(autoGroup.contains);
  }

  List<String> _tokenize(String raw) {
    var s = raw.toLowerCase();
    // Normalize HX spacing: "hx 6" -> "hx6", "hx6dt" -> "hx6 dt", "1.2mt" -> "1.2 mt"
    s = s.replaceAllMapped(
      RegExp(r'\bhx\s+(\d+\+?t?)\b'),
      (m) => 'hx${m.group(1)}',
    );
    s = s.replaceAllMapped(
      RegExp(r'\b(hx\d+\+?)(dt)\b'),
      (m) => '${m.group(1)} ${m.group(2)}',
    );
    s = s.replaceAllMapped(
      RegExp(r'(\d(?:\.\d)?)(mt|at|ivt|dct|amt)\b'),
      (m) => '${m.group(1)} ${m.group(2)}',
    );
    // Normalize option packs: "s (o)" / "s(o)" -> "s(o)", "sportz (o)" -> "sportz(o)"
    s = s.replaceAll(RegExp(r'\s*\(\s*o\s*\)'), '(o)');
    s = s.replaceAll(RegExp(r'\s*\(\s*hc\s*\)'), '(hc)');
    s = s.replaceAll(RegExp(r'[/,\-]'), ' ');
    return s
        .split(RegExp(r'\s+'))
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .toList();
  }

  List<String> _coreTokens(String raw) {
    return _tokenize(raw).where((t) => !_noiseTokens.contains(t)).toList();
  }
}
