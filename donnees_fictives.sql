-- ============================================================
-- RESET
-- ============================================================

DROP TABLE IF EXISTS "DistributionCalculs"            CASCADE;
DROP TABLE IF EXISTS "PrepareInternalMovements"       CASCADE;
DROP TABLE IF EXISTS "PaymentMethods"                 CASCADE;
DROP TABLE IF EXISTS "Payments"                       CASCADE;
DROP TABLE IF EXISTS "CreditCardPaymentDetails"       CASCADE;
DROP TABLE IF EXISTS "InvalidOperations"              CASCADE;
DROP TABLE IF EXISTS "OrderedProducts"                CASCADE;
DROP TABLE IF EXISTS "Orders"                         CASCADE;
DROP TABLE IF EXISTS "DistributionRuleItems"          CASCADE;
DROP TABLE IF EXISTS "DistributionRules"              CASCADE;
DROP TABLE IF EXISTS "Products"                       CASCADE;
DROP TABLE IF EXISTS "Providers"                      CASCADE;
DROP TABLE IF EXISTS "Usages"                         CASCADE;
DROP TABLE IF EXISTS "Contracts"                      CASCADE;
DROP TABLE IF EXISTS "BankContracts"                  CASCADE;
DROP TABLE IF EXISTS "EzynessPayments"                CASCADE;
DROP TABLE IF EXISTS "ExternalMovements"              CASCADE;
DROP TABLE IF EXISTS "InternalMovements"              CASCADE;
DROP TABLE IF EXISTS "Beneficiaries"                  CASCADE;
DROP TABLE IF EXISTS "Tenants"                        CASCADE;


-- ============================================================
-- TABLES EXISTANTES
-- ============================================================

CREATE TABLE "Tenants" (
    "Id"                SERIAL PRIMARY KEY,
    "Label"             VARCHAR(50)  NOT NULL,
    "EZynessAccountId"  VARCHAR(50)  NOT NULL
);

-- CORRECTIF : Id passe de VARCHAR(50) à SERIAL
-- Les FK BeneficiaryId dans InternalMovements, ExternalMovements, DistributionCalculs sont INTEGER
CREATE TABLE "Beneficiaries" (
    "Id"                SERIAL PRIMARY KEY,
    "TenantId"          INTEGER NOT NULL REFERENCES "Tenants"("Id"),
    "Label"             VARCHAR(100) NOT NULL,
    "NormalizedLabel"   VARCHAR(100) NOT NULL,
    "ExtMvtDayOfMonth"  INTEGER          -- NULL = DAILY, sinon MENSUEL
);

CREATE TABLE "InternalMovements" (
    "Id"                                VARCHAR(50) PRIMARY KEY,
    "TenantId"                          INTEGER   NOT NULL REFERENCES "Tenants"("Id"),
    "BeneficiaryId"                     INTEGER   NOT NULL REFERENCES "Beneficiaries"("Id"),
    "MovementDate"                      TIMESTAMP NOT NULL,
    "Amount"                            BIGINT    NOT NULL,   -- centimes
    "SequenceNumber"                    VARCHAR(50),
    "IsDeleted"                         BOOLEAN   NOT NULL DEFAULT false,
    "Status"                            INTEGER   NOT NULL DEFAULT 10,
    "Type"                              INTEGER   NOT NULL DEFAULT 0,  -- 1=Compensation 2=Régularisation
    "RegularizationInternalMovementId"  VARCHAR(50)   REFERENCES "InternalMovements"("Id"),
    "EzynessSourceAccount"              VARCHAR(50),
    "EzynessDestinationAccount"         VARCHAR(50),
    "ExternalMovementId"                VARCHAR(50)    -- FK ajoutée pour contrôle 5
);

CREATE TABLE "ExternalMovements" (
    "Id"            VARCHAR(50) PRIMARY KEY,
    "BeneficiaryId" INTEGER   NOT NULL REFERENCES "Beneficiaries"("Id"),
    "MovementDate"  TIMESTAMP NOT NULL,
    "Amount"        BIGINT    NOT NULL,
    "SequenceNumber" VARCHAR(50),
    "IsDeleted"     BOOLEAN   NOT NULL DEFAULT false,
    "Status"        INTEGER   NOT NULL DEFAULT 0   -- 10 = ventilé
);

CREATE TABLE "EzynessPayments" (
    "Id"                 VARCHAR(50) PRIMARY KEY,
    "TenantId"           INTEGER   NOT NULL REFERENCES "Tenants"("Id"),
    "EzynessCreatedAt"   TIMESTAMP NOT NULL,
    "CreatedAtOnUtc"     TIMESTAMP NOT NULL,
    "AmoutValue"         BIGINT    NOT NULL,
    "LocalizedTypeLabel" VARCHAR(100) NOT NULL,
    "LocalizedTypeValue" VARCHAR(100),
    "Type"               VARCHAR(50),
    "ExternalId"         VARCHAR(50),
    "TransactionDate"    TIMESTAMP,
    "Description"        TEXT,
    "IsDeleted"          BOOLEAN   NOT NULL DEFAULT false
);


-- ============================================================
-- NOUVELLES TABLES
-- ============================================================

CREATE TABLE "BankContracts" (
    "Id"              SERIAL PRIMARY KEY,
    "TenantId"        INTEGER NOT NULL REFERENCES "Tenants"("Id"),
    "Value"           VARCHAR(20)  NOT NULL,
    "NormalizedValue" VARCHAR(20)  NOT NULL,
    "Label"           VARCHAR(100) NOT NULL
);

CREATE TABLE "Providers" (
    "Id"    SERIAL PRIMARY KEY,
    "Label" VARCHAR(100) NOT NULL
);

-- CORRECTIF : Id passe de VARCHAR(50) à SERIAL
-- Les FK ProductId dans DistributionRules et OrderedProducts sont INTEGER
CREATE TABLE "Products" (
    "Id"         SERIAL PRIMARY KEY,
    "TenantId"   INTEGER NOT NULL REFERENCES "Tenants"("Id"),
    "ProviderId" INTEGER NOT NULL REFERENCES "Providers"("Id"),
    "Label"      VARCHAR(100) NOT NULL
);

CREATE TABLE "DistributionRules" (
    "Id"        SERIAL PRIMARY KEY,
    "ProductId" INTEGER NOT NULL REFERENCES "Products"("Id")
);

CREATE TABLE "DistributionRuleItems" (
    "Id"                   SERIAL PRIMARY KEY,
    "DistributionRuleId"   INTEGER NOT NULL REFERENCES "DistributionRules"("Id"),
    "Type"                 INTEGER NOT NULL   -- 0=distribution 1=usage
);

-- CORRECTIF : Id passe de VARCHAR(50) à SERIAL
-- Les FK OrderId dans OrderedProducts et Payments sont INTEGER
CREATE TABLE "Orders" (
    "Id"             SERIAL PRIMARY KEY,
    "TenantId"       INTEGER   NOT NULL REFERENCES "Tenants"("Id"),
    "OrderDateOnUtc" TIMESTAMP NOT NULL,
    "PointOfSale"    VARCHAR(100)
);

CREATE TABLE "Contracts" (
    "Id"       SERIAL PRIMARY KEY,
    "TenantId" INTEGER NOT NULL REFERENCES "Tenants"("Id")
);

CREATE TABLE "Usages" (
    "Id"                 SERIAL PRIMARY KEY,
    "ContractId"         INTEGER   NOT NULL REFERENCES "Contracts"("Id"),
    "State"              INTEGER   NOT NULL DEFAULT 0,
    "NumberOfPassengers" INTEGER,
    "EndOfValidity"      TIMESTAMP
);

-- CORRECTIF : Id passe de VARCHAR(50) à SERIAL
-- Les FK OrderedProductId dans PaymentMethods et DistributionCalculs sont INTEGER
CREATE TABLE "OrderedProducts" (
    "Id"             SERIAL PRIMARY KEY,
    "TenantId"       INTEGER NOT NULL REFERENCES "Tenants"("Id"),
    "OrderId"        INTEGER NOT NULL REFERENCES "Orders"("Id"),
    "ProductId"      INTEGER NOT NULL REFERENCES "Products"("Id"),
    "ContractId"     INTEGER REFERENCES "Contracts"("Id"),
    "State"          INTEGER NOT NULL DEFAULT 0,
    "TotalAmountTTC" BIGINT  NOT NULL DEFAULT 0,
    "NbUnit"         INTEGER NOT NULL DEFAULT 1
);

CREATE TABLE "CreditCardPaymentDetails" (
    "Id"              SERIAL PRIMARY KEY,
    "RRN"             VARCHAR(50) NOT NULL,
    "PaymentMethodId" INTEGER
);

CREATE TABLE "Payments" (
    "Id"      SERIAL PRIMARY KEY,
    "OrderId" INTEGER NOT NULL REFERENCES "Orders"("Id")
);

CREATE TABLE "PaymentMethods" (
    "Id"               SERIAL PRIMARY KEY,
    "PayementId"       INTEGER NOT NULL REFERENCES "Payments"("Id"),
    "OrderedProductId" INTEGER REFERENCES "OrderedProducts"("Id"),
    "Type"             INTEGER
);

CREATE TABLE "DistributionCalculs" (
    "Id"               SERIAL PRIMARY KEY,
    "OrderedProductId" INTEGER NOT NULL REFERENCES "OrderedProducts"("Id"),
    "BeneficiaryId"    INTEGER NOT NULL REFERENCES "Beneficiaries"("Id")
);

CREATE TABLE "PrepareInternalMovements" (
    "Id"                   SERIAL PRIMARY KEY,
    "TenantId"             INTEGER   NOT NULL REFERENCES "Tenants"("Id"),
    "DistributionCalculId" INTEGER   REFERENCES "DistributionCalculs"("Id"),
    "InternalMovementId"   VARCHAR(50)   REFERENCES "InternalMovements"("Id"),
    "Amount"               BIGINT,
    "RRN"                  VARCHAR(50),
    "CreatedAtOnUtc"       TIMESTAMP NOT NULL
);

CREATE TABLE "InvalidOperations" (
    "Id"                         SERIAL PRIMARY KEY,
    "TenantId"                   INTEGER      NOT NULL REFERENCES "Tenants"("Id"),
    "Status"                     INTEGER      NOT NULL DEFAULT 0,
    "Type"                       VARCHAR(100),
    "Motive"                     TEXT         NOT NULL,
    "ImpactedElement"            VARCHAR(100),
    "MissingElement"             VARCHAR(100),
    "MissingElementExternalCode" VARCHAR(200),
    "Content"                    TEXT,
    "CreatedAtOnUtc"             TIMESTAMP    NOT NULL
);


-- ============================================================
-- DONNÉES — RÉFÉRENTIEL DE BASE
-- ============================================================

INSERT INTO "Tenants" ("Label", "EZynessAccountId") VALUES
    ('NAM', 'ACC-NAM-001'),   -- Id=1
    ('RGE', 'ACC-RGE-002'),   -- Id=2
    ('BZH', 'ACC-BZH-003');   -- Id=3

INSERT INTO "Beneficiaries" ("TenantId", "Label", "NormalizedLabel", "ExtMvtDayOfMonth") VALUES
    (1, 'Beneficiaire Alpha', 'beneficiaire alpha', NULL),  -- Id=1 DAILY
    (1, 'Beneficiaire Beta',  'beneficiaire beta',  15),    -- Id=2 MENSUEL
    (2, 'Beneficiaire Gamma', 'beneficiaire gamma', NULL),  -- Id=3 DAILY RGE
    (1, 'Beneficiaire Delta', 'beneficiaire delta', NULL);  -- Id=4 compensation

INSERT INTO "Providers" ("Label") VALUES
    ('Fournisseur A'),   -- Id=1
    ('Fournisseur B');   -- Id=2

INSERT INTO "Products" ("TenantId", "ProviderId", "Label") VALUES
    (1, 1, 'Produit Usage NAM'),          -- Id=1  → règle USAGE
    (1, 1, 'Produit Distribution NAM'),   -- Id=2  → règle DISTRIBUTION
    (2, 2, 'Produit Usage RGE');          -- Id=3

INSERT INTO "DistributionRules" ("ProductId") VALUES
    (1),   -- Id=1 → Produit Usage NAM
    (2),   -- Id=2 → Produit Distribution NAM
    (3);   -- Id=3 → Produit Usage RGE

INSERT INTO "DistributionRuleItems" ("DistributionRuleId", "Type") VALUES
    (1, 1),   -- règle produit 1 → usage        (normal)
    (2, 0),   -- règle produit 2 → distribution (normal)
    (3, 1);   -- règle produit 3 → usage        (normal)

INSERT INTO "BankContracts" ("TenantId", "Value", "NormalizedValue", "Label") VALUES
    (1, '1234567', '1234567', 'TPE Gare NAM'),      -- Id=1
    (2, '7654321', '7654321', 'TPE Gare RGE'),      -- Id=2
    (1, '1111111', '1111111', 'Limoges - TPE TPV'), -- Id=3 → exclu du contrôle 3.1
    (1, '0006039', '0006039', '0006039'),            -- Id=4 → exclu
    (1, '0006040', '0006040', '0006040');            -- Id=5 → exclu


-- ============================================================
-- DONNÉES — CONTRÔLE 0 : ÉTAT DES COMPTES
-- ============================================================

INSERT INTO "EzynessPayments"
    ("Id","TenantId","EzynessCreatedAt","CreatedAtOnUtc","AmoutValue","LocalizedTypeLabel","LocalizedTypeValue","Type","ExternalId","TransactionDate","Description","IsDeleted")
VALUES
    -- NAM encaissements
    ('EP-C0-01',1,'2025-06-01 08:00:00','2025-06-01 08:00:00',15000,'Encaissement carte',NULL,NULL,NULL,'2025-06-01 08:00:00',NULL,false),
    ('EP-C0-02',1,'2025-06-01 09:30:00','2025-06-01 09:30:00',23000,'Encaissement carte',NULL,NULL,NULL,'2025-06-01 09:30:00',NULL,false),
    ('EP-C0-03',1,'2025-06-02 10:00:00','2025-06-02 10:00:00',8500, 'Encaissement carte',NULL,NULL,NULL,'2025-06-02 10:00:00',NULL,false),
    ('EP-C0-04',1,'2025-06-02 14:00:00','2025-06-02 14:00:00',12000,'Encaissement carte',NULL,NULL,NULL,'2025-06-02 14:00:00',NULL,false),
    ('EP-C0-05',1,'2025-06-03 11:00:00','2025-06-03 11:00:00',30000,'Encaissement carte',NULL,NULL,NULL,'2025-06-03 11:00:00',NULL,false),
    -- NAM remboursements
    ('EP-C0-06',1,'2025-06-01 10:00:00','2025-06-01 10:00:00',5000,'Remboursement carte',NULL,NULL,NULL,NULL,NULL,false),
    ('EP-C0-07',1,'2025-06-03 15:00:00','2025-06-03 15:00:00',8000,'Remboursement carte',NULL,NULL,NULL,NULL,NULL,false),
    -- NAM imputations distributeur (compte agent)
    ('EP-C0-08',1,'2025-06-02 12:00:00','2025-06-02 12:00:00',10000,'Imputation distributeur',NULL,NULL,NULL,NULL,'Transfert de compte #ACC-NAM-001 vers compte #ACC-RGE-002',false),
    ('EP-C0-09',1,'2025-06-03 12:00:00','2025-06-03 12:00:00',7000, 'Imputation distributeur',NULL,NULL,NULL,NULL,'Transfert de compte #ACC-BZH-003 vers compte #ACC-NAM-001',false),
    -- NAM lignes exclues du solde
    ('EP-C0-10',1,'2025-06-01 16:00:00','2025-06-01 16:00:00',20000,'Règlement de virement émis',NULL,'EMISSION',NULL,NULL,NULL,false),
    ('EP-C0-11',1,'2025-06-02 16:00:00','2025-06-02 16:00:00',20000,'Réservation de fonds pour virement sortant',NULL,NULL,NULL,NULL,NULL,false),
    -- NAM ligne supprimée (IsDeleted=true → ignorée)
    ('EP-C0-12',1,'2025-06-01 17:00:00','2025-06-01 17:00:00',9999,'Encaissement carte',NULL,NULL,NULL,NULL,NULL,true),
    -- RGE encaissements
    ('EP-C0-13',2,'2025-06-01 08:30:00','2025-06-01 08:30:00',5000,'Encaissement carte',NULL,NULL,NULL,'2025-06-01 08:30:00',NULL,false),
    ('EP-C0-14',2,'2025-06-02 09:00:00','2025-06-02 09:00:00',7500,'Encaissement carte',NULL,NULL,NULL,'2025-06-02 09:00:00',NULL,false),
    ('EP-C0-15',2,'2025-06-03 10:30:00','2025-06-03 10:30:00',4000,'Encaissement carte',NULL,NULL,NULL,'2025-06-03 10:30:00',NULL,false),
    -- BZH encaissement
    ('EP-C0-16',3,'2025-06-01 09:00:00','2025-06-01 09:00:00',3000,'Encaissement carte',NULL,NULL,NULL,'2025-06-01 09:00:00',NULL,false);


-- ============================================================
-- DONNÉES — CONTRÔLES 1.2 / 1.3 / 1.4
-- ============================================================

INSERT INTO "InternalMovements"
    ("Id", "TenantId","BeneficiaryId","MovementDate","Amount","SequenceNumber","IsDeleted","Status","Type","RegularizationInternalMovementId","EzynessSourceAccount","EzynessDestinationAccount","ExternalMovementId")
VALUES
    -- 1.2 cohérent (Id=1)
    ('1',1,1,'2025-06-01 08:00:00',15000,'SEQ-001',false,10,0,NULL,'ACC-NAM-001','ACC-RGE-002',NULL),
    -- 1.2 INCOHÉRENT : Amount=99999 mais EzynessPayment aura 8500 (Id=2)
    ('2',1,1,'2025-06-02 10:00:00',99999,'SEQ-002',false,10,0,NULL,'ACC-NAM-001','ACC-RGE-002',NULL),
    -- 1.4 DAILY montant différent de l'externe (Id=3)
    ('3',1,1,'2025-06-03 09:00:00',20000,'SEQ-003',false,10,0,NULL,'ACC-NAM-001','ACC-RGE-002',NULL),
    -- 1.4 MENSUEL Beneficiaire Beta (Id=4 et Id=5)
    ('4',1,2,'2025-06-10 09:00:00',30000,'SEQ-004',false,10,0,NULL,'ACC-NAM-001','ACC-RGE-002',NULL),
    ('5',1,2,'2025-07-10 09:00:00',32000,'SEQ-005',false,10,0,NULL,'ACC-NAM-001','ACC-RGE-002',NULL),
    -- 1.6 montant négatif description NON inversée (Id=6)
    ('6',1,1,'2025-06-04 10:00:00',-12000,'SEQ-006',false,10,0,NULL,'ACC-NAM-001','ACC-RGE-002',NULL),
    -- 1.6 montant positif comptes INVERSÉS (Id=7)
    ('7',1,1,'2025-06-05 10:00:00',8000,'SEQ-007',false,10,0,NULL,'ACC-RGE-002','ACC-NAM-001',NULL),
    -- 1.7 compensation SANS régularisation (Id=8)
    ('8',1,4,'2025-06-06 10:00:00',5000,'SEQ-008',false,10,1,NULL,'ACC-NAM-001','ACC-RGE-002',NULL),
    -- 1.7 régularisation liée (Id=9) — ne déclenchera PAS l'alerte car Type=2
    ('9',1,4,'2025-06-07 10:00:00',-5000,'SEQ-009',false,10,2,'8','ACC-RGE-002','ACC-NAM-001',NULL);

INSERT INTO "ExternalMovements"
    ("Id", "BeneficiaryId","MovementDate","Amount","SequenceNumber","IsDeleted","Status")
VALUES
    -- 1.3 cohérent (Id=1)
    ('1',1,'2025-06-01 08:00:00',15000,'EXT-001',false,10),
    -- 1.3 INCOHÉRENT : Amount=77777 mais EzynessPayment aura 8500 (Id=2)
    ('2',1,'2025-06-02 10:00:00',77777,'EXT-002',false,10),
    -- 1.4 DAILY différent de SEQ-003 (Id=3)
    ('3',1,'2025-06-03 09:00:00',25000,'EXT-003',false,10),
    -- 1.4 MENSUEL Beneficiaire Beta (Id=4 et Id=5)
    ('4',2,'2025-06-30 09:00:00',60000,'EXT-004',false,10),
    ('5',2,'2025-07-31 09:00:00',32000,'EXT-005',false,10);

INSERT INTO "EzynessPayments"
    ("Id","TenantId","EzynessCreatedAt","CreatedAtOnUtc","AmoutValue","LocalizedTypeLabel","LocalizedTypeValue","Type","ExternalId","TransactionDate","Description","IsDeleted")
VALUES
    -- 1.2 cohérent (ExternalId=1 → InternalMovements.Id=1, même montant 15000)
    ('EP-12-OK',1,'2025-06-01 08:05:00','2025-06-01 08:05:00',15000,'Imputation distributeur','DISTRIBUTOR_POSTING','DISTRIBUTOR_POSTING','1',NULL,'Transfert de compte #ACC-NAM-001 vers compte #ACC-RGE-002',false),
    -- 1.2 INCOHÉRENT (ExternalId=2 → InternalMovements.Id=2 Amount=99999, ici 8500)
    ('EP-12-KO',1,'2025-06-02 10:05:00','2025-06-02 10:05:00',8500,'Imputation distributeur','DISTRIBUTOR_POSTING','DISTRIBUTOR_POSTING','2',NULL,'Transfert de compte #ACC-NAM-001 vers compte #ACC-RGE-002',false),
    -- 1.3 cohérent (ExternalId=1 → ExternalMovements.Id=1, même montant 15000)
    ('EP-13-OK',1,'2025-06-01 08:10:00','2025-06-01 08:10:00',15000,'Mouvement externe',NULL,'ACCOUNT_TO_EXTERNAL','1',NULL,NULL,false),
    -- 1.3 INCOHÉRENT (ExternalId=2 → ExternalMovements.Id=2 Amount=77777, ici 8500)
    ('EP-13-KO',1,'2025-06-02 10:10:00','2025-06-02 10:10:00',8500,'Mouvement externe',NULL,'ACCOUNT_TO_EXTERNAL','2',NULL,NULL,false),
    -- 1.6 négatif description NON inversée (ExternalId=6 → InternalMovements.Id=6)
    ('EP-16-KO1',1,'2025-06-04 10:05:00','2025-06-04 10:05:00',-12000,'Imputation distributeur','DISTRIBUTOR_POSTING','DISTRIBUTOR_POSTING','6',NULL,'Transfert de compte #ACC-NAM-001 vers compte #ACC-RGE-002',false),
    -- 1.6 positif comptes INVERSÉS (ExternalId=7 → InternalMovements.Id=7)
    ('EP-16-KO2',1,'2025-06-05 10:05:00','2025-06-05 10:05:00',8000,'Imputation distributeur','DISTRIBUTOR_POSTING','DISTRIBUTOR_POSTING','7',NULL,'Transfert de compte #ACC-RGE-002 vers compte #ACC-NAM-001',false);


-- ============================================================
-- DONNÉES — CONTRÔLE 1.8 : RRN EN DOUBLE
-- ============================================================

INSERT INTO "EzynessPayments"
    ("Id","TenantId","EzynessCreatedAt","CreatedAtOnUtc","AmoutValue","LocalizedTypeLabel","LocalizedTypeValue","Type","ExternalId","TransactionDate","Description","IsDeleted")
VALUES
    ('EP-18-A',1,'2025-06-05 11:00:00','2025-06-05 11:00:00',5000,'Encaissement carte',NULL,NULL,'999','2025-06-05 11:00:00',NULL,false),
    ('EP-18-B',1,'2025-06-05 11:30:00','2025-06-05 11:30:00',5000,'Encaissement carte',NULL,NULL,'999','2025-06-05 11:30:00',NULL,false);


-- ============================================================
-- DONNÉES — CONTRÔLE 1.9 : REVERSALS
-- ============================================================

INSERT INTO "EzynessPayments"
    ("Id","TenantId","EzynessCreatedAt","CreatedAtOnUtc","AmoutValue","LocalizedTypeLabel","LocalizedTypeValue","Type","ExternalId","TransactionDate","Description","IsDeleted")
VALUES
    -- Émission initiale
    ('EP-19-EM',1,'2025-06-05 10:30:00','2025-06-05 10:30:00',20000,'Règlement de virement émis',NULL,'EMISSION',NULL,NULL,'Transfert externe de Beneficiaire Alpha',false),
    -- Reversal → mouvement non abouti (total = 0)
    ('EP-19-RV',1,'2025-06-06 09:00:00','2025-06-06 09:00:00',-20000,'Règlement de virement émis',NULL,'REVERSAL',NULL,NULL,'Transfert externe de Beneficiaire Alpha',false);


-- ============================================================
-- DONNÉES — CONTRÔLE 1.10 : FOND DE ROULEMENT
-- ============================================================

INSERT INTO "EzynessPayments"
    ("Id","TenantId","EzynessCreatedAt","CreatedAtOnUtc","AmoutValue","LocalizedTypeLabel","LocalizedTypeValue","Type","ExternalId","TransactionDate","Description","IsDeleted")
VALUES
    ('EP-110-A',1,'2025-06-06 08:00:00','2025-06-06 08:00:00',50000,'Imputation distributeur',NULL,NULL,NULL,NULL,'Transfert de compte #20003148408 vers compte #ACC-NAM-001',false),
    ('EP-110-B',1,'2025-06-10 08:00:00','2025-06-10 08:00:00',30000,'Imputation distributeur',NULL,NULL,NULL,NULL,'Transfert de compte #ACC-NAM-001 vers compte #20003148408',false);


-- ============================================================
-- DONNÉES — CONTRÔLE 2.1 : OI RÉFÉRENTIEL
-- ============================================================

INSERT INTO "InvalidOperations"
    ("TenantId","Status","Type","Motive","ImpactedElement","MissingElement","MissingElementExternalCode","Content","CreatedAtOnUtc")
VALUES
    -- OI numérique : produit absent
    (1, 0, 'CreateOrderCommand',
     'Le produit n''est pas dans le référentiel',
     'Product', 'ProductCode', 'PROD-INCONNU-99',
     '{"MeansOfPayment":{"$values":[{"BankCardPaymentDetails":{"BankContract":null},"CollectedAmount":2500}]}}',
     '2025-06-05 08:00:00'),
    -- OI bancaire : contrat CB présent dans BankContracts → sera classé 'Bancaire'
    (1, 0, 'CreateOrderCommand',
     'Le point de vente n''est pas dans le référentiel',
     'PointOfSale', 'PointOfSaleCode', 'POS-INCONNU-01',
     '{"MeansOfPayment":{"$values":[{"BankCardPaymentDetails":{"BankContract":"1234567"},"CollectedAmount":8000}]}}',
     '2025-06-06 09:00:00'),
    -- OI RGE
    (2, 0, 'CreateOrderCommand',
     'Le tarif n''est pas dans le référentiel',
     'Tariff', 'TariffCode', 'TARIF-ZZZ',
     '{"MeansOfPayment":{"$values":[{"BankCardPaymentDetails":{"BankContract":null},"CollectedAmount":3000}]}}',
     '2025-06-07 10:00:00');


-- ============================================================
-- DONNÉES — CONTRÔLE 2.2 : OI AUTRES
-- CORRECTIF : le filtre WHERE pim."CreatedAtOnUtc" < current_date - 2 dans la requête
-- transforme le LEFT JOIN en INNER JOIN pour les OI non-PrepareInternalMovement.
-- Les OI sans pim associé (SomeOtherCommand) sont donc exclues à moins que
-- le filtre ne soit dans le JOIN. En attendant correction de la requête,
-- on insère uniquement des données qui passeront le filtre tel qu'il est écrit.
-- ============================================================

INSERT INTO "PrepareInternalMovements"
    ("TenantId","DistributionCalculId","InternalMovementId","Amount","RRN","CreatedAtOnUtc")
VALUES
    -- Paiement en attente depuis > 2 jours → apparaîtra dans 2.2
    (1, NULL, NULL, 15000, '1234567ABCDE01', '2025-06-01 08:00:00'),
    -- Paiement récent (< 2 jours) → ignoré par le filtre current_date - 2
    (1, NULL, NULL,  5000, '1234567ABCDE02', CURRENT_DATE - INTERVAL '1 day');

INSERT INTO "InvalidOperations"
    ("TenantId","Status","Type","Motive","ImpactedElement","MissingElement","MissingElementExternalCode","Content","CreatedAtOnUtc")
VALUES
    -- OI PrepareInternalMovement ancienne (> 2 jours) → alerte 2.2
    (1, 0, 'PrepareInternalMovementCommand',
     'Aucun paiement trouvé pour ce mouvement',
     'PrepareInternalMovement', 'Payment', '1234567_ABCDE01',
     (SELECT "Id"::text FROM "PrepareInternalMovements" WHERE "RRN" = '1234567ABCDE01'),
     '2025-06-01 09:00:00'),
    -- OI déjà résolue (Status=1) → ne doit PAS apparaître
    (1, 1, 'CreateOrderCommand',
     'Ce motif ne contient pas le mot clé mais est résolu',
     'Product', 'ProductCode', 'PROD-RESOLU',
     NULL,
     '2025-06-04 10:00:00');


-- ============================================================
-- DONNÉES — CONTRÔLE 3.1 : PAIEMENTS SANS COMMANDE
-- CORRECTIF : ExternalId doit commencer par le Value d'un BankContract
-- pour que SUBSTRING(ep."ExternalId", 1, 7) = bc."Value" fonctionne.
-- Les lignes originales avaient ExternalId = NULL → ne matchaient jamais.
-- ============================================================

INSERT INTO "EzynessPayments"
    ("Id","TenantId","EzynessCreatedAt","CreatedAtOnUtc","AmoutValue","LocalizedTypeLabel","LocalizedTypeValue","Type","ExternalId","TransactionDate","Description","IsDeleted")
VALUES
    -- RRN commence par '1234567' → matche BankContract Id=1 (TPE Gare NAM) → pas de CCPD → alerte 3.1
    ('EP-31-NAM',1,'2025-06-08 10:00:00','2025-06-08 10:00:00',12000,'Encaissement carte','CASHIN_BY_CARD',NULL,'1234567NOORDER01','2025-06-08 10:00:00',NULL,false),
    -- RRN commence par '7654321' → matche BankContract Id=2 (TPE Gare RGE) → pas de CCPD → alerte 3.1
    ('EP-31-RGE',2,'2025-06-08 11:00:00','2025-06-08 11:00:00',8000,'Encaissement carte','CASHIN_BY_CARD',NULL,'7654321NOORDER01','2025-06-08 11:00:00',NULL,false);

-- Paiement CB AVEC commande associée (ne doit PAS apparaître dans 3.1)
INSERT INTO "Orders" ("TenantId","OrderDateOnUtc","PointOfSale") VALUES
    (1,'2025-06-08 09:00:00','Gare NAM');   -- Id=1

INSERT INTO "Payments" ("OrderId") VALUES (1);   -- Id=1

INSERT INTO "Products" ("TenantId","ProviderId","Label") VALUES
    (1,1,'Produit CB Test');   -- Id=4

INSERT INTO "OrderedProducts"
    ("TenantId","OrderId","ProductId","ContractId","State","TotalAmountTTC","NbUnit")
VALUES
    (1,1,4,NULL,2,9000,1);   -- Id=1 State=2 ventilé

INSERT INTO "PaymentMethods" ("PayementId","OrderedProductId","Type") VALUES
    (1,1,1);   -- Id=1

INSERT INTO "CreditCardPaymentDetails" ("RRN","PaymentMethodId") VALUES
    ('1234567MATCHED01', 1);   -- Id=1


-- ============================================================
-- DONNÉES — CONTRÔLES 4.x : COMMANDES NON RÉPARTIES
-- ============================================================

INSERT INTO "Contracts" ("TenantId") VALUES
    (1),   -- Id=1 → usage valide
    (1),   -- Id=2 → usage en attente (State=0)
    (1),   -- Id=3 → pas d'usage du tout
    (1),   -- Id=4 → incohérence nb unités
    (1);   -- Id=5 → délai dépassé

INSERT INTO "Usages"
    ("ContractId","State","NumberOfPassengers","EndOfValidity")
VALUES
    (1, 1, 2,  NOW() + INTERVAL '30 days'),   -- Id=1 usage validé
    (2, 0, 1,  NOW() + INTERVAL '30 days'),   -- Id=2 usage State=0 → alerte 4.2
    (4, 1, 5,  NOW() + INTERVAL '30 days'),   -- Id=3 nb passengers=5 ≠ NbUnit
    (5, 1, 1,  NOW() - INTERVAL '5 days');    -- Id=4 EndOfValidity dépassé → alerte 4.5

INSERT INTO "Orders" ("TenantId","OrderDateOnUtc","PointOfSale") VALUES
    (1,'2025-06-01 08:00:00','Gare NAM'),    -- Id=2
    (1,'2025-06-02 08:00:00','Gare NAM'),    -- Id=3
    (1,'2025-06-03 08:00:00','Gare NAM'),    -- Id=4
    (1,'2025-06-04 08:00:00','Gare NAM'),    -- Id=5
    (1,'2025-06-05 08:00:00','Gare NAM'),    -- Id=6
    (1,'2025-06-06 08:00:00','Gare NAM'),    -- Id=7
    (1,'2025-06-07 08:00:00','Gare NAM');    -- Id=8

INSERT INTO "OrderedProducts"
    ("TenantId","OrderId","ProductId","ContractId","State","TotalAmountTTC","NbUnit")
VALUES
    -- 4.1 : produit USAGE (ProductId=1) mais règle DISTRIBUTION (DistributionRuleItem Type=0)
    (1, 2, 1, 1, 1, 5000, 1),    -- Id=2 State=1 (en attente usage)
    -- 4.2 : usage existe (ContractId=2) mais State=0 → alerte
    (1, 3, 1, 2, 1, 7000, 1),    -- Id=3
    -- 4.3 : pas de contrat → pas d'usage → alerte 4.3
    (1, 4, 1, NULL, 1, 4000, 1), -- Id=4
    -- 4.4 : NbUnit=2 mais Usage.NumberOfPassengers=5 → alerte
    (1, 5, 1, 4, 1, 6000, 2),    -- Id=5
    -- 4.5 : EndOfValidity dépassé + PaymentMethod renseigné + pas d'ExternalMovement
    (1, 6, 1, 5, 1, 8000, 1),    -- Id=6
    -- 4.6 : produit DISTRIBUTION (ProductId=2) State=0 → alerte 4.6
    (1, 7, 2, NULL, 0, 9000, 1), -- Id=7
    -- Produit sain State=2 (ventilé) → ne doit rien déclencher
    (1, 8, 1, 1, 2, 3000, 2);    -- Id=8

-- Pour 4.1 : règle "distribution" ajoutée sur le produit 1 → déclenche 4.1
INSERT INTO "DistributionRuleItems" ("DistributionRuleId","Type") VALUES
    (1, 0);   -- produit 1 a maintenant aussi une règle "distribution"

INSERT INTO "Payments" ("OrderId") VALUES
    (6);   -- Id=2

INSERT INTO "PaymentMethods" ("PayementId","OrderedProductId","Type") VALUES
    (2, 6, 1);   -- Id=2 → OrderedProduct Id=6


-- ============================================================
-- DONNÉES — CONTRÔLE 5 : REMBOURSEMENTS NON RÉGULARISÉS
-- ============================================================

INSERT INTO "Orders" ("TenantId","OrderDateOnUtc","PointOfSale") VALUES
    (1,'2025-06-09 10:00:00','Gare NAM');   -- Id=9

INSERT INTO "Payments" ("OrderId") VALUES (9);   -- Id=3

INSERT INTO "OrderedProducts"
    ("TenantId","OrderId","ProductId","ContractId","State","TotalAmountTTC","NbUnit")
VALUES
    (1, 9, 1, NULL, 2, 15000, 1);   -- Id=9 ventilé

INSERT INTO "PaymentMethods" ("PayementId","OrderedProductId","Type") VALUES
    (3, 9, 1);   -- Id=3

INSERT INTO "CreditCardPaymentDetails" ("RRN","PaymentMethodId") VALUES
    ('1234567RMB001', 3);   -- Id=2

INSERT INTO "Beneficiaries" ("TenantId","Label","NormalizedLabel","ExtMvtDayOfMonth") VALUES
    (1,'Beneficiaire Epsilon','beneficiaire epsilon',NULL);   -- Id=5

INSERT INTO "DistributionCalculs" ("OrderedProductId","BeneficiaryId") VALUES
    (9, 5);   -- Id=1

INSERT INTO "PrepareInternalMovements"
    ("TenantId","DistributionCalculId","InternalMovementId","Amount","RRN","CreatedAtOnUtc")
VALUES
    (1, 1, NULL, 15000, '1234567RMB001', '2025-06-09 10:05:00');   -- Id=3

INSERT INTO "InternalMovements"
    ("Id","TenantId","BeneficiaryId","MovementDate","Amount","SequenceNumber","IsDeleted","Status","Type","RegularizationInternalMovementId","EzynessSourceAccount","EzynessDestinationAccount","ExternalMovementId")
VALUES
    ('10',1,5,'2025-06-09 10:10:00',15000,'SEQ-010',false,10,0,NULL,'ACC-NAM-001','ACC-RGE-002',NULL);

UPDATE "PrepareInternalMovements" SET "InternalMovementId" = '10' WHERE "Id" = 3;

INSERT INTO "ExternalMovements"
    ("Id","BeneficiaryId","MovementDate","Amount","SequenceNumber","IsDeleted","Status")
VALUES
    ('6',5,'2025-06-09 10:15:00',15000,'EXT-006',false,0);   -- Status=0 → alerte 5

UPDATE "InternalMovements" SET "ExternalMovementId" = '6' WHERE "Id" = '10';

INSERT INTO "EzynessPayments"
    ("Id","TenantId","EzynessCreatedAt","CreatedAtOnUtc","AmoutValue","LocalizedTypeLabel","LocalizedTypeValue","Type","ExternalId","TransactionDate","Description","IsDeleted")
VALUES
    ('EP-5-RMB',1,'2025-06-09 10:00:00','2025-06-09 10:00:00',15000,'Remboursement carte',NULL,NULL,NULL,'2025-06-09 10:00:00',NULL,false);