-- name: 1_1_solde_ezyness


-- name: 1_2_coherence_mouvements_internes
SELECT
    t."Label"           AS tenant_label,
    CURRENT_DATE        AS date_controle,
    im."MovementDate"   AS date_mouvement,
    '1.2 Cohérence Mouvements Internes - eZyness'                          AS type_controle,
    'HIGH'                                                                  AS alerte,
    'Montant du mouvement Interne dans eZyness différent du montant dans CCH' AS description,
    'Numéro Séquence MI = ' || im."SequenceNumber"                          AS internal_movement_sequence,
    'Montant eZyness = ' || ROUND(ep."AmoutValue" / 100, 2)
        || ', Montant CCH = ' || ROUND(im."Amount" / 100, 2)                AS amounts,
    'Différence = ' || ROUND(
        (ABS(im."Amount")::NUMERIC - ABS(ep."AmoutValue")::NUMERIC) / 100, 2
    )                                                                       AS cch_amount,
    'Bénéficiaire : ' || b."Label"                                          AS beneficiaire
FROM "EzynessPayments" ep
JOIN "InternalMovements" im
    ON ep."ExternalId" = im."Id"
JOIN "Tenants" t
    ON ep."TenantId" = t."Id"
JOIN "Beneficiaries" b
    ON im."BeneficiaryId" = b."Id"
WHERE ep."IsDeleted" = false
  AND im."IsDeleted" = false
  AND ep."Type" = 'DISTRIBUTOR_POSTING'
  AND ABS(ep."AmoutValue"::NUMERIC) <> ABS(im."Amount"::NUMERIC)
  AND im."Status" = 10
  AND im."IsDeleted" = FALSE
ORDER BY
    t."Label",
    im."SequenceNumber" DESC;




-- name: 1_3_coherence_mouvements_externes
SELECT
    t."Label"           AS tenant_label,
    CURRENT_DATE        AS date_controle,
    em."MovementDate"   AS date_mouvement,
    '1.3 Cohérence Mouvements Externes - eZyness'                              AS type_controle,
    'HIGH'                                                                      AS alerte,
    'Montant du mouvement Externe dans eZyness différent du montant dans CCH'  AS description,
    'Numéro Séquence ME = ' || em."SequenceNumber"                             AS external_movement_sequence,
    'Montant eZyness = ' || ROUND(ABS(COALESCE(ep."AmoutValue", 0)::numeric) / 100, 2)
        || ', Montant CCH = ' || ROUND(ABS(COALESCE(em."Amount", 0)::numeric) / 100, 2) AS amounts,
    'Différence = ' || ROUND(
        (ABS(em."Amount")::NUMERIC - ABS(ep."AmoutValue")::NUMERIC) / 100, 2
    )                                                                           AS difference,
    'Bénéficiaire : ' || b."Label"                                             AS beneficiaire
FROM "EzynessPayments" ep
JOIN "ExternalMovements" em
    ON ep."ExternalId" = em."Id"
JOIN "Tenants" t
    ON ep."TenantId" = t."Id"
JOIN "Beneficiaries" b
    ON em."BeneficiaryId" = b."Id"
WHERE ep."IsDeleted" = false
  AND em."IsDeleted" = false
  AND ep."Type" = 'ACCOUNT_TO_EXTERNAL'
  AND ep."AmoutValue" <> em."Amount"
  AND em."IsDeleted" = FALSE
ORDER BY
    t."Label",
    em."SequenceNumber" DESC;




-- name: 1_4_somme_mouvements_internes_externes
/* ===========================
CAS 1 : Beneficiaire SANS ExtMvtDayOfMonth
=> logique DAILY
=========================== */
SELECT
    t."Label"               AS tenant,
    CURRENT_DATE            AS date_controle,
    DATE(im."MovementDate") AS date_mouvement,
    '1.4 Difference MvtInterne MvtExterne' AS type_controle,
    'HIGH'                  AS alerte,
    'Différence entre le mouvement interne et externe' AS description,
    SUM(im."Amount") /100.0 AS mouvement_interne,
    em."Amount" / 100.0     AS mouvement_externe,
    (SUM(im."Amount") - em."Amount") /100.0 AS difference,
    b."Label"               AS beneficiary
FROM "InternalMovements" im
JOIN "Beneficiaries" b
  ON b."Id" = im."BeneficiaryId"
 AND b."ExtMvtDayOfMonth" IS NULL
LEFT JOIN "Tenants" t
  ON t."Id" = b."TenantId"
JOIN "ExternalMovements" em
  ON DATE(em."MovementDate") = DATE(im."MovementDate")
 AND em."BeneficiaryId" = im."BeneficiaryId"
GROUP BY
    t."Label",
    DATE(im."MovementDate"),
    b."Label",
    em."Amount"
HAVING SUM(im."Amount") - em."Amount" <> 0
/* ===========================
CAS 2 : Beneficiaire AVEC ExtMvtDayOfMonth
=> logique ENTRE 2 EXTERNALS
=========================== */
UNION ALL
SELECT
    t."Label"               AS tenant,
    CURRENT_DATE            AS date_controle,
    DATE(emw.em_date)       AS date_mouvement,
    '1.4 Difference MvtInterne MvtExterne' AS type_controle,
    'HIGH'                  AS alerte,
    'Différence entre le mouvement interne et externe' AS description,
    SUM(im."Amount") / 100.0    AS mouvement_interne,
    emw.em_amount / 100.0       AS mouvement_externe,
    (SUM(im."Amount") - emw.em_amount) / 100.0 AS difference,
    b."Label"               AS beneficiary
FROM (
    SELECT
        em."BeneficiaryId",
        em."MovementDate"   AS em_date,
        em."Amount"         AS em_amount,
        LAG(em."MovementDate") OVER (
            PARTITION BY em."BeneficiaryId"
            ORDER BY em."MovementDate"
        ) AS prev_em_date
    FROM "ExternalMovements" em
    JOIN "Beneficiaries" bfilter
      ON bfilter."Id" = em."BeneficiaryId"
     AND bfilter."ExtMvtDayOfMonth" IS NOT NULL
) emw
JOIN "InternalMovements" im
  ON im."BeneficiaryId" = emw."BeneficiaryId"
 AND im."MovementDate" > emw.prev_em_date
 AND im."MovementDate" <= emw.em_date
LEFT JOIN "Beneficiaries" b
  ON b."Id" = emw."BeneficiaryId"
LEFT JOIN "Tenants" t
  ON t."Id" = b."TenantId"
WHERE emw.prev_em_date IS NOT NULL
GROUP BY
    t."Label",
    DATE(emw.em_date),
    b."Label",
    emw.em_amount
HAVING SUM(im."Amount") - emw.em_amount <> 0
ORDER BY date_mouvement DESC;



-- name: 1_5_controle_somme_ordered_products
-- TODO : pas encore fait.



-- name: 1_6_inversion_comptes_mouvements
SELECT
    t."Label"           AS tenant_label,
    CURRENT_DATE        AS date_controle,
    im."MovementDate"   AS date_mouvement,
    '1.6 CONTRÔLE COHÉRENCE SIGNE / DESCRIPTION'   AS type_controle,
    'HIGH'                                          AS alerte,
    CASE
        WHEN im."Amount" < 0 THEN
            'Mouvement négatif mais l''inversion compte source - destinataire a échoué'
        WHEN im."Amount" > 0 THEN
            'Mouvement positif mais les comptes source et destinataire ont été inversés'
    END AS description_controle,
    DATE(im."MovementDate") || ', ' || b."Label" || ', Séquence ' || im."SequenceNumber" AS internal_movement_sequence,
    'Montant = ' || ROUND(im."Amount"/100.0, 1) || ', ' || ep."Description"
        || ', Source = '      || im."EzynessSourceAccount"
        || ', Destination = ' || im."EzynessDestinationAccount"             AS details_mouvement
FROM "InternalMovements" im
JOIN "Beneficiaries" b ON im."BeneficiaryId" = b."Id"
JOIN "EzynessPayments" ep
    ON ep."ExternalId" = im."Id"
JOIN "Tenants" t
    ON im."TenantId" = t."Id"
WHERE im."IsDeleted" = false
  AND ep."IsDeleted" = false
  AND ep."LocalizedTypeValue" = 'DISTRIBUTOR_POSTING'
  AND (
        -- Cas 1 : Montant négatif MAIS comptes non inversés
        (
            im."Amount" < 0
            AND (
                ep."Description" NOT LIKE
                    'Transfert de compte #' || im."EzynessDestinationAccount" ||
                    ' vers compte #' || im."EzynessSourceAccount" || '%'
            )
        )
        OR
        -- Cas 2 : Montant positif MAIS comptes inversés
        (
            im."Amount" > 0
            AND ep."Description" LIKE
                'Transfert de compte #' || im."EzynessDestinationAccount" ||
                ' vers compte #' || im."EzynessSourceAccount" || '%'
        )
    )
ORDER BY
    t."Label",
    im."MovementDate" DESC;




-- name: 1_7_regularisation_compensations
SELECT
    t."Label"           AS tenant_label,
    CURRENT_DATE        AS date_controle,
    im."MovementDate"   AS date_mouvement,
    '1.7 CONTRÔLE COMPENSATIONS' AS type_controle,
    'MEDIUM'            AS alerte,
    CASE
        WHEN im."RegularizationInternalMovementId" IS NULL
             AND im."Type" = 1
            THEN 'Compensation à régulariser'
        WHEN im."RegularizationInternalMovementId" IS NOT NULL
             AND reg_im."Type" <> 2
            THEN 'Bug ACC-823 : lien vers un mouvement différent d''une régularisation'
        ELSE 'Erreur inconnue'
    END AS description,
    'Séquence Compensation = ' || im."SequenceNumber"                                   AS compensation_sequence,
    'Montant Compensation = ' || ROUND(im."Amount"/100.0, 2)                            AS compensation_amount,
    'Séquence Régularisation = ' || reg_im."SequenceNumber"
        || ', Montant Régularisation = ' || reg_im."Amount"                             AS regularisation_details,
    'Bénéficiaire = ' || b."NormalizedLabel"                                            AS beneficiary,
    '1'                                                                                 AS flag
FROM "InternalMovements" im
JOIN "Tenants" t
    ON im."TenantId" = t."Id"
JOIN "Beneficiaries" b
    ON im."BeneficiaryId" = b."Id"
LEFT JOIN "InternalMovements" reg_im
    ON reg_im."Id" = im."RegularizationInternalMovementId"
WHERE im."Type" = 1                  -- Compensation
  AND im."Status" = 10               -- ReceivedByEzyness
  AND im."IsDeleted" = false
  AND (im."RegularizationInternalMovementId" IS NULL OR reg_im."Type" <> 2)
ORDER BY
    t."Label",
    im."MovementDate" DESC;




-- name: 1_8_rrn_en_double
SELECT
    t."Label"           AS tenant_label,
    CURRENT_DATE        AS date_controle,
    MIN(ep."TransactionDate") AS date_transaction_min,
    '1.8 CONTROLE RRN en double dans eZyness' AS type_controle,
    'MEDIUM'            AS alerte,
    'Des paiements ont le même RRN' AS description,
    'Date MIN = ' || MIN(ep."TransactionDate") || ', Date MAX = ' || MAX(ep."TransactionDate") AS date,
    'RRN = ' || ep."ExternalId"     AS rrn,
    'Montant = ' || ep."AmoutValue" / 100 AS montant,
    COUNT(*)            AS count
FROM "EzynessPayments" ep
JOIN "Tenants" t ON ep."TenantId" = t."Id"
WHERE ep."ExternalId" IS NOT NULL
  AND ep."LocalizedTypeLabel" = 'Encaissement carte'
GROUP BY
    t."Label", date_controle, type_controle, alerte, description, rrn, montant
HAVING COUNT(*) > 1
ORDER BY
    t."Label",
    MIN(ep."TransactionDate") DESC;




-- name: 1_9_reversals
WITH all_movements AS (
    SELECT
        p."TenantId"            AS tenant,
        p."Id"                  AS payment_id,
        p."EzynessCreatedAt"    AS payment_date,
        p."AmoutValue"          AS payment_amount,
        p."Type"                AS payment_type,
        p."LocalizedTypeLabel",
        substring(p."Description" FROM 'Transfert externe de (.+)$') AS beneficiary,
        CASE
            WHEN p."Type" = 'REVERSAL' THEN 'REVERSAL'
            WHEN p."LocalizedTypeLabel" = 'Règlement de virement émis'
                 AND p."AmoutValue" > 0
                 AND EXTRACT(HOUR FROM p."EzynessCreatedAt")*60 + EXTRACT(MINUTE FROM p."EzynessCreatedAt") >= 630
                THEN 'RETRY'
            WHEN p."LocalizedTypeLabel" = 'Règlement de virement émis' THEN 'EMISSION'
            ELSE 'OTHER'
        END AS movement_kind
    FROM "EzynessPayments" p
    WHERE p."AmoutValue" <> 0
),
reversals AS (
    SELECT DISTINCT
        tenant,
        beneficiary,
        ABS(payment_amount) AS amount_key
    FROM all_movements
    WHERE movement_kind = 'REVERSAL'
),
grouped_movements AS (
    SELECT
        tenant,
        beneficiary,
        ABS(payment_amount) AS amount_key,
        MIN(payment_date)   AS start_date,
        SUM(payment_amount) AS total_amount,
        MAX(CASE WHEN movement_kind IN ('EMISSION','RETRY') THEN payment_amount END) AS initial_amount
    FROM all_movements
    GROUP BY tenant, beneficiary, ABS(payment_amount)
),
internal_compensation AS (
    SELECT DISTINCT
        gm.tenant,
        gm.beneficiary,
        gm.amount_key
    FROM grouped_movements gm
    JOIN "InternalMovements" im ON im."Type" = 1 AND ABS(im."Amount") = gm.amount_key
    JOIN "Beneficiaries" b ON im."BeneficiaryId" = b."Id"
    JOIN "InternalMovements" im2 ON im."RegularizationInternalMovementId" = im2."Id" AND im2."Type" = 2
    WHERE b."Label" LIKE '%' || LEFT(gm.beneficiary, 18) || '%'
),
double_envoi_compensation AS (
    SELECT
        gm.*,
        CASE
            WHEN gm.total_amount > gm.initial_amount THEN
                CASE WHEN ic.beneficiary IS NOT NULL THEN 'Double envoi régularisé' ELSE 'Double envoi' END
            ELSE
                CASE
                    WHEN gm.total_amount = gm.initial_amount THEN 'OK'
                    WHEN gm.total_amount = 0 THEN 'Mouvement non abouti'
                    ELSE 'Vérifier'
                END
        END AS status_final
    FROM grouped_movements gm
    LEFT JOIN internal_compensation ic
      ON gm.tenant = ic.tenant
     AND gm.beneficiary = ic.beneficiary
     AND gm.amount_key = ic.amount_key
)
SELECT
    t."Label"           AS tenant_label,
    CURRENT_DATE        AS date_controle,
    gm.start_date       AS date_mouvement_initial,
    '1.9 CONTROLE Reversals' AS type_controle,
    'MEDIUM'            AS alerte,
    'Un reversal est survenu.' AS description,
    'Montant initial : ' || TO_CHAR(gm.initial_amount / 100.0, 'FM999999990.00') AS montant_initial,
    gm.beneficiary      AS beneficiaire,
    'Somme Totale : ' || TO_CHAR(gm.total_amount/100.0, 'FM999999990.00') AS total_somme,
    gm.status_final     AS statut
FROM double_envoi_compensation gm
JOIN reversals r
  ON gm.beneficiary = r.beneficiary
 AND gm.amount_key = r.amount_key
JOIN "Tenants" t ON gm.tenant = t."Id"
WHERE gm.status_final NOT IN ('OK','Double envoi régularisé')
ORDER BY gm.start_date DESC, gm.beneficiary;



-- name: 1_10_fond_de_roulement
WITH mouvements AS (
    SELECT
        t."Label"                   AS tenant,
        DATE(ep."EzynessCreatedAt") AS date_calculee,
        SUM(
            CASE
                WHEN ep."Description" LIKE 'Transfert de compte #20003148408 vers compte%'
                    THEN -ep."AmoutValue" / 100.0
                WHEN ep."Description" LIKE '%vers compte #20003148408%'
                    THEN ep."AmoutValue" / 100.0
                ELSE 0
            END
        ) AS variation_jour,
        STRING_AGG(ep."Description", '; ') AS descriptions
    FROM "EzynessPayments" ep
    JOIN "Tenants" t ON ep."TenantId" = t."Id"
    WHERE ep."IsDeleted" = false
      AND ep."LocalizedTypeLabel" = 'Imputation distributeur'
      AND ep."EzynessCreatedAt" >= TIMESTAMP '2025-06-06 00:00:00'
    GROUP BY t."Label", DATE(ep."EzynessCreatedAt")
    UNION ALL
    SELECT
        'NAM'           AS tenant,
        DATE '2025-10-08' AS date_calculee,
        50912.00        AS variation_jour,
        'Virement fonds de roulement (manuel)' AS descriptions
),
cumul AS (
    SELECT
        m.*,
        ROUND(
            (CASE WHEN m.tenant = 'NAM' THEN 1602.98 ELSE 0 END)
            + SUM(m.variation_jour) OVER (
                PARTITION BY m.tenant
                ORDER BY m.date_calculee
                ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
            ),
            2
        ) AS solde_fdr
    FROM mouvements m
),
avec_lag AS (
    SELECT
        c.*,
        LAG(c.solde_fdr) OVER (
            PARTITION BY c.tenant
            ORDER BY c.date_calculee
        ) AS solde_jour_precedent
    FROM cumul c
)
SELECT
    tenant                  AS tenant_label,
    CURRENT_DATE            AS date_controle,
    date_calculee,
    '1.1 CONTRÔLE Solde eZyness' AS type_controle,
    CASE
        WHEN tenant <> 'NAM' THEN 'HIGH'
        ELSE 'MEDIUM'
    END AS alerte,
    'Il y a un mouvement sur le compte Fond de Roulement' AS description,
    descriptions            AS description_detail,
    ROUND(solde_fdr - COALESCE(solde_jour_precedent, 0), 2) AS montant_variation,
    solde_fdr,
    '1'                     AS flag
FROM avec_lag
WHERE ROUND(solde_fdr - COALESCE(solde_jour_precedent, 0), 2) <> 0
ORDER BY tenant, date_calculee DESC;