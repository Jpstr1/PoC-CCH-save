-- name: 2_1_operations_invalides_referentiel
WITH io_parsed AS (
    SELECT
        io.*,
        t."Label" AS tenant_label,
        -- Extraction du BankContract depuis le JSON si Type = CreateOrderCommand
        CASE 
            WHEN io."Type" = 'CreateOrderCommand' THEN 
                (io."Content"::jsonb #>> '{MeansOfPayment,$values,0,BankCardPaymentDetails,BankContract}')
            ELSE NULL
        END AS bank_contract_extracted,
        -- Somme des CollectedAmount si Type = CreateOrderCommand
        CASE 
            WHEN io."Type" = 'CreateOrderCommand' THEN 
                ((io."Content"::jsonb #>> '{MeansOfPayment,$values,0,CollectedAmount}')::numeric)
            ELSE 0
        END AS collected_amount
    FROM "InvalidOperations" io
    JOIN "Tenants" t ON io."TenantId" = t."Id"
    WHERE io."Status" = 0
    AND io."Motive" LIKE '%n''est pas%'
)
SELECT
    tenant_label,
    CURRENT_DATE AS date_controle,
    MAX(io_parsed."CreatedAtOnUtc") AS last_created,
    '2.1 OPERATION_INVALIDE_REFERENTIEL' AS type_controle,
    'MEDIUM' AS severite,
    'OI référentiel: ' || LEFT(io_parsed."Motive", 8) || '...' AS description,
    io_parsed."ImpactedElement",
    io_parsed."MissingElement",
    io_parsed."MissingElementExternalCode",
    COUNT(*) AS count,
    SUM(io_parsed.collected_amount)/100.0 AS montant,
    CASE
        WHEN io_parsed.bank_contract_extracted IS NOT NULL 
            AND EXISTS (SELECT 1 FROM "BankContracts" bc WHERE bc."Value" = io_parsed.bank_contract_extracted)
        THEN 'Bancaire'
        ELSE 'Numéraire'
    END AS numeraire_bancaire
FROM io_parsed
GROUP BY tenant_label,
        io_parsed."ImpactedElement",
        io_parsed."MissingElement",
        io_parsed."MissingElementExternalCode",
        description,
        numeraire_bancaire
ORDER BY tenant_label DESC,
        io_parsed."ImpactedElement",
        io_parsed."MissingElement",
        count DESC,
        last_created DESC;


-- name: 2_2_operations_invalides_autres
WITH io_parsed AS (
    SELECT
        io.*,
        t."Label" AS tenant_label,
        /* BankContract pour PrepareInternalMovement */
        CASE 
            WHEN io."ImpactedElement" = 'PrepareInternalMovement'
            THEN split_part(io."MissingElementExternalCode", '_', 1)
            ELSE NULL
        END AS bank_contract_extracted,
        pim."Amount" AS pim_amount,
        pim."RRN",
        CASE
            WHEN io."ImpactedElement" = 'PrepareInternalMovement'
            THEN COALESCE(pim."RRN", io."MissingElementExternalCode")
            ELSE io."MissingElementExternalCode"
        END AS unique_key
    FROM "InvalidOperations" io
    JOIN "Tenants" t 
        ON io."TenantId" = t."Id"
    LEFT JOIN "PrepareInternalMovements" pim
        ON io."ImpactedElement" = 'PrepareInternalMovement'
        AND io."Content" = pim."Id"::text
    WHERE io."Status" = 0
    AND io."Motive" NOT LIKE '%n''est pas%'
    AND pim."CreatedAtOnUtc" < current_date - 2		-- toutes les commandes qui attendent un paiement depuis 2 jours
),
/* Sans doublon */
deduplicated AS (
    SELECT DISTINCT ON (
        tenant_label,
        "ImpactedElement",
        "MissingElement",
        unique_key
    )
        tenant_label,
        "ImpactedElement",
        "MissingElement",
        "Status",
        "Motive",
        "CreatedAtOnUtc",
        bank_contract_extracted,
        unique_key,
        pim_amount
    FROM io_parsed
    ORDER BY
        tenant_label,
        "ImpactedElement",
        "MissingElement",
        unique_key,
        "CreatedAtOnUtc" DESC
)
SELECT
    d.tenant_label,
    CURRENT_DATE AS date_controle,
    MAX(d."CreatedAtOnUtc") AS last_created,
    '2.2 CONTRÔLE Opérations Invalides Autres' AS type_controle,
    'MEDIUM' AS severite,
    'OI hors référentiel: ' || LEFT(d."Motive",20) || '...' AS description,
    d."ImpactedElement",
    d."MissingElement",
    bc."Label",
    COUNT(d.unique_key) AS count,
    SUM(d.pim_amount) / 100.0 AS montant,
    CASE
        WHEN d."ImpactedElement" <> 'PrepareInternalMovement'
            THEN 'A déterminer'
        WHEN bc."Id" IS NOT NULL
            THEN 'Bancaire'
        ELSE 'Numéraire'
    END AS numeraire_bancaire
FROM deduplicated d
LEFT JOIN "BankContracts" bc
    ON bc."Value" = d.bank_contract_extracted
GROUP BY
    d.tenant_label,
    d."ImpactedElement",
    d."MissingElement",
    bc."Label",
    description,
    numeraire_bancaire
ORDER BY
    d.tenant_label DESC,
    count DESC,
    d."ImpactedElement",
    d."MissingElement",
    last_created DESC;