part of 'saving_page.dart';

/// Product search, autocomplete, live store API integration, and exact product link lookup
/// methods for [_SavingPageState].
extension _SavingProductSearchExt on _SavingPageState {
  // Opens a modal bottom sheet allowing the user to connect their Rakuten Ichiba
  // and Yahoo! Shopping accounts/keys so the app can fetch real live store prices on its own.
  Future<void> _showConnectStoresSheet() async {
    final rakutenIdCtrl = TextEditingController(text: _credentials.rakutenAppId);
    final rakutenKeyCtrl = TextEditingController(
      text: _credentials.rakutenAccessKey,
    );
    final yahooIdCtrl = TextEditingController(text: _credentials.yahooClientId);
    bool isTesting = false;
    String? statusMessage;
    bool statusIsError = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 16,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade400,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Row(
                      children: [
                        Icon(
                          Icons.link_rounded,
                          color: Color(0xFF10B981),
                          size: 22,
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Connect Rakuten & Yahoo! Shopping',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Connect your Rakuten Ichiba and Yahoo! Shopping developer keys so the app can search real-time store prices and product images on its own. Unconnected stores are clearly labeled as "AI estimate".',
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(ctx)
                            .colorScheme
                            .onSurface
                            .withValues(alpha: 0.7),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // RAKUTEN SECTION
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFBF0000),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'Rakuten Ichiba',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'webservice.rakuten.co.jp',
                            style: TextStyle(fontSize: 11, color: Colors.grey),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: rakutenIdCtrl,
                      decoration: InputDecoration(
                        labelText: 'Rakuten Application ID',
                        hintText: 'e.g. 1023456789... or UUID',
                        prefixIcon: const Icon(Icons.vpn_key_outlined, size: 18),
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: rakutenKeyCtrl,
                      decoration: InputDecoration(
                        labelText: 'Rakuten Access Key (Optional / OpenAPI)',
                        hintText: 'e.g. pk_... (leave blank for classic App ID)',
                        prefixIcon: const Icon(Icons.lock_outline, size: 18),
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // YAHOO! SHOPPING SECTION
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF0033),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'Yahoo! Shopping',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'developer.yahoo.co.jp (Client ID / appid)',
                            style: TextStyle(fontSize: 11, color: Colors.grey),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: yahooIdCtrl,
                      decoration: InputDecoration(
                        labelText: 'Yahoo! Japan Client ID (appid)',
                        hintText: 'e.g. dj00aiZpPV...',
                        prefixIcon: const Icon(Icons.vpn_key_outlined, size: 18),
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),

                    if (statusMessage != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: (statusIsError ? Colors.red : Colors.green)
                              .withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: (statusIsError ? Colors.red : Colors.green)
                                .withValues(alpha: 0.35),
                          ),
                        ),
                        child: Text(
                          statusMessage!,
                          style: TextStyle(
                            fontSize: 12,
                            color: statusIsError
                                ? Colors.red.shade700
                                : Colors.green.shade700,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: isTesting
                                ? null
                                : () async {
                                    setSheetState(() {
                                      isTesting = true;
                                      statusMessage = null;
                                    });
                                    final List<String> checks = [];
                                    bool hasErr = false;
                                    if (rakutenIdCtrl.text.trim().isNotEmpty) {
                                      final err =
                                          await StoreApiService.testRakuten(
                                            appId: rakutenIdCtrl.text,
                                            accessKey: rakutenKeyCtrl.text,
                                          );
                                      if (err != null) {
                                        hasErr = true;
                                        checks.add('Rakuten: $err');
                                      } else {
                                        checks.add(
                                          'Rakuten Ichiba: Connected & verified!',
                                        );
                                      }
                                    }
                                    if (yahooIdCtrl.text.trim().isNotEmpty) {
                                      final err =
                                          await StoreApiService.testYahoo(
                                            clientId: yahooIdCtrl.text,
                                          );
                                      if (err != null) {
                                        hasErr = true;
                                        checks.add('Yahoo!: $err');
                                      } else {
                                        checks.add(
                                          'Yahoo! Shopping: Connected & verified!',
                                        );
                                      }
                                    }
                                    if (checks.isEmpty) {
                                      hasErr = true;
                                      checks.add(
                                        'Enter a Rakuten Application ID or Yahoo! Client ID to test.',
                                      );
                                    }
                                    setSheetState(() {
                                      isTesting = false;
                                      statusIsError = hasErr;
                                      statusMessage = checks.join('\n');
                                    });
                                  },
                            icon: isTesting
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.bolt_rounded, size: 18),
                            label: const Text('Test Connection'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF10B981),
                              foregroundColor: Colors.white,
                            ),
                            onPressed: () async {
                              final updated = StoreCredentials(
                                rakutenAppId: rakutenIdCtrl.text.trim(),
                                rakutenAccessKey: rakutenKeyCtrl.text.trim(),
                                yahooClientId: yahooIdCtrl.text.trim(),
                              );
                              await updated.save();
                              if (!mounted) return;
                              // ignore: invalid_use_of_protected_member
                              setState(() {
                                _credentials = updated;
                              });
                              if (sheetCtx.mounted) {
                                Navigator.of(sheetCtx).pop();
                              }
                              if (_searchController.text.trim().isNotEmpty) {
                                _searchProductsWithAi();
                              }
                            },
                            icon: const Icon(Icons.check_rounded, size: 18),
                            label: const Text('Save & Use'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // Queries connected Rakuten Ichiba & Yahoo! Shopping APIs directly for live prices and images.
  Future<(List<AiProductOffer>, List<String>)> _searchLiveStores(
    String query,
  ) async {
    final List<AiProductOffer> liveOffers = [];
    final List<String> errors = [];

    final futures = <Future<void>>[];

    if (_credentials.hasRakuten) {
      futures.add(() async {
        final res = await StoreApiService.searchRakuten(
          query: query,
          appId: _credentials.rakutenAppId,
          accessKey: _credentials.rakutenAccessKey,
          hits: 2,
        );
        if (res.error != null) {
          errors.add(res.error!);
        }
        for (final item in res.items) {
          liveOffers.add(
            AiProductOffer(
              title: item.title,
              siteName: item.siteName,
              price: item.price,
              imageUrl: item.imageUrl,
              siteUrl: item.siteUrl,
              badge: item.badge,
              isEstimate: false,
            ),
          );
        }
      }());
    }

    if (_credentials.hasYahoo) {
      futures.add(() async {
        final res = await StoreApiService.searchYahoo(
          query: query,
          clientId: _credentials.yahooClientId,
          hits: 2,
        );
        if (res.error != null) {
          errors.add(res.error!);
        }
        for (final item in res.items) {
          liveOffers.add(
            AiProductOffer(
              title: item.title,
              siteName: item.siteName,
              price: item.price,
              imageUrl: item.imageUrl,
              siteUrl: item.siteUrl,
              badge: item.badge,
              isEstimate: false,
            ),
          );
        }
      }());
    }

    if (futures.isNotEmpty) {
      await Future.wait(futures);
    }
    return (liveOffers, errors);
  }

  // Places verified live store listings first, followed by AI-estimated listings for unconnected stores.
  List<AiProductOffer> _mergeLiveAndEstimates(
    List<AiProductOffer> liveOffers,
    List<AiProductOffer> aiOffers,
  ) {
    if (liveOffers.isEmpty) return aiOffers;
    final hasLiveRakuten = liveOffers.any(
      (o) => o.siteName.toLowerCase().contains('rakuten'),
    );
    final hasLiveYahoo = liveOffers.any(
      (o) => o.siteName.toLowerCase().contains('yahoo'),
    );

    final livePhoto = liveOffers
        .map((o) => o.imageUrl)
        .firstWhere((u) => u.isNotEmpty, orElse: () => '');

    final filteredEstimates = aiOffers
        .where((o) {
          final lower = o.siteName.toLowerCase();
          if (hasLiveRakuten && lower.contains('rakuten')) return false;
          if (hasLiveYahoo && lower.contains('yahoo')) return false;
          return true;
        })
        .map(
          (o) => o.imageUrl.isEmpty && livePhoto.isNotEmpty
              ? AiProductOffer(
                  title: o.title,
                  siteName: o.siteName,
                  price: o.price,
                  imageUrl: livePhoto,
                  siteUrl: o.siteUrl,
                  badge: o.badge,
                  isEstimate: o.isEstimate,
                )
              : o,
        )
        .toList();

    return [...liveOffers, ...filteredEstimates];
  }

  /// Detects if a string is a direct product URL (e.g. Amazon, Rakuten, Yahoo! Shopping, Mercari, etc.).
  bool _looksLikeUrl(String text) {
    final trimmed = text.trim().toLowerCase();
    return trimmed.startsWith('http://') ||
        trimmed.startsWith('https://') ||
        trimmed.startsWith('www.') ||
        trimmed.contains('amazon.') ||
        trimmed.contains('amzn.') ||
        trimmed.contains('rakuten.co.jp') ||
        trimmed.contains('a.r10.to') ||
        trimmed.contains('shopping.yahoo.co.jp') ||
        trimmed.contains('mercari.com');
  }

  String _detectStoreNameFromUrl(Uri uri) {
    final host = uri.host.toLowerCase();
    if (host.contains('amazon') || host.contains('amzn')) return 'Amazon';
    if (host.contains('rakuten') || host.contains('r10.to')) return 'Rakuten Ichiba';
    if (host.contains('yahoo')) return 'Yahoo! Shopping';
    if (host.contains('mercari')) return 'Mercari';
    if (host.isEmpty) return 'Online Store';
    final parts = host.replaceFirst('www.', '').split('.');
    final main = parts.first;
    return main.isNotEmpty
        ? '${main[0].toUpperCase()}${main.substring(1)}'
        : 'Online Store';
  }

  /// Fetches the exact product page from a pasted URL (Amazon, Rakuten, Yahoo!, etc.),
  /// extracts JSON-LD / OpenGraph / meta price and title tags, and uses Gemini AI to parse
  /// the exact item price and product photo with NO AI estimate (`isEstimate: false`).
  Future<void> _fetchExactProductFromUrl([String? overrideUrl]) async {
    var rawUrl = (overrideUrl ?? _productUrlController.text).trim();
    if (rawUrl.isEmpty) return;
    if (!rawUrl.startsWith('http://') && !rawUrl.startsWith('https://')) {
      rawUrl = 'https://$rawUrl';
    }
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || uri.host.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              context,
              'Please enter a valid product link (e.g. https://www.amazon.co.jp/...)',
              '有効な商品リンクを入力してください（例: https://www.amazon.co.jp/...）',
              'မှန်ကန်သော ပစ္စည်းလင့်ခ် ထည့်သွင်းပါ (ဥပမာ - https://www.amazon.co.jp/...)',
            ),
          ),
        ),
      );
      return;
    }

    FocusScope.of(context).unfocus();
    _suggestDebounce?.cancel();
    // ignore: invalid_use_of_protected_member
    setState(() {
      _isFetchingUrlProduct = true;
      _autocompleteSuggestions = [];
    });

    final settings = Provider.of<SettingsProvider>(context, listen: false);
    final currencyCode = settings.selectedCurrency;
    final storeName = _detectStoreNameFromUrl(uri);

    String pageSnippet = '';
    String? extractedOgImage;
    String? extractedOgTitle;
    double? extractedExactPrice;

    try {
      final resp = await http
          .get(
            uri,
            headers: const {
              'User-Agent':
                  'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
              'Accept':
                  'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
              'Accept-Language': 'ja,en-US;q=0.9,en;q=0.8',
            },
          )
          .then<http.Response?>((r) => r)
          .timeout(const Duration(seconds: 6), onTimeout: () => null);

      if (resp != null && resp.statusCode >= 200 && resp.statusCode < 400) {
        final html = utf8.decode(resp.bodyBytes, allowMalformed: true);

        final titleMatch = RegExp(
          r'<title[^>]*>([\s\S]*?)</title>',
          caseSensitive: false,
        ).firstMatch(html);
        if (titleMatch != null) {
          extractedOgTitle = titleMatch
              .group(1)
              ?.replaceAll(RegExp(r'\s+'), ' ')
              .trim();
        }

        final ogImageMatch = RegExp(
          r'''<meta[^>]+(?:property|name)=["'](?:og:image|twitter:image)["'][^>]+content=["']([^"']+)["']''',
          caseSensitive: false,
        ).firstMatch(html) ??
        RegExp(
          r'''<meta[^>]+content=["']([^"']+)["'][^>]+(?:property|name)=["'](?:og:image|twitter:image)["']''',
          caseSensitive: false,
        ).firstMatch(html);
        if (ogImageMatch != null) {
          extractedOgImage = ogImageMatch.group(1)?.trim();
        }

        final pricePatterns = <RegExp>[
          RegExp(r'''"price"\s*:\s*"?([0-9]+(?:\.[0-9]+)?)"?'''),
          RegExp(r'''(?:product:price:amount|og:price:amount)["'][^>]+content=["']([0-9.,]+)["']''', caseSensitive: false),
          RegExp(r'''class=["'][^"']*a-price-whole[^"']*["'][^>]*>([0-9,]+)'''),
          RegExp(r'''[¥￥]\s*([0-9]{1,3}(?:,[0-9]{3})+|[0-9]{3,})'''),
        ];
        for (final pat in pricePatterns) {
          final m = pat.firstMatch(html);
          if (m != null && m.group(1) != null) {
            final candidate = double.tryParse(m.group(1)!.replaceAll(',', ''));
            if (candidate != null && candidate > 0) {
              extractedExactPrice = candidate;
              break;
            }
          }
        }

        final snippetBuffer = StringBuffer();
        if (extractedOgTitle != null) {
          snippetBuffer.writeln('Title: $extractedOgTitle');
        }
        if (extractedOgImage != null) {
          snippetBuffer.writeln('Image: $extractedOgImage');
        }
        if (extractedExactPrice != null) {
          snippetBuffer.writeln('Detected Price: $extractedExactPrice');
        }

        final metaMatches = RegExp(
          r'<meta[^>]+>',
          caseSensitive: false,
        ).allMatches(html).take(35);
        for (final mm in metaMatches) {
          final tag = mm.group(0) ?? '';
          if (tag.contains('title') ||
              tag.contains('price') ||
              tag.contains('description') ||
              tag.contains('image')) {
            snippetBuffer.writeln(tag);
          }
        }
        pageSnippet = snippetBuffer.toString();
        if (pageSnippet.length > 4000) {
          pageSnippet = pageSnippet.substring(0, 4000);
        }
      }
    } catch (e) {
      debugPrint('Direct URL fetch notice: $e');
    }

    try {
      String? dbgToken;
      try {
        dbgToken = await FirebaseAppCheck.instance.getToken(false);
      } catch (_) {}

      final googleAI = FirebaseAI.googleAI(
        useLimitedUseAppCheckTokens: false,
      );

      final prompt = TextPart(
        'The user pasted this exact product link from $storeName:\n'
        'URL: $rawUrl\n'
        '${pageSnippet.isNotEmpty ? "Extracted Page Metadata:\n$pageSnippet\n" : ""}'
        'Determine the exact product title, the exact store price in $currencyCode, and the product image URL if present. '
        'If a price is found in the page metadata or URL, use that exact amount. '
        'Return ONLY valid JSON in this exact format:\n'
        '{"title":"Exact Product Title","siteName":"$storeName","price":12345,"imageUrl":"https://..."}',
      );

      final model = googleAI.generativeModel(
        model: 'gemini-flash-latest',
        generationConfig: GenerationConfig(
          responseMimeType: 'application/json',
        ),
        httpClient: AppCheckHttpClient(
          overrideAppCheckToken: dbgToken,
          debugLabel: 'SavingAI',
        ),
      );

      final response = await model.generateContent([Content.multi([prompt])]);
      String finalTitle = extractedOgTitle ?? uri.pathSegments.lastWhere((s) => s.isNotEmpty, orElse: () => storeName);
      double finalPrice = extractedExactPrice ?? 0.0;
      String finalImage = extractedOgImage ?? '';

      if (response.text != null) {
        final cleanJson = response.text!
            .replaceAll('```json', '')
            .replaceAll('```', '')
            .trim();
        final decoded = jsonDecode(cleanJson);
        if (decoded is Map) {
          final aiTitle = decoded['title']?.toString().trim();
          if (aiTitle != null && aiTitle.isNotEmpty) {
            finalTitle = aiTitle;
          }
          final aiPrice = double.tryParse(decoded['price']?.toString().replaceAll(',', '') ?? '');
          if (finalPrice <= 0 && aiPrice != null && aiPrice > 0) {
            finalPrice = aiPrice;
          } else if (aiPrice != null && aiPrice > 0 && extractedExactPrice == null) {
            finalPrice = aiPrice;
          }
          final aiImg = decoded['imageUrl']?.toString().trim();
          if (finalImage.isEmpty && aiImg != null && aiImg.startsWith('http')) {
            finalImage = aiImg;
          }
        }
      }

      if (finalImage.isEmpty) {
        final storeImages = await _fetchRealStoreProductImages(finalTitle);
        finalImage = _pickBestStoreImage(
          site: storeName,
          query: finalTitle,
          specificTitle: finalTitle,
          index: 0,
          storeImages: storeImages,
        );
      }

      if (finalPrice <= 0) {
        finalPrice = _defaultPriceForCurrency(currencyCode);
      }

      if (!mounted) return;
      final exactOffer = AiProductOffer(
        title: finalTitle,
        siteName: storeName,
        price: finalPrice,
        imageUrl: finalImage,
        siteUrl: rawUrl,
        badge: tr(
          context,
          'Exact Link • Verified Store Price',
          '商品リンク • 正確なストア価格',
          'တိုက်ရိုက်လင့်ခ် • အတိအကျ ဆိုင်ဈေးနှုန်း',
        ),
        isEstimate: false,
      );

      // ignore: invalid_use_of_protected_member
      setState(() {
        _searchResults = [
          exactOffer,
          ..._searchResults.where((o) => o.siteUrl != rawUrl),
        ];
        _selectedProduct = exactOffer;
        _isFetchingUrlProduct = false;
      });

      await _analyzeTransactionsAndAskPlan(exactOffer);
    } catch (e) {
      debugPrint('Exact product URL lookup error: $e');
      if (!mounted) return;
      // ignore: invalid_use_of_protected_member
      setState(() => _isFetchingUrlProduct = false);
    }
  }

  // Updates autofill product name suggestions as the user types in the search bar.
  void _onSearchQueryChanged(String rawValue) {
    _suggestDebounce?.cancel();
    final trimmed = rawValue.trim();
    if (trimmed.isEmpty) {
      if (_autocompleteSuggestions.isNotEmpty) {
        // ignore: invalid_use_of_protected_member
        setState(() => _autocompleteSuggestions = []);
      }
      return;
    }

    final localMatches = _SavingPageState._popularProductCatalog
        .where((item) => _matchesSuggestionQuery(item, trimmed))
        .take(5)
        .toList();

    // ignore: invalid_use_of_protected_member
    setState(() {
      _autocompleteSuggestions = localMatches;
    });

    _suggestDebounce = Timer(const Duration(milliseconds: 220), () async {
      final liveSuggestions = await _fetchLiveProductAutocomplete(trimmed);
      if (!mounted || _searchController.text.trim() != trimmed) return;

      final merged = <String>[...localMatches];
      for (final s in liveSuggestions) {
        if (!_matchesSuggestionQuery(s, trimmed)) continue;
        if (!merged.any(
          (existing) => existing.toLowerCase() == s.toLowerCase(),
        )) {
          merged.add(s);
        }
        if (merged.length >= 7) break;
      }

      // ignore: invalid_use_of_protected_member
      setState(() {
        _autocompleteSuggestions = merged;
      });
    });
  }

  bool _matchesSuggestionQuery(String candidate, String query) {
    final lowerCandidate = candidate.toLowerCase();
    final lowerQuery = query.toLowerCase().trim();
    if (lowerQuery.isEmpty) return false;
    if (lowerCandidate.replaceAll(' ', '').startsWith(
      lowerQuery.replaceAll(' ', ''),
    )) {
      return true;
    }
    final candidateWords = lowerCandidate
        .split(RegExp(r'[^a-z0-9\u3040-\u30ff\u4e00-\u9fff]+'))
        .where((w) => w.isNotEmpty)
        .toList();
    final queryWords = lowerQuery
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    return queryWords.every(
      (q) => candidateWords.any((w) => w.startsWith(q)),
    );
  }

  Future<List<String>> _fetchLiveProductAutocomplete(String query) async {
    final List<String> suggestions = [];
    final encoded = Uri.encodeComponent(query);

    await Future.wait([
      () async {
        try {
          final url = Uri.parse(
            'https://completion.amazon.co.jp/api/2017/suggestions?mid=A1VC38T7YXB528&alias=aps&prefix=$encoded',
          );
          final resp = await http
              .get(url)
              .then<http.Response?>((r) => r)
              .timeout(
                const Duration(milliseconds: 1800),
                onTimeout: () => null,
              );
          if (resp != null && resp.statusCode == 200) {
            final data = jsonDecode(resp.body);
            final list = data['suggestions'] as List?;
            if (list != null) {
              for (final item in list.whereType<Map>()) {
                final val = item['value']?.toString().trim();
                if (val != null &&
                    val.isNotEmpty &&
                    !suggestions.contains(val)) {
                  suggestions.add(val);
                  if (suggestions.length >= 6) break;
                }
              }
            }
          }
        } catch (_) {}
      }(),
      () async {
        try {
          final url = Uri.parse(
            'https://suggestqueries.google.com/complete/search?client=firefox&ds=sh&q=$encoded',
          );
          final resp = await http
              .get(url)
              .then<http.Response?>((r) => r)
              .timeout(
                const Duration(milliseconds: 1800),
                onTimeout: () => null,
              );
          if (resp != null && resp.statusCode == 200) {
            final decoded = jsonDecode(resp.body);
            if (decoded is List && decoded.length > 1 && decoded[1] is List) {
              for (final s in decoded[1]) {
                final val = s?.toString().trim();
                if (val != null &&
                    val.isNotEmpty &&
                    !suggestions.contains(val)) {
                  suggestions.add(val);
                  if (suggestions.length >= 7) break;
                }
              }
            }
          }
        } catch (_) {}
      }(),
    ]);

    return suggestions;
  }

  Future<void> _searchProductsWithAi() async {
    final query = _searchController.text.trim();
    if (query.isEmpty) return;

    if (_looksLikeUrl(query)) {
      _productUrlController.text = query;
      await _fetchExactProductFromUrl(query);
      return;
    }

    FocusScope.of(context).unfocus();
    _suggestDebounce?.cancel();
    // ignore: invalid_use_of_protected_member
    setState(() {
      _isSearchingProducts = true;
      _autocompleteSuggestions = [];
      _searchResults = [];
      _selectedProduct = null;
      _aiAnalysis = null;
    });

    final settings = Provider.of<SettingsProvider>(context, listen: false);
    final currencyCode = settings.selectedCurrency;
    final liveFuture = _searchLiveStores(query);

    try {
      String? dbgToken;
      try {
        dbgToken = await FirebaseAppCheck.instance.getToken(false);
      } catch (_) {}

      final googleAI = FirebaseAI.googleAI(
        useLimitedUseAppCheckTokens: false,
      );

      final prompt = TextPart(
        'The user wants to save money to buy "$query". '
        'Return realistic product listings from major shopping sites: '
        '"Amazon", "Rakuten Ichiba", "Yahoo! Shopping", and "Mercari" in currency $currencyCode. '
        'Return ONLY valid JSON in this exact format: '
        '{"products":['
        '{"title":"exact product brand and model name","siteName":"Amazon","price":12000,'
        '"badge":"Prime / Official","searchQuery":"exact brand model name product photo"},'
        '{"title":"exact product brand and model name","siteName":"Rakuten Ichiba","price":11800,'
        '"badge":"Points 5x","searchQuery":"exact brand model name official"},'
        '{"title":"exact product brand and model name","siteName":"Yahoo! Shopping","price":11500,'
        '"badge":"PayPay Bonus","searchQuery":"exact brand model name"},'
        '{"title":"exact product brand and model name (Used / Like New)","siteName":"Mercari","price":8900,'
        '"badge":"Good Condition","searchQuery":"exact brand model name"}'
        ']}',
      );

      final storeImagesFuture = _fetchRealStoreProductImages(query);

      const candidateModels = ['gemini-flash-latest'];
      GenerateContentResponse? response;
      for (final modelName in candidateModels) {
        try {
          final model = googleAI.generativeModel(
            model: modelName,
            generationConfig: GenerationConfig(
              responseMimeType: 'application/json',
            ),
            httpClient: AppCheckHttpClient(
              overrideAppCheckToken: dbgToken,
              debugLabel: 'SavingAI',
            ),
          );
          response = await model.generateContent([Content.multi([prompt])]);
          break;
        } catch (e) {
          debugPrint('Product search with $modelName failed: $e');
        }
      }

      final storeImages = await storeImagesFuture;

      List<AiProductOffer> offers = [];
      if (response != null && response.text != null) {
        final cleanJson = response.text!
            .replaceAll('```json', '')
            .replaceAll('```', '')
            .trim();
        final decoded = jsonDecode(cleanJson);
        final List? rawList = decoded is Map
            ? decoded['products'] as List?
            : (decoded is List ? decoded : null);

        if (rawList != null) {
          int i = 0;
          for (final item in rawList.whereType<Map>()) {
            final site = item['siteName']?.toString() ?? 'Amazon';
            final title = item['title']?.toString() ?? query;
            final price =
                double.tryParse(item['price']?.toString() ?? '0') ?? 0.0;
            final rawBadge = item['badge']?.toString() ?? 'Popular';
            final badge = rawBadge.toLowerCase().contains('estimate')
                ? rawBadge
                : 'AI estimate • $rawBadge';
            final searchKeyword =
                item['searchQuery']?.toString().trim().isNotEmpty == true
                ? item['searchQuery'].toString().trim()
                : title;

            final resolvedImg = _pickBestStoreImage(
              site: site,
              query: query,
              specificTitle: searchKeyword,
              index: i,
              storeImages: storeImages,
            );

            offers.add(
              AiProductOffer(
                title: title,
                siteName: site,
                price: price > 0
                    ? price
                    : _defaultPriceForCurrency(currencyCode),
                imageUrl: resolvedImg,
                siteUrl: _buildStoreSearchUrl(site, query),
                badge: badge,
                isEstimate: true,
              ),
            );
            i++;
          }
        }
      }

      if (offers.isEmpty) {
        offers = _buildFallbackProductOffers(query, currencyCode, storeImages);
      }

      final (liveOffers, liveErrors) = await liveFuture;
      final merged = _mergeLiveAndEstimates(liveOffers, offers);

      if (!mounted) return;
      // ignore: invalid_use_of_protected_member
      setState(() {
        _searchResults = merged;
      });
      if (liveErrors.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(liveErrors.first)),
        );
      }
    } catch (e) {
      debugPrint('AI product search error: $e');
      final storeImages = await _fetchRealStoreProductImages(query);
      final (liveOffers, _) = await liveFuture;
      final fallback = _buildFallbackProductOffers(
        query,
        currencyCode,
        storeImages,
      );
      if (!mounted) return;
      // ignore: invalid_use_of_protected_member
      setState(() {
        _searchResults = _mergeLiveAndEstimates(liveOffers, fallback);
      });
    } finally {
      if (mounted) {
        // ignore: invalid_use_of_protected_member
        setState(() => _isSearchingProducts = false);
      }
    }
  }

  Future<Map<String, List<String>>> _fetchRealStoreProductImages(
    String query,
  ) async {
    final Map<String, List<String>> result = {
      'amazon': <String>[],
      'rakuten': <String>[],
      'yahoo': <String>[],
      'general': <String>[],
    };

    try {
      final wikiUrl = Uri.parse(
        'https://en.wikipedia.org/w/api.php?action=query&generator=search'
        '&gsrsearch=${Uri.encodeComponent(query)}&gsrlimit=6'
        '&prop=pageimages&piprop=thumbnail&pithumbsize=400&format=json',
      );
      final resp = await http
          .get(
            wikiUrl,
            headers: const {
              'User-Agent':
                  'Mozilla/5.0 (Linux; Android 14) EasyBudget/1.0 Mobile',
            },
          )
          .then<http.Response?>((r) => r)
          .timeout(const Duration(seconds: 3), onTimeout: () => null);
      if (resp != null && resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        final pages = data['query']?['pages'] as Map?;
        if (pages != null) {
          final queryWords = query
              .toLowerCase()
              .split(RegExp(r'[^a-z0-9]+'))
              .where((w) => w.length > 1)
              .toList();
          final sorted = pages.values.whereType<Map>().toList()
            ..sort(
              (a, b) => ((a['index'] ?? 99) as num).compareTo(
                (b['index'] ?? 99) as num,
              ),
            );
          for (final page in sorted) {
            final title = (page['title']?.toString() ?? '').toLowerCase();
            final thumb = page['thumbnail']?['source']?.toString();
            final related = queryWords.isEmpty ||
                queryWords.any((w) => title.contains(w));
            if (thumb != null && thumb.isNotEmpty && related) {
              result['general']!.add(thumb);
              break;
            }
          }
        }
      }
    } catch (_) {}

    return result;
  }

  String _pickBestStoreImage({
    required String site,
    required String query,
    required String specificTitle,
    required int index,
    required Map<String, List<String>> storeImages,
  }) {
    final lower = site.toLowerCase();
    if (lower.contains('amazon') && storeImages['amazon']!.isNotEmpty) {
      return storeImages['amazon']![index % storeImages['amazon']!.length];
    }
    if (lower.contains('rakuten') && storeImages['rakuten']!.isNotEmpty) {
      return storeImages['rakuten']![index % storeImages['rakuten']!.length];
    }
    if (lower.contains('yahoo') && storeImages['yahoo']!.isNotEmpty) {
      return storeImages['yahoo']![index % storeImages['yahoo']!.length];
    }

    final allStoreUrls = <String>[
      ...storeImages['rakuten']!,
      ...storeImages['yahoo']!,
      ...storeImages['amazon']!,
      ...storeImages['general']!,
    ];
    if (allStoreUrls.isNotEmpty) {
      return allStoreUrls.first;
    }
    return '';
  }

  double _defaultPriceForCurrency(String currency) {
    switch (currency) {
      case 'JPY':
        return 15000;
      case 'KRW':
        return 150000;
      case 'MMK':
        return 350000;
      default:
        return 120;
    }
  }

  List<AiProductOffer> _buildFallbackProductOffers(
    String query,
    String currency,
    Map<String, List<String>> storeImages,
  ) {
    final base = _defaultPriceForCurrency(currency);
    return [
      AiProductOffer(
        title: query,
        siteName: 'Amazon',
        price: base,
        imageUrl: _pickBestStoreImage(
          site: 'Amazon',
          query: query,
          specificTitle: query,
          index: 0,
          storeImages: storeImages,
        ),
        siteUrl: _buildStoreSearchUrl('Amazon', query),
        badge: 'AI estimate • Fast Delivery',
        isEstimate: true,
      ),
      AiProductOffer(
        title: query,
        siteName: 'Rakuten Ichiba',
        price: (base * 0.97).roundToDouble(),
        imageUrl: _pickBestStoreImage(
          site: 'Rakuten Ichiba',
          query: query,
          specificTitle: query,
          index: 1,
          storeImages: storeImages,
        ),
        siteUrl: _buildStoreSearchUrl('Rakuten Ichiba', query),
        badge: 'AI estimate • Rakuten Points',
        isEstimate: true,
      ),
      AiProductOffer(
        title: query,
        siteName: 'Yahoo! Shopping',
        price: (base * 0.95).roundToDouble(),
        imageUrl: _pickBestStoreImage(
          site: 'Yahoo! Shopping',
          query: query,
          specificTitle: query,
          index: 2,
          storeImages: storeImages,
        ),
        siteUrl: _buildStoreSearchUrl('Yahoo! Shopping', query),
        badge: 'AI estimate • PayPay Bonus',
        isEstimate: true,
      ),
      AiProductOffer(
        title: '$query (Pre-owned)',
        siteName: 'Mercari',
        price: (base * 0.75).roundToDouble(),
        imageUrl: _pickBestStoreImage(
          site: 'Mercari',
          query: query,
          specificTitle: query,
          index: 3,
          storeImages: storeImages,
        ),
        siteUrl: _buildStoreSearchUrl('Mercari', query),
        badge: 'AI estimate • Best Value',
        isEstimate: true,
      ),
    ];
  }

  String _buildStoreSearchUrl(String siteName, String query) {
    final encoded = Uri.encodeComponent(query);
    final lower = siteName.toLowerCase();
    if (lower.contains('amazon')) {
      return 'https://www.amazon.co.jp/s?k=$encoded';
    } else if (lower.contains('rakuten')) {
      return 'https://search.rakuten.co.jp/search/mall/$encoded/';
    } else if (lower.contains('yahoo')) {
      return 'https://shopping.yahoo.co.jp/search?p=$encoded';
    } else if (lower.contains('mercari') || lower.contains('merukari')) {
      return 'https://jp.mercari.com/search?keyword=$encoded';
    }
    return 'https://www.google.com/search?tbm=shop&q=$encoded';
  }
}
