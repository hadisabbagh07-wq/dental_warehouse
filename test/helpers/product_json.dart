/// A `Product` as the server sends it (docs/api_contract.md), fresh and
/// mutable so a test can break one field.
Map<String, Object?> productJson(int id, {bool active = true}) => {
  'id': id,
  'name': 'منتج $id',
  'product_code': 'P-$id',
  'category': <String, Object?>{'id': 1, 'key': 'human', 'name': 'بشري'},
  'prices': <String, Object?>{
    'first': <String, Object?>{'usd': 1.75, 'syp': 230},
    'second': <String, Object?>{'usd': 1.4, 'syp': 190},
  },
  'stock_quantity': 5,
  'is_active': active,
};

/// The envelope of one page of `GET /products`.
Map<String, Object?> productsPageJson(
  List<Map<String, Object?>> items, {
  int page = 1,
  int lastPage = 1,
}) => {
  'success': true,
  'code': 200,
  'message': 'ok',
  'data': {
    'items': items,
    'pagination': {
      'current_page': page,
      'last_page': lastPage,
      'per_page': 15,
      'total': items.length,
    },
  },
};
