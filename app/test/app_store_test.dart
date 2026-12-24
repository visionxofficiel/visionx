import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:visionx/core/access.dart';
import 'package:visionx/data/app_store.dart';
import 'package:visionx/models/models.dart';
import 'package:visionx/services/pdf_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppStore store;

  setUpAll(() async {
    await initializeDateFormatting('fr_FR');
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = await AppStore.load();
  });

  tearDown(() async {
    await store.flush();
    store.dispose();
  });

  group('Authentification & audit', () {
    test('les comptes de l’équipe peuvent se connecter', () async {
      expect(store.users.length, 5);
      expect(await store.login('dg', 'visionx'), isTrue);
      expect(store.currentUser?.role, UserRole.dg);
      expect(store.audits.first.module, 'Authentification');
      expect(store.audits.first.action, 'Connexion');
    });

    test('un mot de passe incorrect est refusé', () async {
      expect(await store.login('caisse', 'mauvais'), isFalse);
      expect(store.currentUser, isNull);
    });

    test('les actions métier sont journalisées', () async {
      await store.login('travaux', 'visionx');
      store.addClient(name: 'Client Audit');
      expect(
        store.audits.any(
          (entry) => entry.module == 'Clients' && entry.userName.isNotEmpty,
        ),
        isTrue,
      );
    });
  });

  group('Commandes, paiements et factures', () {
    test('un acompte met à jour le solde et la facture', () async {
      await store.login('caisse', 'visionx');
      final client = store.addClient(name: 'Kivu Média');
      final order = store.createOrder(
        clientId: client.id,
        clientName: client.name,
        lines: const [
          OrderLine(description: 'Affiche A3', quantity: 2, unitPrice: 15000),
        ],
      );
      expect(order.total, 30000);

      final payment = store.addPayment(
        sourceType: PaymentSource.commande,
        sourceId: order.id,
        amount: 10000,
        method: PaymentMethod.especes,
        label: 'Acompte',
      );
      expect(payment.amount, 10000);
      expect(store.paidFor(PaymentSource.commande, order.id), 10000);
      expect(store.remainingFor(PaymentSource.commande, order.id), 20000);

      expect(
        () => store.addPayment(
          sourceType: PaymentSource.commande,
          sourceId: order.id,
          amount: 25000,
          method: PaymentMethod.especes,
          label: 'Trop-perçu',
        ),
        throwsStateError,
      );

      final invoice = store.ensureOrderInvoice(order.id);
      expect(invoice.total, 30000);
      expect(store.invoicePaidAmount(invoice), 10000);
      expect(store.invoiceBalance(invoice), 20000);
      expect(store.totalReceivables, 20000);
    });

    test('les paiements divers sont libres mais tracés', () async {
      await store.login('caisse', 'visionx');
      final payment = store.addPayment(
        sourceType: PaymentSource.divers,
        amount: 7500,
        method: PaymentMethod.mobileMoney,
        label: 'Vente de brouillon',
      );
      expect(payment.sourceId, isNull);
      expect(store.revenueToday, 7500);
      expect(store.audits.first.module, 'Caisse');
    });

    test('une facture existante n’est pas dupliquée', () async {
      await store.login('caisse', 'visionx');
      final order = store.createOrder(
        clientName: 'Client Facture',
        lines: const [
          OrderLine(description: 'Reliure', quantity: 1, unitPrice: 5000),
        ],
      );
      final first = store.ensureOrderInvoice(order.id);
      final second = store.ensureOrderInvoice(order.id);
      expect(first.id, second.id);
      expect(store.invoices.length, 1);
    });
  });

  group('Stock & ventes', () {
    test('une vente diminue le stock et crée un encaissement', () async {
      await store.login('caisse', 'visionx');
      final product = store.addProduct(
        name: 'Clé USB 32 Go',
        category: ProductCategory.accessoires,
        unit: 'pièce',
        purchasePrice: 3000,
        price: 5000,
        stock: 5,
      );
      final sale = store.createSale(
        quantities: {product.id: 2},
        method: PaymentMethod.especes,
      );
      expect(sale.total, 10000);
      expect(store.productById(product.id)?.stock, 3);
      expect(store.paidFor(PaymentSource.vente, sale.id), 10000);
      expect(store.sales.length, 1);
    });

    test('une vente supérieure au stock est refusée', () async {
      await store.login('caisse', 'visionx');
      final product = store.addProduct(
        name: 'Câble HDMI',
        category: ProductCategory.accessoires,
        unit: 'pièce',
        purchasePrice: 2000,
        price: 4500,
        stock: 2,
      );
      expect(
        () => store.createSale(
          quantities: {product.id: 3},
          method: PaymentMethod.carte,
        ),
        throwsStateError,
      );
      expect(store.productById(product.id)?.stock, 2);
      expect(store.sales, isEmpty);
    });

    test('annuler une vente restaure le stock et retire le paiement', () async {
      await store.login('caisse', 'visionx');
      final product = store.addProduct(
        name: 'Souris USB',
        category: ProductCategory.accessoires,
        unit: 'pièce',
        purchasePrice: 4000,
        price: 7000,
        stock: 4,
      );
      final sale = store.createSale(
        quantities: {product.id: 1},
        method: PaymentMethod.especes,
      );
      expect(store.productById(product.id)?.stock, 3);
      store.cancelSale(sale.id, reason: 'Erreur de saisie');
      expect(store.productById(product.id)?.stock, 4);
      expect(store.payments.where((p) => p.sourceId == sale.id), isEmpty);
      expect(store.saleById(sale.id)?.cancelled, isTrue);
    });
  });

  group('Caisse', () {
    test('la clôture calcule le théorique et l’écart', () async {
      await store.login('caisse', 'visionx');
      store.addPayment(
        sourceType: PaymentSource.divers,
        amount: 20000,
        method: PaymentMethod.especes,
        label: 'Encaissement comptoir',
      );
      store.addExpense(
        label: 'Transport coursier',
        category: ExpenseCategory.transport,
        amount: 5000,
      );

      final closure = store.createCashClosure(
        openingFloat: 10000,
        counted: 25000,
        note: 'Comptage du soir',
      );
      expect(closure.cashIn, 20000);
      expect(closure.cashOut, 5000);
      expect(closure.theoretical, 25000);
      expect(closure.difference, 0);
      expect(store.closures.length, 1);
      expect(store.suggestedOpeningFloat, 25000);
      expect(store.audits.any((entry) => entry.module == 'Caisse'), isTrue);
    });
  });

  group('Cloisonnement des accès', () {
    test('chaque rôle ne voit que ses modules', () async {
      await store.login('caisse', 'visionx');
      expect(store.can(AppModule.cash), isTrue);
      expect(store.can(AppModule.projects), isFalse);
      expect(store.can(AppModule.marketing), isFalse);

      await store.logout();
      await store.login('travaux', 'visionx');
      expect(store.can(AppModule.projects), isTrue);
      expect(store.can(AppModule.marketing), isTrue);
      expect(store.can(AppModule.cash), isFalse);

      await store.logout();
      await store.login('communication', 'visionx');
      expect(store.can(AppModule.marketing), isTrue);
      expect(store.can(AppModule.orders), isFalse);
      expect(store.can(AppModule.catalog), isFalse);
    });

    test('le journal reste limité à ses propres actions hors DG', () async {
      await store.login('caisse', 'visionx');
      store.addClient(name: 'Client caisse');
      expect(
        store.visibleAudits.every((entry) => entry.userName == 'Caissier'),
        isTrue,
      );
      final caisseAudits = store.visibleAudits.length;

      await store.logout();
      await store.login('travaux', 'visionx');
      store.addClient(name: 'Client travaux');
      expect(
        store.visibleAudits.every(
          (entry) => entry.userName == 'Chef des travaux',
        ),
        isTrue,
      );
      expect(
        store.visibleAudits.any(
          (entry) => entry.details.contains('Client caisse'),
        ),
        isFalse,
      );

      await store.logout();
      await store.login('dg', 'visionx');
      expect(store.visibleAudits.length, greaterThan(caisseAudits));
      expect(
        store.visibleAudits.any(
          (entry) => entry.details.contains('Client caisse'),
        ),
        isTrue,
      );
    });

    test('un non-DG ne modifie que sa propre fiche', () async {
      await store.login('caisse', 'visionx');
      final me = store.currentUser!;
      final other = store.users.firstWhere((user) => user.id != me.id);
      expect(
        () => store.updateUser(other.copyWith(name: 'Modifié')),
        throwsStateError,
      );
      store.updateUser(me.copyWith(name: 'Caissier test'));
      expect(store.currentUser?.name, 'Caissier test');
    });

    test('le marketing est réservé aux rôles autorisés', () async {
      await store.login('communication', 'visionx');
      final account = store.addSocialAccount(
        platform: SocialPlatform.facebook,
        accountName: 'Page VisionX',
        pageName: 'VisionX Officiel',
        status: SocialAccountStatus.connecte,
      );
      expect(
        store.visibleSocialAccounts.any((item) => item.id == account.id),
        isTrue,
      );
      expect(
        store.visibleAudits.any((entry) => entry.module == 'Marketing'),
        isTrue,
      );

      await store.logout();
      await store.login('caisse', 'visionx');
      expect(
        () => store.addSocialAccount(
          platform: SocialPlatform.instagram,
          accountName: 'Compte interdit',
        ),
        throwsStateError,
      );
    });
  });

  group('Personnel & cartes de membre', () {
    test('la fiche membre conserve la photo et génère une carte PDF', () async {
      await store.login('dg', 'visionx');
      final photoData =
          'data:image/png;base64,${base64Encode(File('assets/visionx-mark.png').readAsBytesSync())}';
      final created = store.addUser(
        name: 'Vincent CIZUNGU',
        username: 'vincent',
        password: 'visionx',
        role: UserRole.chefTravaux,
        phone: '+243 898 295 448',
        jobTitle: 'Chef des Projets et Caisse',
        department: 'Projets & Finance',
        photoData: photoData,
      );
      expect(created.matricule, matches(RegExp(r'^VX-\d{4}-\d{3}$')));
      expect(created.photoData, photoData);
      expect(created.jobTitle, 'Chef des Projets et Caisse');

      final replacement = store.updateUser(
        created.copyWith(
          photoData: photoData,
          department: 'Projets & Finance',
        ),
      );
      expect(replacement.photoData, photoData);
      final otherMatricule = store.users
          .firstWhere((user) => user.id != replacement.id)
          .matricule;
      expect(
        () => store.updateUser(
          replacement.copyWith(matricule: otherMatricule),
        ),
        throwsStateError,
      );

      final card = await PdfService.buildMemberCard(
        user: replacement,
        settings: store.settings,
        issuedAt: DateTime(2026, 12, 11),
      );
      expect(card.length, greaterThan(1000));
      expect(String.fromCharCodes(card.take(4)), '%PDF');

      store.logMemberCardGeneration(replacement);
      expect(
        store.audits.any(
          (entry) =>
              entry.module == 'Personnel' &&
              entry.action == 'Carte de membre' &&
              entry.details.contains(replacement.matricule),
        ),
        isTrue,
      );
    });
  });

  group('Formations & brevets', () {
    test('le brevet exige la note, la présence et le paiement', () async {
      await store.login('dg', 'visionx');
      final training = store.addTraining(
        title: 'Bureautique certifiante',
        category: TrainingCategory.bureautique,
        trainer: 'Formateur Test',
        fee: 50000,
        capacity: 12,
        durationHours: 40,
        program: 'Word, Excel et correspondance professionnelle',
        passMark: 12,
        attendanceRequired: 80,
        requirePaymentForCertificate: true,
        signatoryName: 'Ir Vincent',
        certificateSection: 'Technique',
        certificateOption: 'Bureautique',
        certificateCity: 'Bukavu',
        counterSignatoryName: 'Responsable Pédagogique',
        counterSignatoryTitle: 'Responsable Pédagogique',
      );
      final photoData =
          'data:image/png;base64,${base64Encode(File('assets/visionx-mark.png').readAsBytesSync())}';
      final enrollment = store.enrollStudent(
        trainingId: training.id,
        studentName: 'Apprenant Test',
        phone: '+243 900 000 000',
        email: 'apprenant@example.com',
        birthDate: DateTime(2000, 1, 2),
        birthPlace: 'Bukavu',
        gender: Gender.homme,
        address: 'Ibanda, Bukavu',
        idNumber: 'ID-123',
        photoData: photoData,
      );

      expect(enrollment.registrationNumber, startsWith('INS-'));
      expect(enrollment.photoData, photoData);
      expect(store.certificateBlocker(enrollment), contains('Note finale'));
      expect(store.canIssueCertificate(enrollment), isFalse);

      store.updateEnrollment(
        enrollment.copyWith(score: 11, attendancePercent: 90),
      );
      var updated = store.enrollmentById(enrollment.id)!;
      expect(store.certificateBlocker(updated), contains('Note insuffisante'));

      store.updateEnrollment(
        updated.copyWith(score: 14, attendancePercent: 70),
      );
      updated = store.enrollmentById(enrollment.id)!;
      expect(store.certificateBlocker(updated), contains('Présence'));

      store.updateEnrollment(
        updated.copyWith(score: 14, attendancePercent: 90),
      );
      updated = store.enrollmentById(enrollment.id)!;
      expect(store.certificateBlocker(updated), contains('Solde restant'));

      store.addPayment(
        sourceType: PaymentSource.formation,
        sourceId: enrollment.id,
        clientName: enrollment.studentName,
        label: 'Frais de formation',
        amount: 50000,
        method: PaymentMethod.especes,
      );
      updated = store.enrollmentById(enrollment.id)!;
      expect(store.certificateBlocker(updated), isNull);
      expect(store.canIssueCertificate(updated), isTrue);

      final certificate = store.issueCertificate(
        enrollmentId: enrollment.id,
        issuedBy: 'Direction générale',
      );
      expect(certificate.number, startsWith('VX-BREVET-'));
      expect(certificate.code.length, 10);
      expect(certificate.mention, 'Bien');
      expect(certificate.attendancePercent, 90);
      expect(
        store.enrollmentById(enrollment.id)!.status,
        EnrollmentStatus.certifie,
      );
      expect(
        store.audits.any((entry) => entry.action == 'Délivrance brevet'),
        isTrue,
      );
      expect(
        store.certificateByCode(certificate.code)?.number,
        certificate.number,
      );
      final pdf = await PdfService.buildCertificate(
        enrollment: store.enrollmentById(enrollment.id)!,
        training: training,
        certificate: certificate,
        settings: store.settings,
      );
      expect(pdf.length, greaterThan(1000));
      expect(String.fromCharCodes(pdf.take(4)), '%PDF');
      expect(
        () => store.issueCertificate(enrollmentId: enrollment.id),
        throwsStateError,
      );
      expect(store.deleteEnrollment(enrollment.id), isFalse);
    });

    test('la révocation conserve le brevet et journalise le motif', () async {
      await store.login('dg', 'visionx');
      final training = store.addTraining(
        title: 'Anglais professionnel',
        category: TrainingCategory.anglais,
        fee: 0,
        passMark: 10,
        attendanceRequired: 50,
        requirePaymentForCertificate: false,
      );
      final enrollment = store.enrollStudent(
        trainingId: training.id,
        studentName: 'Apprenante Test',
        birthDate: DateTime(1999, 5, 6),
        birthPlace: 'Goma',
        gender: Gender.femme,
      );
      store.updateEnrollment(
        enrollment.copyWith(score: 17, attendancePercent: 95),
      );
      final certificate = store.issueCertificate(
        enrollmentId: enrollment.id,
        issuedBy: 'Direction générale',
      );

      store.revokeCertificate(enrollment.id, reason: 'Erreur de dossier');

      final updated = store.enrollmentById(enrollment.id)!;
      expect(updated.status, EnrollmentStatus.termine);
      expect(updated.certificate?.revoked, isTrue);
      expect(updated.certificate?.revokedReason, 'Erreur de dossier');
      expect(store.certificateByCode(certificate.code)?.revoked, isTrue);
      expect(store.certificatesRevokedCount, 1);
      expect(
        store.audits.any(
          (entry) =>
              entry.action == 'Révocation brevet' &&
              entry.details.contains('Erreur de dossier'),
        ),
        isTrue,
      );
    });
  });

  group('Données', () {
    test('la sauvegarde peut être restaurée', () async {
      await store.login('dg', 'visionx');
      final raw = store.exportBackup();
      store.addClient(name: 'Client temporaire');
      expect(
        store.clients.any((client) => client.name == 'Client temporaire'),
        isTrue,
      );

      await store.importBackup(raw);
      expect(
        store.clients.any((client) => client.name == 'Client temporaire'),
        isFalse,
      );
      expect(store.currentUser, isNull);
      expect(store.users.length, 5);
    });

    test('la démonstration ne se charge qu’une fois', () async {
      await store.login('dg', 'visionx');
      final before = store.orders.length;
      expect(store.loadDemoData(), isTrue);
      expect(store.orders.length, greaterThan(before));
      expect(store.loadDemoData(), isFalse);
      expect(store.settings.demoLoaded, isTrue);
    });

    test('la réinitialisation des opérations conserve les comptes', () async {
      await store.login('dg', 'visionx');
      store.addClient(name: 'À supprimer');
      final users = store.users.length;
      store.resetOperations();
      expect(store.clients, isEmpty);
      expect(store.orders, isEmpty);
      expect(store.users.length, users);
      expect(store.services, isNotEmpty);
    });
  });
}
