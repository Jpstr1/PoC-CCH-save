-- name: 5_1_remboursements
SELECT 
    t."Label" AS tenant_label,
    CURRENT_DATE AS date_controle,
    MAX(ep."TransactionDate") AS date_max,
    '5. CHECK REMBOURSEMENTS' AS type_controle,
    'MEDIUM' AS alerte,
    'Des remboursements ont été émis mais n''ont pas été régularisés dans CCH' AS description,
    'Contrat ' || bc."Value" || ', ' || bc."Label" AS bank_contract,
    CASE 
        WHEN ccpd."Id" IS NOT NULL THEN 'Intégration: OK' 
        ELSE 'A intégrer si le paiement d''origine a été ventilé' 
    END AS verif_integration,
    CASE 
        WHEN em."Status" = 10 THEN 'Ventilation: OK' 
        ELSE 'Ventilation en attente' 
    END AS verif_ventilation,
    COUNT(DISTINCT ep."Id") AS nb_remboursements,
    SUM(ep."AmoutValue")/100.0 AS montant
FROM "EzynessPayments" ep
LEFT JOIN "BankContracts" bc ON split_part(ep."ExternalId", '_', 1) = bc."Value"
LEFT JOIN "CreditCardPaymentDetails" ccpd ON ep."ExternalId" = ccpd."RRN"
LEFT JOIN "PaymentMethods" pm ON ccpd."PaymentMethodId" = pm."Id"
LEFT JOIN "Payments" p ON pm."PayementId" = p."Id"
LEFT JOIN "Orders" o ON p."OrderId" = o."Id"
LEFT JOIN "OrderedProducts" op ON o."Id" = op."OrderId"
LEFT JOIN "DistributionCalculs" dc ON dc."OrderedProductId" = op."Id"
LEFT JOIN "Beneficiaries" b ON dc."BeneficiaryId" = b."Id"
LEFT JOIN "PrepareInternalMovements" pim ON dc."Id" = pim."DistributionCalculId"
LEFT JOIN "InternalMovements" im ON pim."InternalMovementId" = im."Id"
LEFT JOIN "ExternalMovements" em ON im."ExternalMovementId" = em."Id"
JOIN "Tenants" t ON ep."TenantId" = t."Id"
WHERE ep."LocalizedTypeLabel" = 'Remboursement carte' AND (em."Status" <> 10 OR em."Id" IS NULL)
GROUP BY t."Label", bank_contract, verif_integration, verif_ventilation
ORDER BY t."Label", nb_remboursements DESC;