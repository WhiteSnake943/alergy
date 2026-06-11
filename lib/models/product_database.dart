class ProductModel {
  final String barcode;
  final String name;
  final String ingredients;

  ProductModel({
    required this.barcode,
    required this.name,
    required this.ingredients,
  });
}

class ProductDatabase {
  // Имитация базы данных штрихкодов продуктов
  static final Map<String, ProductModel> _products = {
    '4601234567890': ProductModel(
      barcode: '4601234567890',
      name: 'Шоколад Алёнка',
      ingredients: 'сахар, сухое цельное молоко, масло какао, какао тертое, эмульгатор соевый лецитин, е322',
    ),
    '5000159461122': ProductModel(
      barcode: '5000159461122',
      name: 'Coca-Cola 0.5L',
      ingredients: 'очищенная вода, сахар, краситель сахарный колер IV, ортофосфорная кислота, кофеин',
    ),
  };

  static ProductModel? findByBarcode(String barcode) {
    return _products[barcode];
  }
}