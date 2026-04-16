-- name: 3_1_paiements_sans_commande
SELECT 
    t."Label" AS tenant_label,
    CURRENT_DATE AS date_controle,
    MAX(ep."TransactionDate") AS date_max_sans_commande,
    '3.1 CONTRÔLE Paiements sans commande' AS type_controle,
    'MEDIUM' AS severite,
    'Des commandes avec paiement bancaire ne sont pas remontées' AS description,
    bc."NormalizedValue" AS contract,
    bc."Label" AS bank_contract,
    --NULL AS detail3,
    count(DISTINCT ep."Id") AS count,
    sum(ep."AmoutValue")/100.0 AS sum
FROM "EzynessPayments" ep
JOIN "BankContracts" bc ON SUBSTRING(ep."ExternalId", 1, 7) = bc."Value" 
JOIN "Tenants" t ON ep."TenantId" = t."Id" 
WHERE ep."LocalizedTypeValue" = 'CASHIN_BY_CARD' 
    AND NOT EXISTS (SELECT 1 FROM "CreditCardPaymentDetails" ccpd 
        WHERE LOWER(ccpd."RRN") = LOWER(ep."ExternalId"))
    and bc."Label" <> 'Limoges - TPE TPV'
    and bc."Label" <> '0006039'
    and bc."Label" <> '0006040'
GROUP BY contract, tenant_label, date_controle, type_controle, severite,bank_contract
ORDER BY tenant_label DESC, count DESC
;

