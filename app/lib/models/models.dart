import 'dart:math' as math;

// ---------------------------------------------------------------------------
// Helpers JSON
// ---------------------------------------------------------------------------

Map<String, dynamic> _map(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

List<dynamic> _list(dynamic value) => value is List ? value : const [];

DateTime _date(dynamic value, {DateTime? fallback}) {
  final parsed = DateTime.tryParse(value?.toString() ?? '');
  return parsed ?? fallback ?? DateTime.now();
}

DateTime? _dateOrNull(dynamic value) =>
    DateTime.tryParse(value?.toString() ?? '');

double _double(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? 0;
}

int _int(dynamic value) {
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

String _string(dynamic value) => value?.toString() ?? '';

bool _bool(dynamic value) =>
    value == true || value?.toString().toLowerCase() == 'true';

T _enumValue<T extends Enum>(List<T> values, dynamic raw, T fallback) {
  final name = raw?.toString();
  for (final value in values) {
    if (value.name == name) return value;
  }
  return fallback;
}

// ---------------------------------------------------------------------------
// Enums
// ---------------------------------------------------------------------------

enum UserRole {
  dg,
  caissier,
  chefTravaux,
  secretaire,
  porteParole,
  formateur,
  technicien,
  vendeur,
  autre,
}

extension UserRoleX on UserRole {
  String get label => switch (this) {
    UserRole.dg => 'Directeur Général',
    UserRole.caissier => 'Caissier',
    UserRole.chefTravaux => 'Chef des travaux',
    UserRole.secretaire => 'Secrétaire permanent',
    UserRole.porteParole => 'Porte-parole',
    UserRole.formateur => 'Formateur',
    UserRole.technicien => 'Technicien',
    UserRole.vendeur => 'Vendeur',
    UserRole.autre => 'Autre',
  };

  String get shortLabel => switch (this) {
    UserRole.dg => 'DG',
    UserRole.caissier => 'Caisse',
    UserRole.chefTravaux => 'Travaux',
    UserRole.secretaire => 'Secrétariat',
    UserRole.porteParole => 'Communication',
    UserRole.formateur => 'Formation',
    UserRole.technicien => 'Technique',
    UserRole.vendeur => 'Vente',
    UserRole.autre => 'Autre',
  };
}

enum ClientType { particulier, entreprise, ong, administration }

extension ClientTypeX on ClientType {
  String get label => switch (this) {
    ClientType.particulier => 'Particulier',
    ClientType.entreprise => 'Entreprise',
    ClientType.ong => 'ONG',
    ClientType.administration => 'Administration',
  };
}

enum ServiceCategory {
  impression,
  photocopie,
  saisie,
  finition,
  graphisme,
  autre,
}

extension ServiceCategoryX on ServiceCategory {
  String get label => switch (this) {
    ServiceCategory.impression => 'Impression',
    ServiceCategory.photocopie => 'Photocopie',
    ServiceCategory.saisie => 'Saisie',
    ServiceCategory.finition => 'Finition',
    ServiceCategory.graphisme => 'Graphisme',
    ServiceCategory.autre => 'Autre',
  };
}

enum ProductCategory { ordinateurs, accessoires, consommables, reseau, autres }

extension ProductCategoryX on ProductCategory {
  String get label => switch (this) {
    ProductCategory.ordinateurs => 'Ordinateurs',
    ProductCategory.accessoires => 'Accessoires',
    ProductCategory.consommables => 'Consommables',
    ProductCategory.reseau => 'Réseau',
    ProductCategory.autres => 'Autres',
  };
}

enum OrderStatus { enAttente, enCours, pret, livre, annule }

extension OrderStatusX on OrderStatus {
  String get label => switch (this) {
    OrderStatus.enAttente => 'En attente',
    OrderStatus.enCours => 'En cours',
    OrderStatus.pret => 'Prêt',
    OrderStatus.livre => 'Livré',
    OrderStatus.annule => 'Annulé',
  };
}

enum OrderPriority { normale, haute, urgente }

extension OrderPriorityX on OrderPriority {
  String get label => switch (this) {
    OrderPriority.normale => 'Normale',
    OrderPriority.haute => 'Haute',
    OrderPriority.urgente => 'Urgente',
  };
}

enum PaymentMethod { especes, mobileMoney, carte, banque }

extension PaymentMethodX on PaymentMethod {
  String get label => switch (this) {
    PaymentMethod.especes => 'Espèces',
    PaymentMethod.mobileMoney => 'Mobile Money',
    PaymentMethod.carte => 'Carte bancaire',
    PaymentMethod.banque => 'Virement',
  };
}

enum PaymentSource { commande, vente, formation, projet, divers }

extension PaymentSourceX on PaymentSource {
  String get label => switch (this) {
    PaymentSource.commande => 'Commande',
    PaymentSource.vente => 'Vente',
    PaymentSource.formation => 'Formation',
    PaymentSource.projet => 'Projet',
    PaymentSource.divers => 'Divers',
  };
}

enum ExpenseCategory {
  loyer,
  salaires,
  fournitures,
  transport,
  electricite,
  internet,
  impots,
  maintenance,
  divers,
}

extension ExpenseCategoryX on ExpenseCategory {
  String get label => switch (this) {
    ExpenseCategory.loyer => 'Loyer',
    ExpenseCategory.salaires => 'Salaires',
    ExpenseCategory.fournitures => 'Fournitures',
    ExpenseCategory.transport => 'Transport',
    ExpenseCategory.electricite => 'Électricité',
    ExpenseCategory.internet => 'Internet',
    ExpenseCategory.impots => 'Impôts & taxes',
    ExpenseCategory.maintenance => 'Maintenance',
    ExpenseCategory.divers => 'Divers',
  };
}

enum TrainingCategory { anglais, informatique, bureautique, autre }

extension TrainingCategoryX on TrainingCategory {
  String get label => switch (this) {
    TrainingCategory.anglais => 'Anglais',
    TrainingCategory.informatique => 'Informatique',
    TrainingCategory.bureautique => 'Bureautique',
    TrainingCategory.autre => 'Autre',
  };
}

enum ProjectType {
  siteWeb,
  applicationMobile,
  applicationDesktop,
  logiciel,
  autre,
}

extension ProjectTypeX on ProjectType {
  String get label => switch (this) {
    ProjectType.siteWeb => 'Site web',
    ProjectType.applicationMobile => 'Application mobile',
    ProjectType.applicationDesktop => 'Application desktop',
    ProjectType.logiciel => 'Logiciel',
    ProjectType.autre => 'Autre',
  };
}

enum ProjectStatus { devis, enCours, attenteClient, termine, annule }

extension ProjectStatusX on ProjectStatus {
  String get label => switch (this) {
    ProjectStatus.devis => 'Devis',
    ProjectStatus.enCours => 'En cours',
    ProjectStatus.attenteClient => 'En attente client',
    ProjectStatus.termine => 'Terminé',
    ProjectStatus.annule => 'Annulé',
  };
}

// ---------------------------------------------------------------------------
// Utilisateurs & paramètres
// ---------------------------------------------------------------------------

class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.username,
    required this.passwordHash,
    required this.role,
    this.phone = '',
    this.active = true,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String username;
  final String passwordHash;
  final UserRole role;
  final String phone;
  final bool active;
  final DateTime createdAt;

  AppUser copyWith({
    String? name,
    String? username,
    String? passwordHash,
    UserRole? role,
    String? phone,
    bool? active,
  }) {
    return AppUser(
      id: id,
      name: name ?? this.name,
      username: username ?? this.username,
      passwordHash: passwordHash ?? this.passwordHash,
      role: role ?? this.role,
      phone: phone ?? this.phone,
      active: active ?? this.active,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'username': username,
    'passwordHash': passwordHash,
    'role': role.name,
    'phone': phone,
    'active': active,
    'createdAt': createdAt.toIso8601String(),
  };

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
    id: _string(json['id']),
    name: _string(json['name']),
    username: _string(json['username']),
    passwordHash: _string(json['passwordHash']),
    role: _enumValue(UserRole.values, json['role'], UserRole.autre),
    phone: _string(json['phone']),
    active: json['active'] == null ? true : _bool(json['active']),
    createdAt: _date(json['createdAt']),
  );
}

class AppSettings {
  const AppSettings({
    required this.companyName,
    required this.slogan,
    required this.address,
    required this.phone,
    required this.email,
    required this.website,
    required this.taxId,
    required this.currency,
    required this.exchangeRate,
    required this.footerNote,
    required this.themeMode,
    required this.demoLoaded,
  });

  final String companyName;
  final String slogan;
  final String address;
  final String phone;
  final String email;
  final String website;
  final String taxId;
  final String currency;
  final double exchangeRate;
  final String footerNote;
  final String themeMode;
  final bool demoLoaded;

  factory AppSettings.defaults() => const AppSettings(
    companyName: 'VisionX',
    slogan: 'Imprimerie • Formations • Solutions digitales',
    address: 'Kinshasa, RDC',
    phone: '+243 993 826 186',
    email: 'VisionXOffilciel1@gmail.com',
    website: '',
    taxId: '',
    currency: 'CDF',
    exchangeRate: 2800,
    footerNote: 'Merci de votre confiance — VisionX',
    themeMode: 'system',
    demoLoaded: false,
  );

  double get safeExchangeRate => exchangeRate <= 0 ? 2800 : exchangeRate;

  String get currencySymbol => switch (currency) {
    'USD' => '\$',
    'EUR' => '€',
    _ => 'FC',
  };

  String get secondaryCurrency => currency == 'USD' ? 'CDF' : 'USD';

  String get secondarySymbol => secondaryCurrency == 'USD' ? '\$' : 'FC';

  double toSecondary(double amount) {
    if (currency == 'USD') return amount * safeExchangeRate;
    return amount / safeExchangeRate;
  }

  AppSettings copyWith({
    String? companyName,
    String? slogan,
    String? address,
    String? phone,
    String? email,
    String? website,
    String? taxId,
    String? currency,
    double? exchangeRate,
    String? footerNote,
    String? themeMode,
    bool? demoLoaded,
  }) {
    return AppSettings(
      companyName: companyName ?? this.companyName,
      slogan: slogan ?? this.slogan,
      address: address ?? this.address,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      website: website ?? this.website,
      taxId: taxId ?? this.taxId,
      currency: currency ?? this.currency,
      exchangeRate: exchangeRate ?? this.exchangeRate,
      footerNote: footerNote ?? this.footerNote,
      themeMode: themeMode ?? this.themeMode,
      demoLoaded: demoLoaded ?? this.demoLoaded,
    );
  }

  Map<String, dynamic> toJson() => {
    'companyName': companyName,
    'slogan': slogan,
    'address': address,
    'phone': phone,
    'email': email,
    'website': website,
    'taxId': taxId,
    'currency': currency,
    'exchangeRate': exchangeRate,
    'footerNote': footerNote,
    'themeMode': themeMode,
    'demoLoaded': demoLoaded,
  };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final defaults = AppSettings.defaults();
    return AppSettings(
      companyName: _string(json['companyName']).isEmpty
          ? defaults.companyName
          : _string(json['companyName']),
      slogan: _string(json['slogan']),
      address: _string(json['address']),
      phone: _string(json['phone']),
      email: _string(json['email']),
      website: _string(json['website']),
      taxId: _string(json['taxId']),
      currency: _string(json['currency']).isEmpty
          ? defaults.currency
          : _string(json['currency']),
      exchangeRate: _double(json['exchangeRate']) <= 0
          ? defaults.exchangeRate
          : _double(json['exchangeRate']),
      footerNote: _string(json['footerNote']),
      themeMode: _string(json['themeMode']).isEmpty
          ? 'system'
          : _string(json['themeMode']),
      demoLoaded: _bool(json['demoLoaded']),
    );
  }
}

// ---------------------------------------------------------------------------
// Clients, catalogue & stock
// ---------------------------------------------------------------------------

class Client {
  const Client({
    required this.id,
    required this.name,
    this.phone = '',
    this.email = '',
    this.address = '',
    this.type = ClientType.particulier,
    this.notes = '',
    required this.createdAt,
  });

  final String id;
  final String name;
  final String phone;
  final String email;
  final String address;
  final ClientType type;
  final String notes;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'phone': phone,
    'email': email,
    'address': address,
    'type': type.name,
    'notes': notes,
    'createdAt': createdAt.toIso8601String(),
  };

  factory Client.fromJson(Map<String, dynamic> json) => Client(
    id: _string(json['id']),
    name: _string(json['name']),
    phone: _string(json['phone']),
    email: _string(json['email']),
    address: _string(json['address']),
    type: _enumValue(ClientType.values, json['type'], ClientType.particulier),
    notes: _string(json['notes']),
    createdAt: _date(json['createdAt']),
  );
}

class ServiceItem {
  const ServiceItem({
    required this.id,
    required this.name,
    required this.category,
    this.unit = 'unité',
    required this.price,
    this.description = '',
    this.active = true,
  });

  final String id;
  final String name;
  final ServiceCategory category;
  final String unit;
  final double price;
  final String description;
  final bool active;

  ServiceItem copyWith({bool? active}) => ServiceItem(
    id: id,
    name: name,
    category: category,
    unit: unit,
    price: price,
    description: description,
    active: active ?? this.active,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'category': category.name,
    'unit': unit,
    'price': price,
    'description': description,
    'active': active,
  };

  factory ServiceItem.fromJson(Map<String, dynamic> json) => ServiceItem(
    id: _string(json['id']),
    name: _string(json['name']),
    category: _enumValue(
      ServiceCategory.values,
      json['category'],
      ServiceCategory.autre,
    ),
    unit: _string(json['unit']).isEmpty ? 'unité' : _string(json['unit']),
    price: _double(json['price']),
    description: _string(json['description']),
    active: json['active'] == null ? true : _bool(json['active']),
  );
}

class Product {
  const Product({
    required this.id,
    required this.name,
    required this.category,
    this.unit = 'unité',
    required this.purchasePrice,
    required this.price,
    required this.stock,
    this.alertLevel = 2,
    this.active = true,
    required this.createdAt,
  });

  final String id;
  final String name;
  final ProductCategory category;
  final String unit;
  final double purchasePrice;
  final double price;
  final int stock;
  final int alertLevel;
  final bool active;
  final DateTime createdAt;

  bool get lowStock => stock <= alertLevel;

  Product copyWith({
    String? name,
    ProductCategory? category,
    String? unit,
    double? purchasePrice,
    double? price,
    int? stock,
    int? alertLevel,
    bool? active,
    DateTime? createdAt,
  }) {
    return Product(
      id: id,
      name: name ?? this.name,
      category: category ?? this.category,
      unit: unit ?? this.unit,
      purchasePrice: purchasePrice ?? this.purchasePrice,
      price: price ?? this.price,
      stock: stock ?? this.stock,
      alertLevel: alertLevel ?? this.alertLevel,
      active: active ?? this.active,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'category': category.name,
    'unit': unit,
    'purchasePrice': purchasePrice,
    'price': price,
    'stock': stock,
    'alertLevel': alertLevel,
    'active': active,
    'createdAt': createdAt.toIso8601String(),
  };

  factory Product.fromJson(Map<String, dynamic> json) => Product(
    id: _string(json['id']),
    name: _string(json['name']),
    category: _enumValue(
      ProductCategory.values,
      json['category'],
      ProductCategory.autres,
    ),
    unit: _string(json['unit']).isEmpty ? 'unité' : _string(json['unit']),
    purchasePrice: _double(json['purchasePrice']),
    price: _double(json['price']),
    stock: _int(json['stock']),
    alertLevel: _int(json['alertLevel']),
    active: json['active'] == null ? true : _bool(json['active']),
    createdAt: _date(json['createdAt']),
  );
}

class StockMove {
  const StockMove({
    required this.id,
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.type,
    required this.reason,
    required this.date,
    required this.userName,
  });

  final String id;
  final String productId;
  final String productName;
  final int quantity;
  final String type;
  final String reason;
  final DateTime date;
  final String userName;

  Map<String, dynamic> toJson() => {
    'id': id,
    'productId': productId,
    'productName': productName,
    'quantity': quantity,
    'type': type,
    'reason': reason,
    'date': date.toIso8601String(),
    'userName': userName,
  };

  factory StockMove.fromJson(Map<String, dynamic> json) => StockMove(
    id: _string(json['id']),
    productId: _string(json['productId']),
    productName: _string(json['productName']),
    quantity: _int(json['quantity']),
    type: _string(json['type']),
    reason: _string(json['reason']),
    date: _date(json['date']),
    userName: _string(json['userName']),
  );
}

// ---------------------------------------------------------------------------
// Commandes (prestations)
// ---------------------------------------------------------------------------

class OrderLine {
  const OrderLine({
    this.serviceId,
    required this.description,
    required this.quantity,
    required this.unitPrice,
  });

  final String? serviceId;
  final String description;
  final int quantity;
  final double unitPrice;

  double get total => quantity * unitPrice;

  Map<String, dynamic> toJson() => {
    'serviceId': serviceId,
    'description': description,
    'quantity': quantity,
    'unitPrice': unitPrice,
  };

  factory OrderLine.fromJson(Map<String, dynamic> json) => OrderLine(
    serviceId: _string(json['serviceId']).isEmpty
        ? null
        : _string(json['serviceId']),
    description: _string(json['description']),
    quantity: _int(json['quantity']),
    unitPrice: _double(json['unitPrice']),
  );
}

class Order {
  const Order({
    required this.id,
    required this.number,
    this.clientId,
    required this.clientName,
    this.clientPhone = '',
    required this.lines,
    required this.status,
    required this.priority,
    this.assignedTo = '',
    this.dueDate,
    this.notes = '',
    required this.createdAt,
    required this.updatedAt,
    this.discount = 0,
  });

  final String id;
  final String number;
  final String? clientId;
  final String clientName;
  final String clientPhone;
  final List<OrderLine> lines;
  final OrderStatus status;
  final OrderPriority priority;
  final String assignedTo;
  final DateTime? dueDate;
  final String notes;
  final DateTime createdAt;
  final DateTime updatedAt;
  final double discount;

  double get subtotal => lines.fold<double>(0, (sum, line) => sum + line.total);

  double get total => math.max(0, subtotal - discount).toDouble();

  int get totalQuantity =>
      lines.fold<int>(0, (sum, line) => sum + line.quantity);

  bool get isOpen =>
      status != OrderStatus.livre && status != OrderStatus.annule;

  Order copyWith({OrderStatus? status, DateTime? updatedAt}) => Order(
    id: id,
    number: number,
    clientId: clientId,
    clientName: clientName,
    clientPhone: clientPhone,
    lines: lines,
    status: status ?? this.status,
    priority: priority,
    assignedTo: assignedTo,
    dueDate: dueDate,
    notes: notes,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    discount: discount,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'number': number,
    'clientId': clientId,
    'clientName': clientName,
    'clientPhone': clientPhone,
    'lines': lines.map((line) => line.toJson()).toList(),
    'status': status.name,
    'priority': priority.name,
    'assignedTo': assignedTo,
    'dueDate': dueDate?.toIso8601String(),
    'notes': notes,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'discount': discount,
  };

  factory Order.fromJson(Map<String, dynamic> json) => Order(
    id: _string(json['id']),
    number: _string(json['number']),
    clientId: _string(json['clientId']).isEmpty
        ? null
        : _string(json['clientId']),
    clientName: _string(json['clientName']).isEmpty
        ? 'Client de passage'
        : _string(json['clientName']),
    clientPhone: _string(json['clientPhone']),
    lines: _list(
      json['lines'],
    ).whereType<Map>().map((item) => OrderLine.fromJson(_map(item))).toList(),
    status: _enumValue(
      OrderStatus.values,
      json['status'],
      OrderStatus.enAttente,
    ),
    priority: _enumValue(
      OrderPriority.values,
      json['priority'],
      OrderPriority.normale,
    ),
    assignedTo: _string(json['assignedTo']),
    dueDate: _dateOrNull(json['dueDate']),
    notes: _string(json['notes']),
    createdAt: _date(json['createdAt']),
    updatedAt: _date(json['updatedAt']),
    discount: _double(json['discount']),
  );
}

// ---------------------------------------------------------------------------
// Ventes de matériel
// ---------------------------------------------------------------------------

class SaleLine {
  const SaleLine({
    required this.productId,
    required this.name,
    required this.quantity,
    required this.unitPrice,
    this.purchasePrice = 0,
  });

  final String productId;
  final String name;
  final int quantity;
  final double unitPrice;
  final double purchasePrice;

  double get total => quantity * unitPrice;

  Map<String, dynamic> toJson() => {
    'productId': productId,
    'name': name,
    'quantity': quantity,
    'unitPrice': unitPrice,
    'purchasePrice': purchasePrice,
  };

  factory SaleLine.fromJson(Map<String, dynamic> json) => SaleLine(
    productId: _string(json['productId']),
    name: _string(json['name']),
    quantity: _int(json['quantity']),
    unitPrice: _double(json['unitPrice']),
    purchasePrice: _double(json['purchasePrice']),
  );
}

class Sale {
  const Sale({
    required this.id,
    required this.number,
    this.clientId,
    required this.clientName,
    required this.items,
    required this.method,
    this.discount = 0,
    required this.seller,
    this.note = '',
    this.cancelled = false,
    this.cancelReason = '',
    required this.createdAt,
  });

  final String id;
  final String number;
  final String? clientId;
  final String clientName;
  final List<SaleLine> items;
  final PaymentMethod method;
  final double discount;
  final String seller;
  final String note;
  final bool cancelled;
  final String cancelReason;
  final DateTime createdAt;

  double get subtotal => items.fold<double>(0, (sum, line) => sum + line.total);

  double get total => math.max(0, subtotal - discount).toDouble();

  int get totalQuantity =>
      items.fold<int>(0, (sum, line) => sum + line.quantity);

  Sale copyWith({bool? cancelled, String? cancelReason}) => Sale(
    id: id,
    number: number,
    clientId: clientId,
    clientName: clientName,
    items: items,
    method: method,
    discount: discount,
    seller: seller,
    note: note,
    cancelled: cancelled ?? this.cancelled,
    cancelReason: cancelReason ?? this.cancelReason,
    createdAt: createdAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'number': number,
    'clientId': clientId,
    'clientName': clientName,
    'items': items.map((line) => line.toJson()).toList(),
    'method': method.name,
    'discount': discount,
    'seller': seller,
    'note': note,
    'cancelled': cancelled,
    'cancelReason': cancelReason,
    'createdAt': createdAt.toIso8601String(),
  };

  factory Sale.fromJson(Map<String, dynamic> json) => Sale(
    id: _string(json['id']),
    number: _string(json['number']),
    clientId: _string(json['clientId']).isEmpty
        ? null
        : _string(json['clientId']),
    clientName: _string(json['clientName']).isEmpty
        ? 'Client de passage'
        : _string(json['clientName']),
    items: _list(
      json['items'],
    ).whereType<Map>().map((item) => SaleLine.fromJson(_map(item))).toList(),
    method: _enumValue(
      PaymentMethod.values,
      json['method'],
      PaymentMethod.especes,
    ),
    discount: _double(json['discount']),
    seller: _string(json['seller']),
    note: _string(json['note']),
    cancelled: _bool(json['cancelled']),
    cancelReason: _string(json['cancelReason']),
    createdAt: _date(json['createdAt']),
  );
}

// ---------------------------------------------------------------------------
// Paiements & dépenses
// ---------------------------------------------------------------------------

class Payment {
  const Payment({
    required this.id,
    required this.number,
    required this.date,
    this.clientId,
    required this.clientName,
    required this.amount,
    required this.method,
    required this.sourceType,
    this.sourceId,
    required this.label,
    required this.receivedBy,
    this.note = '',
  });

  final String id;
  final String number;
  final DateTime date;
  final String? clientId;
  final String clientName;
  final double amount;
  final PaymentMethod method;
  final PaymentSource sourceType;
  final String? sourceId;
  final String label;
  final String receivedBy;
  final String note;

  Map<String, dynamic> toJson() => {
    'id': id,
    'number': number,
    'date': date.toIso8601String(),
    'clientId': clientId,
    'clientName': clientName,
    'amount': amount,
    'method': method.name,
    'sourceType': sourceType.name,
    'sourceId': sourceId,
    'label': label,
    'receivedBy': receivedBy,
    'note': note,
  };

  factory Payment.fromJson(Map<String, dynamic> json) => Payment(
    id: _string(json['id']),
    number: _string(json['number']),
    date: _date(json['date']),
    clientId: _string(json['clientId']).isEmpty
        ? null
        : _string(json['clientId']),
    clientName: _string(json['clientName']).isEmpty
        ? 'Client de passage'
        : _string(json['clientName']),
    amount: _double(json['amount']),
    method: _enumValue(
      PaymentMethod.values,
      json['method'],
      PaymentMethod.especes,
    ),
    sourceType: _enumValue(
      PaymentSource.values,
      json['sourceType'],
      PaymentSource.divers,
    ),
    sourceId: _string(json['sourceId']).isEmpty
        ? null
        : _string(json['sourceId']),
    label: _string(json['label']),
    receivedBy: _string(json['receivedBy']),
    note: _string(json['note']),
  );
}

class Expense {
  const Expense({
    required this.id,
    required this.label,
    required this.category,
    required this.amount,
    required this.date,
    required this.paidBy,
    this.note = '',
  });

  final String id;
  final String label;
  final ExpenseCategory category;
  final double amount;
  final DateTime date;
  final String paidBy;
  final String note;

  Map<String, dynamic> toJson() => {
    'id': id,
    'label': label,
    'category': category.name,
    'amount': amount,
    'date': date.toIso8601String(),
    'paidBy': paidBy,
    'note': note,
  };

  factory Expense.fromJson(Map<String, dynamic> json) => Expense(
    id: _string(json['id']),
    label: _string(json['label']),
    category: _enumValue(
      ExpenseCategory.values,
      json['category'],
      ExpenseCategory.divers,
    ),
    amount: _double(json['amount']),
    date: _date(json['date']),
    paidBy: _string(json['paidBy']),
    note: _string(json['note']),
  );
}

// ---------------------------------------------------------------------------
// Formations
// ---------------------------------------------------------------------------

class Training {
  const Training({
    required this.id,
    required this.title,
    required this.category,
    this.level = '',
    this.trainer = '',
    this.schedule = '',
    this.startDate,
    this.endDate,
    required this.fee,
    this.capacity = 20,
    this.description = '',
    this.active = true,
  });

  final String id;
  final String title;
  final TrainingCategory category;
  final String level;
  final String trainer;
  final String schedule;
  final DateTime? startDate;
  final DateTime? endDate;
  final double fee;
  final int capacity;
  final String description;
  final bool active;

  Training copyWith({bool? active}) => Training(
    id: id,
    title: title,
    category: category,
    level: level,
    trainer: trainer,
    schedule: schedule,
    startDate: startDate,
    endDate: endDate,
    fee: fee,
    capacity: capacity,
    description: description,
    active: active ?? this.active,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'category': category.name,
    'level': level,
    'trainer': trainer,
    'schedule': schedule,
    'startDate': startDate?.toIso8601String(),
    'endDate': endDate?.toIso8601String(),
    'fee': fee,
    'capacity': capacity,
    'description': description,
    'active': active,
  };

  factory Training.fromJson(Map<String, dynamic> json) => Training(
    id: _string(json['id']),
    title: _string(json['title']),
    category: _enumValue(
      TrainingCategory.values,
      json['category'],
      TrainingCategory.autre,
    ),
    level: _string(json['level']),
    trainer: _string(json['trainer']),
    schedule: _string(json['schedule']),
    startDate: _dateOrNull(json['startDate']),
    endDate: _dateOrNull(json['endDate']),
    fee: _double(json['fee']),
    capacity: _int(json['capacity']) <= 0 ? 20 : _int(json['capacity']),
    description: _string(json['description']),
    active: json['active'] == null ? true : _bool(json['active']),
  );
}

class Enrollment {
  const Enrollment({
    required this.id,
    required this.trainingId,
    this.clientId,
    required this.studentName,
    this.phone = '',
    required this.enrolledAt,
    required this.fee,
    this.note = '',
  });

  final String id;
  final String trainingId;
  final String? clientId;
  final String studentName;
  final String phone;
  final DateTime enrolledAt;
  final double fee;
  final String note;

  Map<String, dynamic> toJson() => {
    'id': id,
    'trainingId': trainingId,
    'clientId': clientId,
    'studentName': studentName,
    'phone': phone,
    'enrolledAt': enrolledAt.toIso8601String(),
    'fee': fee,
    'note': note,
  };

  factory Enrollment.fromJson(Map<String, dynamic> json) => Enrollment(
    id: _string(json['id']),
    trainingId: _string(json['trainingId']),
    clientId: _string(json['clientId']).isEmpty
        ? null
        : _string(json['clientId']),
    studentName: _string(json['studentName']),
    phone: _string(json['phone']),
    enrolledAt: _date(json['enrolledAt']),
    fee: _double(json['fee']),
    note: _string(json['note']),
  );
}

// ---------------------------------------------------------------------------
// Projets numériques
// ---------------------------------------------------------------------------

class ProjectTask {
  const ProjectTask({
    required this.id,
    required this.title,
    this.done = false,
    this.dueDate,
  });

  final String id;
  final String title;
  final bool done;
  final DateTime? dueDate;

  ProjectTask copyWith({bool? done}) => ProjectTask(
    id: id,
    title: title,
    done: done ?? this.done,
    dueDate: dueDate,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'done': done,
    'dueDate': dueDate?.toIso8601String(),
  };

  factory ProjectTask.fromJson(Map<String, dynamic> json) => ProjectTask(
    id: _string(json['id']),
    title: _string(json['title']),
    done: _bool(json['done']),
    dueDate: _dateOrNull(json['dueDate']),
  );
}

class Project {
  const Project({
    required this.id,
    required this.name,
    this.clientId,
    required this.clientName,
    required this.type,
    this.description = '',
    required this.budget,
    required this.startDate,
    this.deadline,
    required this.status,
    this.assignedTo = '',
    this.tasks = const [],
    this.notes = '',
    required this.createdAt,
  });

  final String id;
  final String name;
  final String? clientId;
  final String clientName;
  final ProjectType type;
  final String description;
  final double budget;
  final DateTime startDate;
  final DateTime? deadline;
  final ProjectStatus status;
  final String assignedTo;
  final List<ProjectTask> tasks;
  final String notes;
  final DateTime createdAt;

  double get progress {
    if (tasks.isNotEmpty) {
      return tasks.where((task) => task.done).length / tasks.length;
    }
    return switch (status) {
      ProjectStatus.devis => 0.05,
      ProjectStatus.enCours => 0.5,
      ProjectStatus.attenteClient => 0.6,
      ProjectStatus.termine => 1,
      ProjectStatus.annule => 0,
    };
  }

  int get completedTasks => tasks.where((task) => task.done).length;

  Project copyWith({
    List<ProjectTask>? tasks,
    ProjectStatus? status,
    double? budget,
  }) => Project(
    id: id,
    name: name,
    clientId: clientId,
    clientName: clientName,
    type: type,
    description: description,
    budget: budget ?? this.budget,
    startDate: startDate,
    deadline: deadline,
    status: status ?? this.status,
    assignedTo: assignedTo,
    tasks: tasks ?? this.tasks,
    notes: notes,
    createdAt: createdAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'clientId': clientId,
    'clientName': clientName,
    'type': type.name,
    'description': description,
    'budget': budget,
    'startDate': startDate.toIso8601String(),
    'deadline': deadline?.toIso8601String(),
    'status': status.name,
    'assignedTo': assignedTo,
    'tasks': tasks.map((task) => task.toJson()).toList(),
    'notes': notes,
    'createdAt': createdAt.toIso8601String(),
  };

  factory Project.fromJson(Map<String, dynamic> json) => Project(
    id: _string(json['id']),
    name: _string(json['name']),
    clientId: _string(json['clientId']).isEmpty
        ? null
        : _string(json['clientId']),
    clientName: _string(json['clientName']).isEmpty
        ? 'Client de passage'
        : _string(json['clientName']),
    type: _enumValue(ProjectType.values, json['type'], ProjectType.autre),
    description: _string(json['description']),
    budget: _double(json['budget']),
    startDate: _date(json['startDate']),
    deadline: _dateOrNull(json['deadline']),
    status: _enumValue(
      ProjectStatus.values,
      json['status'],
      ProjectStatus.devis,
    ),
    assignedTo: _string(json['assignedTo']),
    tasks: _list(
      json['tasks'],
    ).whereType<Map>().map((item) => ProjectTask.fromJson(_map(item))).toList(),
    notes: _string(json['notes']),
    createdAt: _date(json['createdAt']),
  );
}

// ---------------------------------------------------------------------------
// Factures
// ---------------------------------------------------------------------------

class InvoiceLine {
  const InvoiceLine({
    required this.description,
    required this.quantity,
    required this.unitPrice,
  });

  final String description;
  final int quantity;
  final double unitPrice;

  double get total => quantity * unitPrice;

  Map<String, dynamic> toJson() => {
    'description': description,
    'quantity': quantity,
    'unitPrice': unitPrice,
  };

  factory InvoiceLine.fromJson(Map<String, dynamic> json) => InvoiceLine(
    description: _string(json['description']),
    quantity: _int(json['quantity']),
    unitPrice: _double(json['unitPrice']),
  );
}

class Invoice {
  const Invoice({
    required this.id,
    required this.number,
    required this.date,
    required this.clientName,
    this.clientPhone = '',
    required this.lines,
    this.discount = 0,
    required this.sourceType,
    required this.sourceId,
    required this.createdBy,
    this.notes = '',
    this.cancelled = false,
  });

  final String id;
  final String number;
  final DateTime date;
  final String clientName;
  final String clientPhone;
  final List<InvoiceLine> lines;
  final double discount;
  final PaymentSource sourceType;
  final String sourceId;
  final String createdBy;
  final String notes;
  final bool cancelled;

  double get subtotal => lines.fold<double>(0, (sum, line) => sum + line.total);

  double get total => math.max(0, subtotal - discount).toDouble();

  Invoice copyWith({
    String? clientName,
    String? clientPhone,
    List<InvoiceLine>? lines,
    double? discount,
    String? notes,
    bool? cancelled,
  }) => Invoice(
    id: id,
    number: number,
    date: date,
    clientName: clientName ?? this.clientName,
    clientPhone: clientPhone ?? this.clientPhone,
    lines: lines ?? this.lines,
    discount: discount ?? this.discount,
    sourceType: sourceType,
    sourceId: sourceId,
    createdBy: createdBy,
    notes: notes ?? this.notes,
    cancelled: cancelled ?? this.cancelled,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'number': number,
    'date': date.toIso8601String(),
    'clientName': clientName,
    'clientPhone': clientPhone,
    'lines': lines.map((line) => line.toJson()).toList(),
    'discount': discount,
    'sourceType': sourceType.name,
    'sourceId': sourceId,
    'createdBy': createdBy,
    'notes': notes,
    'cancelled': cancelled,
  };

  factory Invoice.fromJson(Map<String, dynamic> json) => Invoice(
    id: _string(json['id']),
    number: _string(json['number']),
    date: _date(json['date']),
    clientName: _string(json['clientName']).isEmpty
        ? 'Client de passage'
        : _string(json['clientName']),
    clientPhone: _string(json['clientPhone']),
    lines: _list(
      json['lines'],
    ).whereType<Map>().map((item) => InvoiceLine.fromJson(_map(item))).toList(),
    discount: _double(json['discount']),
    sourceType: _enumValue(
      PaymentSource.values,
      json['sourceType'],
      PaymentSource.divers,
    ),
    sourceId: _string(json['sourceId']),
    createdBy: _string(json['createdBy']),
    notes: _string(json['notes']),
    cancelled: _bool(json['cancelled']),
  );
}

// ---------------------------------------------------------------------------
// Caisse & audit
// ---------------------------------------------------------------------------

class CashClosure {
  const CashClosure({
    required this.id,
    required this.date,
    required this.openingFloat,
    required this.cashIn,
    required this.cashOut,
    required this.theoretical,
    required this.counted,
    this.note = '',
    required this.closedBy,
    required this.createdAt,
  });

  final String id;
  final DateTime date;
  final double openingFloat;
  final double cashIn;
  final double cashOut;
  final double theoretical;
  final double counted;
  final String note;
  final String closedBy;
  final DateTime createdAt;

  double get difference => counted - theoretical;

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'openingFloat': openingFloat,
    'cashIn': cashIn,
    'cashOut': cashOut,
    'theoretical': theoretical,
    'counted': counted,
    'note': note,
    'closedBy': closedBy,
    'createdAt': createdAt.toIso8601String(),
  };

  factory CashClosure.fromJson(Map<String, dynamic> json) => CashClosure(
    id: _string(json['id']),
    date: _date(json['date']),
    openingFloat: _double(json['openingFloat']),
    cashIn: _double(json['cashIn']),
    cashOut: _double(json['cashOut']),
    theoretical: _double(json['theoretical']),
    counted: _double(json['counted']),
    note: _string(json['note']),
    closedBy: _string(json['closedBy']),
    createdAt: _date(json['createdAt']),
  );
}

class AuditEntry {
  const AuditEntry({
    required this.id,
    required this.date,
    required this.userId,
    required this.userName,
    required this.module,
    required this.action,
    required this.details,
  });

  final String id;
  final DateTime date;
  final String userId;
  final String userName;
  final String module;
  final String action;
  final String details;

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'userId': userId,
    'userName': userName,
    'module': module,
    'action': action,
    'details': details,
  };

  factory AuditEntry.fromJson(Map<String, dynamic> json) => AuditEntry(
    id: _string(json['id']),
    date: _date(json['date']),
    userId: _string(json['userId']),
    userName: _string(json['userName']),
    module: _string(json['module']),
    action: _string(json['action']),
    details: _string(json['details']),
  );
}

// ---------------------------------------------------------------------------
// Marketing, réseaux sociaux & communication
// ---------------------------------------------------------------------------

enum SocialPlatform {
  facebook,
  instagram,
  whatsapp,
  linkedin,
  tiktok,
  x,
  youtube,
  autre,
}

extension SocialPlatformX on SocialPlatform {
  String get label => switch (this) {
    SocialPlatform.facebook => 'Facebook',
    SocialPlatform.instagram => 'Instagram',
    SocialPlatform.whatsapp => 'WhatsApp Business',
    SocialPlatform.linkedin => 'LinkedIn',
    SocialPlatform.tiktok => 'TikTok',
    SocialPlatform.x => 'X (Twitter)',
    SocialPlatform.youtube => 'YouTube',
    SocialPlatform.autre => 'Autre réseau',
  };
}

enum SocialAccountStatus { aConnecter, connecte, suspendu }

extension SocialAccountStatusX on SocialAccountStatus {
  String get label => switch (this) {
    SocialAccountStatus.aConnecter => 'À connecter',
    SocialAccountStatus.connecte => 'Connecté',
    SocialAccountStatus.suspendu => 'Suspendu',
  };
}

class SocialAccount {
  const SocialAccount({
    required this.id,
    required this.platform,
    required this.accountName,
    this.pageName = '',
    this.url = '',
    this.manager = '',
    this.status = SocialAccountStatus.aConnecter,
    this.followers = 0,
    this.engagementRate = 0,
    this.notes = '',
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final SocialPlatform platform;
  final String accountName;
  final String pageName;
  final String url;
  final String manager;
  final SocialAccountStatus status;
  final int followers;
  final double engagementRate;
  final String notes;
  final DateTime createdAt;
  final DateTime updatedAt;

  SocialAccount copyWith({
    SocialPlatform? platform,
    String? accountName,
    String? pageName,
    String? url,
    String? manager,
    SocialAccountStatus? status,
    int? followers,
    double? engagementRate,
    String? notes,
    DateTime? updatedAt,
  }) {
    return SocialAccount(
      id: id,
      platform: platform ?? this.platform,
      accountName: accountName ?? this.accountName,
      pageName: pageName ?? this.pageName,
      url: url ?? this.url,
      manager: manager ?? this.manager,
      status: status ?? this.status,
      followers: followers ?? this.followers,
      engagementRate: engagementRate ?? this.engagementRate,
      notes: notes ?? this.notes,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'platform': platform.name,
    'accountName': accountName,
    'pageName': pageName,
    'url': url,
    'manager': manager,
    'status': status.name,
    'followers': followers,
    'engagementRate': engagementRate,
    'notes': notes,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory SocialAccount.fromJson(Map<String, dynamic> json) => SocialAccount(
    id: _string(json['id']),
    platform: _enumValue(
      SocialPlatform.values,
      json['platform'],
      SocialPlatform.autre,
    ),
    accountName: _string(json['accountName']),
    pageName: _string(json['pageName']),
    url: _string(json['url']),
    manager: _string(json['manager']),
    status: _enumValue(
      SocialAccountStatus.values,
      json['status'],
      SocialAccountStatus.aConnecter,
    ),
    followers: _int(json['followers']),
    engagementRate: _double(json['engagementRate']),
    notes: _string(json['notes']),
    createdAt: _date(json['createdAt']),
    updatedAt: _date(json['updatedAt']),
  );
}

enum SocialPostStatus { idee, redaction, validation, programme, publie, annule }

extension SocialPostStatusX on SocialPostStatus {
  String get label => switch (this) {
    SocialPostStatus.idee => 'Idée',
    SocialPostStatus.redaction => 'Rédaction',
    SocialPostStatus.validation => 'À valider',
    SocialPostStatus.programme => 'Programmé',
    SocialPostStatus.publie => 'Publié',
    SocialPostStatus.annule => 'Annulé',
  };
}

class SocialPost {
  const SocialPost({
    required this.id,
    required this.title,
    this.content = '',
    required this.platform,
    this.scheduledAt,
    this.status = SocialPostStatus.idee,
    this.assignedTo = '',
    this.link = '',
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final String content;
  final SocialPlatform platform;
  final DateTime? scheduledAt;
  final SocialPostStatus status;
  final String assignedTo;
  final String link;
  final DateTime createdAt;
  final DateTime updatedAt;

  SocialPost copyWith({
    String? title,
    String? content,
    SocialPlatform? platform,
    DateTime? scheduledAt,
    SocialPostStatus? status,
    String? assignedTo,
    String? link,
    DateTime? updatedAt,
  }) {
    return SocialPost(
      id: id,
      title: title ?? this.title,
      content: content ?? this.content,
      platform: platform ?? this.platform,
      scheduledAt: scheduledAt ?? this.scheduledAt,
      status: status ?? this.status,
      assignedTo: assignedTo ?? this.assignedTo,
      link: link ?? this.link,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'content': content,
    'platform': platform.name,
    'scheduledAt': scheduledAt?.toIso8601String(),
    'status': status.name,
    'assignedTo': assignedTo,
    'link': link,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory SocialPost.fromJson(Map<String, dynamic> json) => SocialPost(
    id: _string(json['id']),
    title: _string(json['title']),
    content: _string(json['content']),
    platform: _enumValue(
      SocialPlatform.values,
      json['platform'],
      SocialPlatform.autre,
    ),
    scheduledAt: _dateOrNull(json['scheduledAt']),
    status: _enumValue(
      SocialPostStatus.values,
      json['status'],
      SocialPostStatus.idee,
    ),
    assignedTo: _string(json['assignedTo']),
    link: _string(json['link']),
    createdAt: _date(json['createdAt']),
    updatedAt: _date(json['updatedAt']),
  );
}

enum CampaignStatus { planifiee, active, enPause, terminee, annulee }

extension CampaignStatusX on CampaignStatus {
  String get label => switch (this) {
    CampaignStatus.planifiee => 'Planifiée',
    CampaignStatus.active => 'Active',
    CampaignStatus.enPause => 'En pause',
    CampaignStatus.terminee => 'Terminée',
    CampaignStatus.annulee => 'Annulée',
  };
}

class MarketingCampaign {
  const MarketingCampaign({
    required this.id,
    required this.name,
    this.objective = '',
    required this.budget,
    this.startDate,
    this.endDate,
    this.status = CampaignStatus.planifiee,
    this.channels = const [],
    this.results = '',
    this.notes = '',
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String objective;
  final double budget;
  final DateTime? startDate;
  final DateTime? endDate;
  final CampaignStatus status;
  final List<String> channels;
  final String results;
  final String notes;
  final DateTime createdAt;
  final DateTime updatedAt;

  MarketingCampaign copyWith({
    String? name,
    String? objective,
    double? budget,
    DateTime? startDate,
    DateTime? endDate,
    CampaignStatus? status,
    List<String>? channels,
    String? results,
    String? notes,
    DateTime? updatedAt,
  }) {
    return MarketingCampaign(
      id: id,
      name: name ?? this.name,
      objective: objective ?? this.objective,
      budget: budget ?? this.budget,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      status: status ?? this.status,
      channels: channels ?? this.channels,
      results: results ?? this.results,
      notes: notes ?? this.notes,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'objective': objective,
    'budget': budget,
    'startDate': startDate?.toIso8601String(),
    'endDate': endDate?.toIso8601String(),
    'status': status.name,
    'channels': channels,
    'results': results,
    'notes': notes,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory MarketingCampaign.fromJson(Map<String, dynamic> json) =>
      MarketingCampaign(
        id: _string(json['id']),
        name: _string(json['name']),
        objective: _string(json['objective']),
        budget: _double(json['budget']),
        startDate: _dateOrNull(json['startDate']),
        endDate: _dateOrNull(json['endDate']),
        status: _enumValue(
          CampaignStatus.values,
          json['status'],
          CampaignStatus.planifiee,
        ),
        channels: _list(json['channels'])
            .map((item) => item.toString())
            .where((item) => item.isNotEmpty)
            .toList(),
        results: _string(json['results']),
        notes: _string(json['notes']),
        createdAt: _date(json['createdAt']),
        updatedAt: _date(json['updatedAt']),
      );
}

enum CommunicationChannelType {
  telephone,
  email,
  whatsapp,
  siteWeb,
  radio,
  television,
  affiches,
  reseauxSociaux,
  autre,
}

extension CommunicationChannelTypeX on CommunicationChannelType {
  String get label => switch (this) {
    CommunicationChannelType.telephone => 'Téléphone',
    CommunicationChannelType.email => 'E-mail',
    CommunicationChannelType.whatsapp => 'WhatsApp',
    CommunicationChannelType.siteWeb => 'Site web',
    CommunicationChannelType.radio => 'Radio',
    CommunicationChannelType.television => 'Télévision',
    CommunicationChannelType.affiches => 'Affiches & flyers',
    CommunicationChannelType.reseauxSociaux => 'Réseaux sociaux',
    CommunicationChannelType.autre => 'Autre',
  };
}

class CommunicationChannel {
  const CommunicationChannel({
    required this.id,
    required this.name,
    required this.type,
    this.value = '',
    this.responsible = '',
    this.active = true,
    this.notes = '',
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final CommunicationChannelType type;
  final String value;
  final String responsible;
  final bool active;
  final String notes;
  final DateTime createdAt;
  final DateTime updatedAt;

  CommunicationChannel copyWith({
    String? name,
    CommunicationChannelType? type,
    String? value,
    String? responsible,
    bool? active,
    String? notes,
    DateTime? updatedAt,
  }) {
    return CommunicationChannel(
      id: id,
      name: name ?? this.name,
      type: type ?? this.type,
      value: value ?? this.value,
      responsible: responsible ?? this.responsible,
      active: active ?? this.active,
      notes: notes ?? this.notes,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'type': type.name,
    'value': value,
    'responsible': responsible,
    'active': active,
    'notes': notes,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory CommunicationChannel.fromJson(Map<String, dynamic> json) =>
      CommunicationChannel(
        id: _string(json['id']),
        name: _string(json['name']),
        type: _enumValue(
          CommunicationChannelType.values,
          json['type'],
          CommunicationChannelType.autre,
        ),
        value: _string(json['value']),
        responsible: _string(json['responsible']),
        active: json['active'] == null ? true : _bool(json['active']),
        notes: _string(json['notes']),
        createdAt: _date(json['createdAt']),
        updatedAt: _date(json['updatedAt']),
      );
}
