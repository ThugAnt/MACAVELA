import '../core/money.dart';
import '../models/business.dart';
import '../models/guide_balance.dart';
import '../models/guide_transaction.dart';
import '../models/product.dart';

/// Administrator test rejimi üçün nümunə məlumatlar.
///
/// Yalnız admin123 / admin456 ilə daxil olduqda istifadə olunur.
/// Real bələdçi girişi həmişə serverdən oxuyur; bu məlumatlar heç bir
/// serverə göndərilmir və real hesab sayılmır.
class AdminDemoData {
  // Məhsul şəkilləri (Wikimedia Commons, açıq lisenziya).
  static const String _lokum1 =
      'https://upload.wikimedia.org/wikipedia/commons/thumb/d/d3/Lokum_%28Turkish_Delight%29.jpg/960px-Lokum_%28Turkish_Delight%29.jpg';
  static const String _lokum2 =
      'https://upload.wikimedia.org/wikipedia/commons/thumb/d/d9/Lokum_and_k%C3%B6me.jpg/960px-Lokum_and_k%C3%B6me.jpg';
  static const String _lokum3 =
      'https://upload.wikimedia.org/wikipedia/commons/thumb/6/65/Turkish_Delight_lokum.jpg/960px-Turkish_Delight_lokum.jpg';
  static const String _lokumMagaza =
      'https://upload.wikimedia.org/wikipedia/commons/thumb/d/df/Shop_with_traditional_Turkish_sweets_02.jpg/960px-Shop_with_traditional_Turkish_sweets_02.jpg';

  static const String _yemek1 =
      'https://upload.wikimedia.org/wikipedia/commons/thumb/5/5d/Aserbaidschanischen_Safran_Plov_%281%29.jpg/960px-Aserbaidschanischen_Safran_Plov_%281%29.jpg';
  static const String _yemek2 =
      'https://upload.wikimedia.org/wikipedia/commons/thumb/7/72/Azerbaijani_lyulya_kebab.jpg/960px-Azerbaijani_lyulya_kebab.jpg';
  static const String _yemek3 =
      'https://upload.wikimedia.org/wikipedia/commons/thumb/9/9b/Dolma_Azerbaijani.JPG/960px-Dolma_Azerbaijani.JPG';

  static const String _aksesuar1 =
      'https://upload.wikimedia.org/wikipedia/commons/thumb/2/2a/Az%C9%99rbaycan_ip%C9%99yind%C9%99n_k%C9%99la%C4%9Fay%C4%B1lar_1.JPG/960px-Az%C9%99rbaycan_ip%C9%99yind%C9%99n_k%C9%99la%C4%9Fay%C4%B1lar_1.JPG';
  static const String _aksesuar2 =
      'https://upload.wikimedia.org/wikipedia/commons/thumb/2/29/A_kelaghayi_during_the_production_process_%281%29.jpg/960px-A_kelaghayi_during_the_production_process_%281%29.jpg';
  static const String _aksesuar3 =
      'https://upload.wikimedia.org/wikipedia/commons/thumb/3/39/A_kelaghayi_during_the_production_process_%283%29.jpg/960px-A_kelaghayi_during_the_production_process_%283%29.jpg';

  static const String _cay1 =
      'https://upload.wikimedia.org/wikipedia/commons/thumb/b/b6/Ceylon_tea_Leafs.JPG/960px-Ceylon_tea_Leafs.JPG';
  static const String _cay2 =
      'https://upload.wikimedia.org/wikipedia/commons/thumb/0/03/Tea_8.jpg/960px-Tea_8.jpg';
  static const String _cay3 =
      'https://upload.wikimedia.org/wikipedia/commons/thumb/f/f7/Drinking_tea_in_Baku%2C_January_2023.jpg/960px-Drinking_tea_in_Baku%2C_January_2023.jpg';

  static const String _xalca1 =
      'https://upload.wikimedia.org/wikipedia/commons/thumb/d/db/Azerbaijani_carpet_Ajdahaly_from_Karabakh.JPG/960px-Azerbaijani_carpet_Ajdahaly_from_Karabakh.JPG';
  static const String _xalca2 =
      'https://upload.wikimedia.org/wikipedia/commons/thumb/7/73/Azerbaijani_carpet_Ajdahaly_from_Karabakh_2.JPG/960px-Azerbaijani_carpet_Ajdahaly_from_Karabakh_2.JPG';
  static const String _xalca3 =
      'https://upload.wikimedia.org/wikipedia/commons/thumb/e/e9/Azerbaijani_carpet_and_copper_jugs_in_Museum_of_Azerbaijani_carpet.JPG/960px-Azerbaijani_carpet_and_copper_jugs_in_Museum_of_Azerbaijani_carpet.JPG';

  static const List<Business> businesses = [
    Business(
      id: 'demo-1',
      name: 'Old City Restaurant',
      category: 'Restoran',
      address: 'İçərişəhər, Bakı',
      latitude: 40.3661,
      longitude: 49.8355,
      commissionLabel: '10%',
      commissionPercent: 10,
      description:
          'İçərişəhərin mərkəzində, qədim divarların yanında yerləşən milli mətbəx restoranı.',
      products: [
        Product(
          id: 'demo-1-p1',
          name: 'Səfər plov',
          price: Money(1650),
          salesCount: 214,
          imageUrl: _yemek1,
        ),
        Product(
          id: 'demo-1-p2',
          name: 'Lülə kabab',
          price: Money(1400),
          salesCount: 189,
          imageUrl: _yemek2,
        ),
      ],
    ),
    Business(
      id: 'demo-2',
      name: 'Flame Towers Cafe',
      category: 'Kafe',
      address: 'Neftçilər prospekti, Bakı',
      latitude: 40.3593,
      longitude: 49.8327,
      commissionLabel: '8%',
      commissionPercent: 8,
      description: 'Şəhər mənzərəsi olan kafe. Səhər yeməyi və qəhvə.',
    ),
    Business(
      id: 'demo-3',
      name: 'Nizami Street Boutique',
      category: 'Mağaza',
      address: 'Nizami küçəsi, Bakı',
      latitude: 40.3719,
      longitude: 49.8354,
      commissionLabel: '12%',
      commissionPercent: 12,
      description: 'Nizami küçəsində suvenir və hədiyyəlik mağazası.',
    ),
    Business(
      id: 'demo-4',
      name: 'Heydər Əliyev Mərkəzi Kafe',
      category: 'Kafe',
      address: 'Heydər Əliyev prospekti, Bakı',
      latitude: 40.3958,
      longitude: 49.8677,
      commissionLabel: '7%',
      commissionPercent: 7,
      description: 'Mərkəzin yaxınlığında sakit kafe.',
    ),
    Business(
      id: 'demo-5',
      name: 'Boulevard Mall',
      category: 'Ticarət mərkəzi',
      address: 'Dəniz kənarı bulvar, Bakı',
      latitude: 40.3736,
      longitude: 49.8457,
      commissionLabel: '9%',
      commissionPercent: 9,
      description: 'Bulvarın üzərində ticarət mərkəzi.',
    ),
    Business(
      id: 'demo-6',
      name: 'Lokum Dükanı',
      category: 'Şirniyyat',
      address: 'İçərişəhər, Kiçik Qala küçəsi, Bakı',
      latitude: 40.3668,
      longitude: 49.8368,
      commissionLabel: '12%',
      commissionPercent: 12,
      description:
          'Əl ilə hazırlanan türk lokumu, qızılgül və fıstıqlı növləri. Hər gün təzə bişirilir.',
      imageUrl: _lokumMagaza,
      products: [
        Product(
          id: 'demo-6-p1',
          name: 'Qızılgül lokumu (500 q)',
          price: Money(1800),
          salesCount: 342,
          imageUrl: _lokum1,
        ),
        Product(
          id: 'demo-6-p2',
          name: 'Fıstıqlı lokum (500 q)',
          price: Money(2400),
          salesCount: 256,
          imageUrl: _lokum2,
        ),
        Product(
          id: 'demo-6-p3',
          name: 'Qarışıq lokum qutusu',
          price: Money(2750),
          salesCount: 168,
          imageUrl: _lokum3,
        ),
      ],
    ),
    Business(
      id: 'demo-7',
      name: 'Milli Mətbəx Restoranı',
      category: 'Restoran',
      address: 'Nizami küçəsi 203, Bakı',
      latitude: 40.3741,
      longitude: 49.8373,
      commissionLabel: '10%',
      commissionPercent: 10,
      description:
          'Plov, dolma, kabab və digər milli yeməklər. Ailəvi restoran, canlı musiqi axşamlar.',
      products: [
        Product(
          id: 'demo-7-p1',
          name: 'Şah plov',
          price: Money(1650),
          salesCount: 301,
          imageUrl: _yemek1,
        ),
        Product(
          id: 'demo-7-p2',
          name: 'Lülə kabab',
          price: Money(1400),
          salesCount: 287,
          imageUrl: _yemek2,
        ),
        Product(
          id: 'demo-7-p3',
          name: 'Yarpaq dolması',
          price: Money(1200),
          salesCount: 174,
          imageUrl: _yemek3,
        ),
      ],
    ),
    Business(
      id: 'demo-8',
      name: 'Milli Aksesuar Mağazası',
      category: 'Aksesuar',
      address: 'Fəvvarələr meydanı, Bakı',
      latitude: 40.3722,
      longitude: 49.8359,
      commissionLabel: '15%',
      commissionPercent: 15,
      description:
          'İpək kəlağayılar, milli naxışlı şərflər və əl işi aksesuarlar.',
      products: [
        Product(
          id: 'demo-8-p1',
          name: 'İpək kəlağayı',
          price: Money(4500),
          salesCount: 132,
          imageUrl: _aksesuar1,
        ),
        Product(
          id: 'demo-8-p2',
          name: 'Naxışlı kəlağayı',
          price: Money(3800),
          salesCount: 98,
          imageUrl: _aksesuar2,
        ),
        Product(
          id: 'demo-8-p3',
          name: 'Kiçik kəlağayı (hədiyyəlik)',
          price: Money(2200),
          salesCount: 76,
          imageUrl: _aksesuar3,
        ),
      ],
    ),
    Business(
      id: 'demo-9',
      name: 'Quru Çay Mağazası',
      category: 'Çay',
      address: 'Təbriz küçəsi, Bakı',
      latitude: 40.3701,
      longitude: 49.8338,
      commissionLabel: '9%',
      commissionPercent: 9,
      description:
          'Qara, yaşıl və dağ çayları topdan və pərakəndə. Çay dəstləri.',
      products: [
        Product(
          id: 'demo-9-p1',
          name: 'Qara çay (500 q)',
          price: Money(1200),
          salesCount: 415,
          imageUrl: _cay1,
        ),
        Product(
          id: 'demo-9-p2',
          name: 'Dağ çayı kolleksiyası',
          price: Money(1500),
          salesCount: 223,
          imageUrl: _cay2,
        ),
        Product(
          id: 'demo-9-p3',
          name: 'Çay dəsti (2 armudu stəkan)',
          price: Money(3200),
          salesCount: 141,
          imageUrl: _cay3,
        ),
      ],
    ),
    Business(
      id: 'demo-10',
      name: 'Milli Xalça Mağazası',
      category: 'Xalça',
      address: 'Neftçilər prospekti, Bakı',
      latitude: 40.3765,
      longitude: 49.8409,
      commissionLabel: '14%',
      commissionPercent: 14,
      description:
          'Qarabağ, Şirvan və Təbriz xalçaları. Əl toxuması, sertifikatlı məmulatlar.',
      products: [
        Product(
          id: 'demo-10-p1',
          name: 'Qarabağ xalçası (2x3 m)',
          price: Money(85000),
          salesCount: 24,
          imageUrl: _xalca1,
        ),
        Product(
          id: 'demo-10-p2',
          name: 'Şirvan xalçası (1.5x2 m)',
          price: Money(62000),
          salesCount: 31,
          imageUrl: _xalca2,
        ),
        Product(
          id: 'demo-10-p3',
          name: 'Kiçik xalça (1x1.5 m)',
          price: Money(34000),
          salesCount: 58,
          imageUrl: _xalca3,
        ),
      ],
    ),
  ];

  static const GuideBalance balance = GuideBalance(
    totalEarned: Money(19984),
    available: Money(3554),
    pending: Money(1589),
    paid: Money(16130),
    cancelled: Money(300),
  );

  static List<GuideTransaction> get transactions => [
        GuideTransaction(
          id: 'demo-tx-1',
          businessName: 'Old City Restaurant',
          status: 'approved',
          grossAmount: const Money(12000),
          commission: const Money(1200),
          createdAt: DateTime(2026, 12, 5, 14, 30),
          touristName: 'Emily Carter (Böyük Britaniya)',
          cardLast8: '54127834',
          items: [
            ReceiptItem(
              name: 'Səfər plov',
              quantity: 2,
              unitPrice: Money(1650),
            ),
            ReceiptItem(
              name: 'Lülə kabab',
              quantity: 3,
              unitPrice: Money(1400),
            ),
            ReceiptItem(
              name: 'Şərab (stəkan)',
              quantity: 3,
              unitPrice: Money(1500),
            ),
          ],
        ),
        GuideTransaction(
          id: 'demo-tx-11',
          businessName: 'Milli Mətbəx Restoranı',
          status: 'pending',
          grossAmount: const Money(4250),
          commission: const Money(425),
          createdAt: DateTime(2026, 12, 4, 11, 25),
          touristName: 'Nora Fischer (Avstriya)',
          cardLast8: '45397761',
          items: [
            ReceiptItem(
              name: 'Şah plov',
              quantity: 1,
              unitPrice: Money(1650),
            ),
            ReceiptItem(
              name: 'Lülə kabab',
              quantity: 1,
              unitPrice: Money(1400),
            ),
            ReceiptItem(
              name: 'Ayran',
              quantity: 2,
              unitPrice: Money(600),
            ),
          ],
        ),
        GuideTransaction(
          id: 'demo-tx-2',
          businessName: 'Flame Towers Cafe',
          status: 'pending',
          grossAmount: const Money(6450),
          commission: const Money(516),
          createdAt: DateTime(2026, 12, 3, 19, 10),
          touristName: 'Lukas Meyer (Almaniya)',
          cardLast8: '40091287',
          items: [
            ReceiptItem(
              name: 'Səhər yeməyi',
              quantity: 2,
              unitPrice: Money(2250),
            ),
            ReceiptItem(
              name: 'Kapuçino',
              quantity: 3,
              unitPrice: Money(650),
            ),
          ],
        ),
        GuideTransaction(
          id: 'demo-tx-7',
          businessName: 'Lokum Dükanı',
          status: 'pending',
          grossAmount: const Money(5400),
          commission: const Money(648),
          createdAt: DateTime(2026, 12, 2, 12, 5),
          touristName: 'Hans Weber (Almaniya)',
          cardLast8: '40278890',
          items: [
            ReceiptItem(
              name: 'Qızılgül lokumu (500 q)',
              quantity: 3,
              unitPrice: Money(1800),
            ),
          ],
        ),
        GuideTransaction(
          id: 'demo-tx-8',
          businessName: 'Milli Xalça Mağazası',
          status: 'paid',
          grossAmount: const Money(85000),
          commission: const Money(11900),
          createdAt: DateTime(2026, 11, 30, 15, 45),
          touristName: 'Olivia Brown (ABŞ)',
          cardLast8: '44853321',
          items: [
            ReceiptItem(
              name: 'Qarabağ xalçası (2x3 m)',
              quantity: 1,
              unitPrice: Money(85000),
            ),
          ],
        ),
        GuideTransaction(
          id: 'demo-tx-3',
          businessName: 'Nizami Street Boutique',
          status: 'paid',
          grossAmount: const Money(24000),
          commission: const Money(2880),
          createdAt: DateTime(2026, 11, 28, 11, 5),
          touristName: 'Anna Petrova (Rusiya)',
          cardLast8: '45397761',
          items: [
            ReceiptItem(
              name: 'İpək şərf',
              quantity: 2,
              unitPrice: Money(9500),
            ),
            ReceiptItem(
              name: 'Suvenir dəsti',
              quantity: 1,
              unitPrice: Money(5000),
            ),
          ],
        ),
        GuideTransaction(
          id: 'demo-tx-4',
          businessName: 'Boulevard Mall',
          status: 'approved',
          grossAmount: const Money(8500),
          commission: const Money(765),
          createdAt: DateTime(2026, 11, 24, 18, 40),
          touristName: 'Sara Əliyeva (Azərbaycan)',
          cardLast8: '53264907',
          items: [
            ReceiptItem(
              name: 'Uşaq oyuncağı',
              quantity: 1,
              unitPrice: Money(4500),
            ),
            ReceiptItem(
              name: 'Kitab',
              quantity: 2,
              unitPrice: Money(2000),
            ),
          ],
        ),
        GuideTransaction(
          id: 'demo-tx-5',
          businessName: 'Heydər Əliyev Mərkəzi Kafe',
          status: 'rejected',
          grossAmount: const Money(4500),
          commission: null,
          createdAt: DateTime(2026, 11, 20, 9, 15),
          touristName: 'John Smith (ABŞ)',
          cardLast8: '41112345',
          items: [
            ReceiptItem(
              name: 'Latte',
              quantity: 2,
              unitPrice: Money(750),
            ),
            ReceiptItem(
              name: 'Tort',
              quantity: 2,
              unitPrice: Money(1500),
            ),
          ],
        ),
        GuideTransaction(
          id: 'demo-tx-9',
          businessName: 'Quru Çay Mağazası',
          status: 'rejected',
          grossAmount: const Money(3200),
          commission: null,
          createdAt: DateTime(2026, 11, 18, 10, 20),
          touristName: 'Marta Rossi (İtaliya)',
          cardLast8: '40002211',
          items: [
            ReceiptItem(
              name: 'Çay dəsti (2 armudu stəkan)',
              quantity: 1,
              unitPrice: Money(3200),
            ),
          ],
        ),
        GuideTransaction(
          id: 'demo-tx-6',
          businessName: 'Old City Restaurant',
          status: 'reversed',
          grossAmount: const Money(3000),
          commission: const Money(300),
          createdAt: DateTime(2026, 11, 15, 16, 20),
          touristName: 'Marta Rossi (İtaliya)',
          cardLast8: '55550123',
          items: [
            ReceiptItem(
              name: 'Çay',
              quantity: 2,
              unitPrice: Money(500),
            ),
            ReceiptItem(
              name: 'Qatmer',
              quantity: 2,
              unitPrice: Money(1000),
            ),
          ],
        ),
        GuideTransaction(
          id: 'demo-tx-10',
          businessName: 'Milli Aksesuar Mağazası',
          status: 'paid',
          grossAmount: const Money(9000),
          commission: const Money(1350),
          createdAt: DateTime(2026, 11, 12, 13, 15),
          touristName: 'Sofia Almeida (Portuqaliya)',
          cardLast8: '49165502',
          items: [
            ReceiptItem(
              name: 'İpək kəlağayı',
              quantity: 2,
              unitPrice: Money(4500),
            ),
          ],
        ),
      ];
}
