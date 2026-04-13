-- name: 6_1_egalite_entre_tableaux_versements_et_calculs_de_repartition
SELECT 
    ems.external_movement_date AS "Date versement",
    ems.beneficiary_id AS "Bénéficiaire",
    b.tenant_name,
    b.beneficiary_name,
    ems.sequence_number AS "Identifiant",
    ems.external_movement_amount/100.0 AS "Montant versement",
    COALESCE(SUM(vd.distribution_amount)/100.0, 0) AS "Montant réparti",
    CASE 
        WHEN ems.external_movement_amount = COALESCE(SUM(vd.distribution_amount), 0) 
            THEN 'OK'
        ELSE 'KO'
    END AS "Check"
FROM "kp-prd-redshift-reporting"."cch_prod_reporting"."external_movements_sequences" ems
LEFT JOIN "kp-prd-redshift-reporting"."cch_prod_reporting"."internal_external_movements" iem 
    ON ems.sequence_number = iem.sequencenumber
LEFT JOIN "kp-prd-redshift-reporting"."cch_prod_reporting"."v_distribution_sales_ezyness_nam" vd 
    ON vd.lot_id = iem.lot_id 
AND vd.beneficiary_id = ems.beneficiary_id
LEFT JOIN "kp-prd-redshift-reporting"."cch_prod_reporting".beneficiaries b 
    ON ems.beneficiary_id = b.beneficiary_id 
WHERE --ems.beneficiary_id = '3947a33a-efca-4e3b-b9f0-d41c4b5afd92' AND 				-- à remplir, ou non
--ems.external_movement_date BETWEEN '2025-04-01 00:00:00' AND '2025-10-20 23:59:59'	-- à remplir, ou non
b.tenant_name = 'RGE'
GROUP BY 
    ems.external_movement_date,
    ems.beneficiary_id,
    ems.sequence_number,
    ems.external_movement_amount,
    b.tenant_name,
    b.beneficiary_name
HAVING ems.external_movement_amount <> COALESCE(SUM(vd.distribution_amount), 0)
ORDER BY ems.sequence_number DESC;


-- name: 6_2_donnees_manquantes_entre_repartitions_recettes_banquaires_et_visualisation_ventes
SELECT 
	ti.tenant_id, 
	tp.company_visualize, 
	ti.order_identifier, 
	CASE WHEN cch.order_id IS NULL THEN 'Pas remonté dans CCH' ELSE 'OK CCH' END AS verif, 
	t.device_type_name_local,
	ti.product_code, 
	ti.product_name, 
	ti.accounting_amount_received, 
	tp.payment_method_amount, 
	tp.payment_method_name,
	cch.distribution_date,
	cch_em.external_movement_date , 
	cch_em.sequence_number, 
	b.beneficiary_name, 
	b.beneficiary_code
FROM "kp-prd-redshift-reporting"."analytics".t_order_item ti 
JOIN "kp-prd-redshift-reporting"."analytics".t_order_payment tp ON ti.order_id = tp.order_id 
JOIN "kp-prd-redshift-reporting"."analytics".t_order t ON ti.order_id = t.order_id 
LEFT JOIN "kp-prd-redshift-reporting"."cch_prod_reporting"."v_distribution_sales_ezyness_nam" cch ON ti.order_identifier = cch.order_code 
LEFT JOIN "kp-prd-redshift-reporting"."cch_prod_reporting"."internal_external_movements" cch_iem ON cch_iem.lot_id = cch.lot_id
LEFT JOIN "kp-prd-redshift-reporting"."cch_prod_reporting"."external_movements_sequences" cch_em ON cch_em.sequence_number = cch_iem.sequencenumber
LEFT JOIN "kp-prd-redshift-reporting"."cch_prod_reporting"."beneficiaries" b ON b.beneficiary_id = cch_em.beneficiary_id
WHERE ti.tenant_id LIKE 'NAM%' 
	AND tp.payment_method_name IN ('Carte Bancaire','OpenPayment')	-- à voir si je zappe pas d'autres moyens de paiement bancaires
	AND tp.company_visualize LIKE '%38'
	--AND t.device_type_name_local LIKE 'TPV%'
	AND cch.order_id IS NULL
;