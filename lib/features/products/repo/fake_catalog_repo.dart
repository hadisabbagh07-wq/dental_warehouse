import 'package:dental_warehouse/core/data/models/category_tree_model.dart';
import 'package:dental_warehouse/core/data/models/money_pair.dart';
import 'package:dental_warehouse/core/data/models/product_image_model.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/data/models/product_search_item_model.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/logic/business/recognition/recognition_texts.dart';
import 'package:dental_warehouse/core/logic/business/validation/units_draft.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/photo/photo_picker.dart';
import 'package:dental_warehouse/features/products/data/models/product_hits_model.dart';
import 'package:dental_warehouse/features/products/data/models/products_page_model.dart';
import 'package:dental_warehouse/features/products/data/models/unit_model.dart';
import 'package:dental_warehouse/features/products/data/requests/create_product_request.dart';
import 'package:dental_warehouse/features/products/data/requests/products_query_request.dart';
import 'package:dental_warehouse/features/products/repo/catalog_reader.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:dental_warehouse/features/products/repo/product_editor.dart';
import 'package:dental_warehouse/features/products/repo/product_photos_repo.dart';
import 'package:dental_warehouse/features/products/repo/products_search.dart';
import 'package:dental_warehouse/features/products/repo/products_writer.dart';
import 'package:dental_warehouse/features/products/repo/units_reader.dart';

/// In-memory Laravel catalog with the same contract as `CatalogRepoImpl`
/// and `ProductsWriterImpl` (shared contract tests): same search rules,
/// same error codes, inactive products hidden.
final class FakeCatalogRepo
    implements
        CatalogReader,
        ProductsWriter,
        ProductPhotosRepo,
        ProductEditor,
        UnitsReader {
  new({
    List<ProductModel>? seed,
    List<CategoryTreeModel>? categories,
    this.latency = const Duration(milliseconds: 400),
    this._cachedIds,
    this._canAddProducts,
  }) : _products = [...(seed ?? fakeCatalog)],
       _categories = categories ?? fakeCategoryTree;

  /// Whether the signed-in user may add products, as Laravel knows from
  /// the token. Null: yes (tests that only read).
  final bool Function()? _canAddProducts;

  final List<ProductModel> _products;
  final List<CategoryTreeModel> _categories;
  final Duration latency;

  /// The products this device has cached, which [search] shows in full
  /// like `CatalogRepoImpl`. Null: all of them (a device that has opened
  /// the catalog). Products served by [products], [product] and [byCode]
  /// join it.
  final Set<int>? _cachedIds;

  bool _isCached(int id) => _cachedIds?.contains(id) ?? true;

  /// When true every call fails with an [ApiErrorType.network] error.
  bool offline = false;

  Future<ApiError?> _call() async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    return offline ? const ApiError(ApiErrorType.network) : null;
  }

  static ApiResult<ProductModel> _found(ProductModel? p) =>
      p != null && p.isActive
      ? Success(p)
      : const Failure(CatalogReader.notFoundError);

  @override
  Future<ApiResult<ProductsPageModel>> products(
    ProductsQueryRequest query,
  ) async {
    if (await _call() case final failure?) return Failure(failure);
    final page = searchProducts(_products, query);
    _cachedIds?.addAll(page.items.map((p) => p.id));
    return Success(page);
  }

  @override
  Future<ApiResult<ProductHitsModel>> search(
    String text, {
    int limit = 20,
    PriceTier tier = PriceTier.first,
  }) async {
    if (text.trim().isEmpty) return const Success(ProductHitsModel([]));
    if (await _call() case final failure?) return Failure(failure);
    final matches = hitsFromCatalog(_products, text.trim(), limit);
    return Success(
      ProductHitsModel([
        for (final hit in matches.hits)
          if (hit case KnownProductHit(:final product)
              when !_isCached(product.id))
            SearchOnlyHit(searchItemOf(product, tier))
          else
            hit,
      ]),
    );
  }

  /// What `GET /products/search` sends for [p]: the price of [tier]
  /// (default first) and the main category key.
  static ProductSearchItemModel searchItemOf(
    ProductModel p, [
    PriceTier tier = PriceTier.first,
  ]) => ProductSearchItemModel(
    id: p.id,
    name: p.name,
    productCode: p.productCode,
    manufacturer: p.manufacturer,
    barcode: p.barcode,
    imageUrl: p.imageUrl,
    categoryKey: p.categoryKey,
    price: SearchPriceModel(
      tier: tier,
      tierLabel: switch (tier) {
        PriceTier.first => 'السعر الأول',
        PriceTier.second => 'السعر الثاني',
      },
      usd: p.prices.of(tier).usd,
      syp: p.prices.of(tier).syp,
    ),
    priceCurrency: p.priceCurrency,
    priceMissing: p.missingPrices.contains(tier),
    minPrice: p.minPrices.of(tier),
    stockQuantity: p.stockQuantity,
    isLowStock: p.isLowStock,
    isActive: p.isActive,
    units: p.units,
    stockBreakdown: p.stockBreakdown,
    firstPriceLabel: p.firstPriceLabel,
    secondPriceLabel: p.secondPriceLabel,
  );

  @override
  Future<ApiResult<ProductModel>> product(int id) async {
    if (await _call() case final failure?) return Failure(failure);
    return _seen(_found(_products.where((p) => p.id == id).firstOrNull));
  }

  @override
  Future<ApiResult<ProductModel>> byCode(String code) async {
    if (code.trim().isEmpty) return const Failure(CatalogReader.misreadError);
    if (await _call() case final failure?) return Failure(failure);
    return _seen(_found(productWithCode(_products, code)));
  }

  ApiResult<ProductModel> _seen(ApiResult<ProductModel> result) {
    if (result case Success(:final data)) _cachedIds?.add(data.id);
    return result;
  }

  @override
  Future<ApiResult<List<CategoryTreeModel>>> categories() async {
    if (await _call() case final failure?) return Failure(failure);
    return Success(_categories);
  }

  @override
  Future<ApiResult<ProductModel?>> barcodeOwner(String barcode) async {
    if (await _call() case final failure?) return Failure(failure);
    return Success(productWithCode(_products, barcode));
  }

  /// Like Laravel: `403` for a worker, `422` on a used product code or
  /// barcode or an unknown category. Prices sent in one currency are
  /// converted at [fakeUsdToSyp] (SYP to the nearest 10); the cost is
  /// dropped. The new product goes to the end of the catalog.
  @override
  Future<ApiResult<ProductModel>> create(CreateProductRequest request) async {
    if (await _call() case final failure?) return Failure(failure);
    if (_forbidden() case final failure?) return Failure(failure);
    final category = _category(request.categoryId);
    final code = request.productCode?.trim();
    final barcode = request.barcode?.trim();
    final errors = <String, List<String>>{
      if (category == null) 'category_id': ['التصنيف المختار غير موجود.'],
      if (code != null &&
          code.isNotEmpty &&
          _products.any((p) => p.productCode == code))
        'product_code': ['رمز المنتج مستخدم من قبل.'],
      if (barcode != null &&
          barcode.isNotEmpty &&
          _products.any((p) => p.barcode == barcode))
        'barcode': ['الباركود مستخدم من قبل.'],
      ..._unitErrors(request.units),
      ..._textErrors(request.recognitionTexts),
    };
    if (errors.isNotEmpty || category == null) {
      return Failure(
        ApiError(
          ApiErrorType.validation,
          statusCode: 422,
          code: ApiCodes.validationFailed,
          message: errors.values.first.first,
          fieldErrors: errors,
        ),
      );
    }
    final id = _products.fold(0, (m, p) => p.id > m ? p.id : m) + 1;
    final stock = request.initialStock ?? 0;
    // Every photo is kept, in the order sent.
    final images = _numbered([
      for (final photo in request.images) _image(photo),
    ]);
    final alert = request.minStockAlert ?? 0;
    final fresh = ProductModel(
      id: id,
      name: request.name.trim(),
      productCode: code == null || code.isEmpty
          ? 'P-${'$id'.padLeft(5, '0')}'
          : code,
      manufacturer: request.manufacturer,
      barcode: barcode == null || barcode.isEmpty ? null : barcode,
      description: request.description,
      imageUrl: images.firstOrNull?.url,
      images: images,
      category: category,
      categoryKey: category.mainKey,
      priceCurrency: request.firstPrice.currency,
      prices: ProductPricesModel(
        first: _pair(request.firstPrice),
        second: _pair(request.secondPrice),
      ),
      stockQuantity: stock,
      minStockAlert: alert,
      isLowStock: stock > 0 && stock <= alert,
      createdAt: DateTime.now().toUtc(),
      recognitionTexts: request.recognitionTexts,
    );
    final product = _withUnits(fresh, request.units);
    _products.add(product);
    _cachedIds?.add(id);
    return Success(product);
  }

  /// What Laravel answers a worker who changes the catalog.
  ApiError? _forbidden() => _canAddProducts?.call() ?? true
      ? null
      : const ApiError(
          ApiErrorType.permission,
          statusCode: 403,
          code: ApiCodes.forbidden,
          message: 'هذا الإجراء غير مسموح لصلاحيتك.',
        );

  int _imageId = 1000;

  ProductImageModel _image(PickedPhoto photo) => ProductImageModel(
    id: ++_imageId,
    url: UriData.fromBytes(photo.bytes, mimeType: 'image/jpeg').toString(),
  );

  /// [images] numbered in this order, the first as the main one.
  static List<ProductImageModel> _numbered(List<ProductImageModel> images) => [
    for (final (i, image) in images.indexed)
      ProductImageModel(
        id: image.id,
        url: image.url,
        sortOrder: i,
        isPrimary: i == 0,
      ),
  ];

  /// Changes the photos of [productId] like Laravel: `403` for a worker,
  /// `404` for an unknown product, `422` when [change] answers a message.
  Future<ApiResult<ProductModel>> _changePhotos(
    int productId,
    (List<ProductImageModel>, String?) Function(List<ProductImageModel> now)
    change,
  ) async {
    if (await _call() case final failure?) return Failure(failure);
    if (_forbidden() case final failure?) return Failure(failure);
    final index = _products.indexWhere((p) => p.id == productId);
    if (index < 0) return const Failure(CatalogReader.notFoundError);
    final (next, refused) = change(_products[index].orderedImages);
    if (refused != null) {
      return Failure(
        ApiError(
          ApiErrorType.validation,
          statusCode: 422,
          code: ApiCodes.validationFailed,
          message: refused,
        ),
      );
    }
    final product = _withImages(_products[index], _numbered(next));
    _products[index] = product;
    return Success(product);
  }

  static ProductModel _withImages(
    ProductModel p,
    List<ProductImageModel> images,
  ) => _with(p, {
    'image_url': images.firstOrNull?.url,
    'images': [for (final image in images) image.toJson()],
  });

  /// [p] with some of its JSON [fields] replaced.
  static ProductModel _with(ProductModel p, Map<String, Object?> fields) =>
      ProductModel.fromJson({...p.toJson(), ...fields});

  @override
  Future<ApiResult<ProductModel>> latest(int productId) async {
    if (await _call() case final failure?) return Failure(failure);
    final product = _products.where((p) => p.id == productId).firstOrNull;
    return product == null
        ? const Failure(CatalogReader.notFoundError)
        : Success(product);
  }

  /// Like Laravel: `403` for a worker, `422` when any product or unit
  /// already uses the barcode.
  @override
  Future<ApiResult<ProductModel>> setBarcode(
    int productId,
    String? barcode, {
    int? unitId,
  }) async {
    if (await _call() case final failure?) return Failure(failure);
    if (_forbidden() case final failure?) return Failure(failure);
    final index = _products.indexWhere((p) => p.id == productId);
    if (index < 0) return const Failure(CatalogReader.notFoundError);
    final product = _products[index];
    if (unitId != null && !product.units.any((u) => u.unitId == unitId)) {
      return const Failure(CatalogReader.notFoundError);
    }
    if (barcode != null &&
        _products.any(
          (p) =>
              p.barcode == barcode || p.units.any((u) => u.barcode == barcode),
        )) {
      return _invalid({
        'barcode': ['الباركود مستخدم من قبل.'],
      });
    }
    // The base unit's barcode is the product's own.
    bool changes(ProductUnitModel u) =>
        unitId == null ? u.isBase : u.unitId == unitId;
    return Success(
      _products[index] = _with(product, {
        if (unitId == null) 'barcode': barcode,
        'units': [
          for (final unit in product.units)
            {...unit.toJson(), if (changes(unit)) 'barcode': barcode},
        ],
      }),
    );
  }

  @override
  Future<ApiResult<List<UnitModel>>> units() async {
    if (await _call() case final failure?) return Failure(failure);
    return Success([
      for (final unit in fakeUnits)
        if (unit.isActive) unit,
    ]);
  }

  /// Like Laravel: the whole list, unique barcodes, and the base unit
  /// locked while there is stock.
  @override
  Future<ApiResult<ProductModel>> setUnits(
    int productId,
    List<UnitDefinition> units,
  ) async {
    if (await _call() case final failure?) return Failure(failure);
    if (_forbidden() case final failure?) return Failure(failure);
    final index = _products.indexWhere((p) => p.id == productId);
    if (index < 0) return const Failure(CatalogReader.notFoundError);
    final product = _products[index];
    final base = product.baseUnit?.unitId;
    if (base != null &&
        product.stockQuantity != 0 &&
        units.isNotEmpty &&
        units.first.unitId != base) {
      const message =
          'لا يمكن تغيير الوحدة الأساسية والمخزون ليس صفراً. '
          'صفّر المخزون أولاً.';
      return const Failure(
        ApiError(
          ApiErrorType.validation,
          statusCode: 422,
          code: ApiCodes.baseUnitLocked,
          message: message,
          fieldErrors: {
            'units': [message],
          },
        ),
      );
    }
    final errors = _unitErrors(units, productId: productId);
    if (errors.isNotEmpty) return _invalid(errors);
    return Success(_products[index] = _withUnits(product, units));
  }

  Map<String, List<String>> _unitErrors(
    List<UnitDefinition> units, {
    int? productId,
  }) => {
    for (final (i, unit) in units.indexed)
      if (unit.barcode case final code?
          when _products.any(
            (p) =>
                p.barcode == code ||
                p.id != productId && p.units.any((u) => u.barcode == code),
          ))
        'units.$i.barcode': ['الباركود مستخدم من قبل.'],
  };

  /// Like Laravel: the whole list, at most [RecognitionTexts.max].
  @override
  Future<ApiResult<ProductModel>> setRecognitionTexts(
    int productId,
    List<String> texts,
  ) async {
    if (await _call() case final failure?) return Failure(failure);
    if (_forbidden() case final failure?) return Failure(failure);
    final index = _products.indexWhere((p) => p.id == productId);
    if (index < 0) return const Failure(CatalogReader.notFoundError);
    final errors = _textErrors(texts);
    if (errors.isNotEmpty) return _invalid(errors);
    final saved = _products[index] = _with(_products[index], {
      RecognitionTexts.field: texts,
    });
    return Success(_warned(saved));
  }

  static Map<String, List<String>> _textErrors(List<String> texts) => {
    if (texts.length > RecognitionTexts.max)
      RecognitionTexts.field: [
        'يمكن إضافة ${RecognitionTexts.max} نصوص كحد أقصى.',
      ],
    for (final (i, text) in texts.indexed)
      if (text.length < 2 || text.length > RecognitionTexts.maxLength)
        '${RecognitionTexts.field}.$i': [
          'يجب أن يكون النص من 2 إلى ${RecognitionTexts.maxLength} حرف.',
        ],
  };

  /// [p] as answered to the change: a text another product has too is
  /// saved with a warning.
  ProductModel _warned(ProductModel p) {
    final warnings = [
      for (final text in p.recognitionTexts)
        for (final other in _products)
          if (other.id != p.id &&
              RecognitionTexts.merge(other.recognitionTexts, [text]).length ==
                  other.recognitionTexts.length)
            'النص «$text» موجود أيضاً على المنتج «${other.name}».',
    ];
    return warnings.isEmpty ? p : _with(p, {'warnings': warnings});
  }

  int _unitId = 9000;

  ProductModel _withUnits(ProductModel p, List<UnitDefinition> units) {
    const unset = MoneyPair(
      usd: MoneyValue(0, Currency.usd),
      syp: MoneyValue(0, Currency.syp),
    );
    ProductUnitModel unitOf(UnitDefinition unit) {
      final kept = p.units.where((u) => u.unitId == unit.unitId).firstOrNull;
      return ProductUnitModel(
        id: kept?.id ?? ++_unitId,
        unitId: unit.unitId,
        name: fakeUnits.firstWhere((u) => u.id == unit.unitId).name,
        factor: unit.factor,
        isBase: unit.isBase,
        barcode: unit.isBase ? p.barcode : unit.barcode,
        prices: unit.isBase
            ? p.prices
            : ProductPricesModel(
                first: unit.firstPrice == null
                    ? unset
                    : _pair(unit.firstPrice!),
                second: unit.secondPrice == null
                    ? unset
                    : _pair(unit.secondPrice!),
              ),
        missingPrices: unit.isBase
            ? p.missingPrices
            : {
                if (unit.firstPrice == null) PriceTier.first,
                if (unit.secondPrice == null) PriceTier.second,
              },
        minPrices: unit.isBase ? p.minPrices : const MinPricesModel(),
      );
    }

    return withStock(
      _with(p, {
        'units': [for (final unit in units) unitOf(unit).toJson()],
      }),
      p.stockQuantity,
    );
  }

  /// Every stock change made, in order.
  final List<({int productId, int quantity, String note})> stockMovements = [];

  @override
  Future<ApiResult<int>> adjustStock(
    int productId, {
    required int difference,
    required String note,
  }) async {
    if (await _call() case final failure?) return Failure(failure);
    if (_forbidden() case final failure?) return Failure(failure);
    final index = _products.indexWhere((p) => p.id == productId);
    if (index < 0) return const Failure(CatalogReader.notFoundError);
    final product = _products[index];
    final stock = product.stockQuantity + difference;
    if (difference == 0 || stock < 0) {
      return _invalid({
        'quantity': ['الكمية غير صحيحة.'],
      });
    }
    _products[index] = withStock(product, stock);
    stockMovements.add((
      productId: productId,
      quantity: difference,
      note: note,
    ));
    return Success(stock);
  }

  /// [p] with [stock] base units, split over its units like the server does.
  static ProductModel withStock(ProductModel p, int stock) {
    var left = stock;
    final parts = <StockPartModel>[];
    for (final unit in [
      ...p.units,
    ]..sort((a, b) => b.factor.compareTo(a.factor))) {
      final qty = left ~/ unit.factor;
      left -= qty * unit.factor;
      if (qty > 0) parts.add(StockPartModel(name: unit.name, qty: qty));
    }
    return _with(p, {
      'stock_quantity': stock,
      'is_low_stock': stock > 0 && stock <= p.minStockAlert,
      'stock_breakdown': [for (final part in parts) part.toJson()],
    });
  }

  static Failure<T> _invalid<T>(Map<String, List<String>> errors) => Failure(
    ApiError(
      ApiErrorType.validation,
      statusCode: 422,
      code: ApiCodes.validationFailed,
      message: errors.values.first.first,
      fieldErrors: errors,
    ),
  );

  @override
  Future<ApiResult<ProductModel>> add(
    int productId,
    List<PickedPhoto> photos,
  ) => _changePhotos(productId, (now) {
    final all = [...now, for (final photo in photos) _image(photo)];
    return all.length > ProductImageModel.maxPerProduct
        ? (now, 'يمكن إضافة 6 صور كحد أقصى.')
        : (all, null);
  });

  @override
  Future<ApiResult<ProductModel>> arrange(int productId, List<int> imageIds) =>
      _changePhotos(productId, (now) {
        final byId = {for (final image in now) image.id: image};
        final next = [for (final id in imageIds) ?byId[id]];
        return next.toSet().length != now.length ||
                imageIds.length != now.length
            ? (now, 'يجب إرسال أرقام كل صور المنتج بالترتيب الجديد.')
            : (next, null);
      });

  @override
  Future<ApiResult<ProductModel>> delete(int productId, int imageId) =>
      _changePhotos(
        productId,
        (now) => (
          [
            for (final image in now)
              if (image.id != imageId) image,
          ],
          null,
        ),
      );

  /// The category [id] with its main category as `parent`, as products
  /// carry it.
  CategoryModel? _category(int id) {
    for (final main in _categories) {
      final parent = CategoryModel(id: main.id, name: main.name, key: main.key);
      if (main.id == id) return parent;
      for (final sub in main.subcategories) {
        if (sub.id == id) {
          return CategoryModel(id: sub.id, name: sub.name, parent: parent);
        }
      }
    }
    return null;
  }

  /// Fake maths (dev/test only): one amount in both currencies.
  static MoneyPair _pair(MoneyValue value) {
    switch (value.currency) {
      case Currency.usd:
        return MoneyPair(
          usd: value,
          syp: MoneyValue(fakeSypUnits(value.units), Currency.syp),
        );
      case Currency.syp:
        // USD to the cent: units / rate / 100.
        const perCent = fakeUsdToSyp * 100;
        final cents = (value.units + perCent ~/ 2) ~/ perCent;
        return MoneyPair(
          usd: MoneyValue(cents * (MoneyValue.scale ~/ 100), Currency.usd),
          syp: value,
        );
    }
  }

  @override
  Future<List<String>> manufacturers() async => manufacturersOf([
    for (final p in _products)
      if (p.isActive) p,
  ]);
}
