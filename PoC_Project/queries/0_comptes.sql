-- name: 0_1_etat_des_comptes
WITH daily_balance AS (
    SELECT
        t."Label"                    AS tenant,
        DATE(ep."EzynessCreatedAt")  AS date_calculee,
        SUM(
            CASE
                WHEN ep."LocalizedTypeLabel" = 'Encaissement carte'
                    THEN ep."AmoutValue" / 100.0
                WHEN ep."LocalizedTypeLabel" = 'Remboursement carte'
                    THEN -ep."AmoutValue" / 100.0
                WHEN ep."LocalizedTypeLabel" = 'Imputation distributeur'
                    AND ep."Description" LIKE ('Transfert de compte #' || t."EZynessAccountId" || ' vers compte%')
                    THEN -ep."AmoutValue" / 100.0
                WHEN ep."LocalizedTypeLabel" = 'Imputation distributeur'
                    AND ep."Description" LIKE ('%vers compte #' || t."EZynessAccountId" || '%')
                    THEN ep."AmoutValue" / 100.0
                ELSE 0
            END
        ) AS solde_journalier
    FROM "EzynessPayments" ep
    JOIN "Tenants" t ON ep."TenantId" = t."Id"
    WHERE ep."IsDeleted" = false
        AND ep."LocalizedTypeLabel" NOT IN (
            'Règlement de virement émis',
            'Réservation de fonds pour virement sortant'
        )
        AND ep."EzynessCreatedAt" >= TIMESTAMP '2025-06-01 00:00:00'
        AND ep."EzynessCreatedAt" < CURRENT_DATE
    GROUP BY DATE(ep."EzynessCreatedAt"), t."Label"
),
initial_balance AS (
    SELECT DISTINCT
        tenant,
        CASE
            WHEN tenant = 'NAM' THEN 108216.41
            WHEN tenant = 'RGE' THEN 1299.00
            WHEN tenant = 'BZH' THEN 0.00
            ELSE NULL
        END AS solde_initial
    FROM daily_balance
)
SELECT
    d.tenant                AS tenant_label,
    CURRENT_DATE            AS date_controle,
    d.date_calculee         AS date_calcul,
    CASE
        WHEN i.solde_initial IS NULL THEN NULL
        ELSE ROUND(
            i.solde_initial
            + SUM(d.solde_journalier) OVER (
                PARTITION BY d.tenant
                ORDER BY d.date_calculee
            ), 2
        )
    END AS solde_compte_agent
FROM daily_balance d
JOIN initial_balance i ON d.tenant = i.tenant
WHERE d.tenant = 'NAM'
ORDER BY d.tenant, d.date_calculee ASC;


-- name: 0_2_etat_des_comptes
SELECT
    t."Label"                   AS tenant,
    DATE(ep."EzynessCreatedAt") AS date,
    count(*)
FROM "EzynessPayments" ep
JOIN "Tenants" t ON ep."TenantId" = t."Id"
WHERE ep."LocalizedTypeLabel" = 'Encaissement carte'
AND ep."CreatedAtOnUtc" >= '2025-01-01'
AND t."Label" IN ('NAM','RGE')
GROUP BY tenant, date
ORDER BY tenant, date DESC;