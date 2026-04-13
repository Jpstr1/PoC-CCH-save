-- name: 4_1_produit_a_l_usage_mais_regle_distribution_incorrecte
SELECT
    t."Label" AS tenant_label,
    CURRENT_DATE AS date_controle,
    --MIN(o."OrderDateOnUtc"), 
    MAX(o."OrderDateOnUtc") ,
    '4.1 CONTRÔLE Produit à l’usage mais règle distribution incorrecte' AS type_controle,
    'MEDIUM' AS alerte,
    'Produit à l’usage mais règle distribution incorrecte' AS description,
    NULL AS detail1,
    NULL AS detail2, 
    NULL AS detail3,
    COUNT(*) AS nb_anomalies,
    sum(op."TotalAmountTTC")/100.0 AS montant
FROM "OrderedProducts" op
JOIN "Orders" o ON o."Id" = op."OrderId"
JOIN "DistributionRules" dr ON op."ProductId" = dr."ProductId"
JOIN "DistributionRuleItems" dri ON dr."Id" = dri."DistributionRuleId"
JOIN "Tenants" t ON op."TenantId" = t."Id" 
WHERE op."State" <> 2
AND dri."Type" = 0   -- A la distribution
AND op."State" = 1   -- En attente répartition à l’USAGE
GROUP BY tenant_label, date_controle, type_controle, alerte, description
ORDER BY tenant_label DESC
;

-- name: 4_2_validations_trouvées_mais_ne_repartissent_pas
SELECT
    t."Label" AS tenant_label,
    CURRENT_DATE AS date_controle,
    --MIN(o."OrderDateOnUtc"), 
    MAX(o."OrderDateOnUtc") ,
    '4.2 CONTRÔLE Validations trouvées mais ne répartissent pas (usage_state = 0)' AS type_controle,
    'MEDIUM' AS alerte,
    'Validations trouvées mais ne répartissent pas (usage_state = 0)' AS description,
    NULL AS detail1,
    NULL AS detail2, 
    NULL AS detail3,
    COUNT(*) AS nb_anomalies,
    SUM(op."TotalAmountTTC")/100.0 AS montant
FROM "OrderedProducts" op
JOIN "Orders" o ON o."Id" = op."OrderId"
JOIN "Tenants" t ON op."TenantId" = t."Id" 
LEFT JOIN "Contracts" c ON op."ContractId" = c."Id"
LEFT JOIN "Usages" u ON c."Id" = u."ContractId"
WHERE op."State" = 1
AND u."Id" IS NOT NULL
AND u."State" = 0
GROUP BY tenant_label, date_controle, type_controle, alerte, description
ORDER BY t."Label" DESC 
;


-- name: 4_3_validations_manquantes
SELECT
    t."Label" AS tenant_label,
    CURRENT_DATE AS date_controle,
    --MIN(o."OrderDateOnUtc"), 
    MAX(o."OrderDateOnUtc") ,
    '4.3 CONTRÔLE Validations manquantes' AS type_controle,
    'MEDIUM' AS alerte,
    'Validations manquantes' AS description,
    NULL AS detail1,
    NULL AS detail2,
    NULL AS detail3,
    COUNT(*) AS nb_anomalies
FROM "OrderedProducts" op
JOIN "Tenants" t ON op."TenantId" = t."Id" 
JOIN "Orders" o ON o."Id" = op."OrderId"
LEFT JOIN "Contracts" c ON op."ContractId" = c."Id"
LEFT JOIN "Usages" u ON c."Id" = u."ContractId"
WHERE op."State" = 1
AND u."Id" IS NULL
GROUP BY tenant_label, date_controle, type_controle, alerte, description
ORDER BY t."Label" DESC 
;  

-- name: 4_4_incoherence_nombre_unites
SELECT
    t."Label" AS tenant_label,
    CURRENT_DATE AS date_controle,
    --MIN(o."OrderDateOnUtc") AS premier_cas,  
    MAX(o."OrderDateOnUtc") AS dernier_cas,
    '4.4 CONTRÔLE Incohérence nombre d’unités' AS type_controle,
    'MEDIUM' AS alerte,
    'Incohérence nombre d’unités' AS description,
    NULL AS detail1,
    NULL AS detail2,
    NULL AS detail3,
    COUNT(*) AS nb_anomalies
FROM "OrderedProducts" op
JOIN "Tenants" t ON op."TenantId" = t."Id" 
JOIN "Orders" o ON o."Id" = op."OrderId"
LEFT JOIN "Contracts" c ON op."ContractId" = c."Id"
LEFT JOIN "Usages" u ON c."Id" = u."ContractId"
WHERE op."State" = 1
AND u."NumberOfPassengers" IS NOT NULL
AND u."NumberOfPassengers" <> op."NbUnit"
GROUP BY tenant_label, date_controle, type_controle, alerte, description
ORDER BY t."Label" DESC 
;


-- name: 4_5_delai_max_depasse_mais_pas_ventile
SELECT
    t."Label" AS tenant_label,
    CURRENT_DATE AS date_controle,
    MAX(o."OrderDateOnUtc") AS dernier_cas,
    '4.5 CONTRÔLE Délai max dépassé mais pas ventilé' AS type_controle,
    'MEDIUM' AS alerte,
    'Délai max dépassé mais pas ventilé' AS description,
    NULL AS detail1,
    NULL AS detail2,
    NULL AS detail3,
    COUNT(*) AS nb_anomalies
FROM "OrderedProducts" op
JOIN "Tenants" t ON op."TenantId" = t."Id" 
JOIN "Orders" o ON o."Id" = op."OrderId"
LEFT JOIN "Contracts" c ON op."ContractId" = c."Id"
LEFT JOIN "Usages" u ON c."Id" = u."ContractId"
LEFT JOIN "PaymentMethods" pm ON op."Id" = pm."OrderedProductId"

-- LEFT JOIN "ExternalMovements" em ON op."Id" = em."Id"

LEFT JOIN "DistributionCalculs" dc ON dc."OrderedProductId" = op."Id"
LEFT JOIN "PrepareInternalMovements" pim ON dc."Id" = pim."DistributionCalculId"
LEFT JOIN "InternalMovements" im ON pim."InternalMovementId" = im."Id"
LEFT JOIN "ExternalMovements" em ON im."ExternalMovementId" = em."Id"

WHERE op."State" = 1
AND u."EndOfValidity" < NOW()
AND pm."Type" IS NOT NULL
AND em."MovementDate" IS NULL
GROUP BY tenant_label, date_controle, type_controle, alerte, description
ORDER BY t."Label" DESC 
;


-- name: 4_6_commande_distribution_ne_repartit_pas
SELECT
    t."Label" AS tenant_label,
    CURRENT_DATE AS date_controle,
    --MIN(o."OrderDateOnUtc") AS premier_cas,  
    MAX(o."OrderDateOnUtc") AS dernier_cas,
    '4.6 CONTRÔLE Commande non répartie mais à la distribution' AS type_controle,
    'MEDIUM' AS alerte,
    'Commande à la distribution ne répartit pas' AS description,
    'Fournisseur = ' || p2."Label" AS detail1,
    'Point of Sale = ' || o."PointOfSale" AS detail2,
    NULL AS detail3,
    COUNT(DISTINCT op."Id") AS nb_anomalies,
    sum(op."TotalAmountTTC")/100.0 AS montant
FROM "OrderedProducts" op
JOIN "Orders" o ON o."Id" = op."OrderId"
JOIN "Products" p ON op."ProductId" = p."Id" 
JOIN "Providers" p2 ON p."ProviderId" = p2."Id" 
JOIN "Tenants" t ON op."TenantId" = t."Id" 
AND op."State" = 0   -- En attente répartition à la distribution
GROUP BY tenant_label, date_controle, type_controle, alerte, description, detail1, detail2
ORDER BY tenant_label DESC
;