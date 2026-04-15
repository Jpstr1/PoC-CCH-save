import psycopg2
from db import get_connection, load_query
from exporter import upload_to_s3
from datetime import datetime


today = datetime.today().strftime("%Y-%m-%d")

# ================================================================
# En-têtes CSV — extraites des alias AS de chaque requête SQL
# ================================================================

H_0_1 = ["tenant_label", "date_controle", "date_calcul", "solde_compte_agent"]
H_0_2 = ["tenant", "date", "nb_encaissements"]

H_1_2 = ["tenant_label", "date_controle", "date_mouvement", "type_controle", "alerte",
          "description", "internal_movement_sequence", "amounts", "cch_amount", "beneficiaire"]
H_1_3 = ["tenant_label", "date_controle", "date_mouvement", "type_controle", "alerte",
          "description", "external_movement_sequence", "amounts", "difference", "beneficiaire"]
H_1_4 = ["tenant", "date_controle", "date_mouvement", "type_controle", "alerte",
          "description", "mouvement_interne", "mouvement_externe", "difference", "beneficiary"]
H_1_6 = ["tenant_label", "date_controle", "date_mouvement", "type_controle", "alerte",
          "description_controle", "internal_movement_sequence", "details_mouvement"]
H_1_7 = ["tenant_label", "date_controle", "date_mouvement", "type_controle", "alerte",
          "description", "compensation_sequence", "compensation_amount",
          "regularisation_details", "beneficiary", "flag"]
H_1_8 = ["tenant_label", "date_controle", "date_transaction_min", "type_controle", "alerte",
          "description", "date", "rrn", "montant", "count"]
H_1_9 = ["tenant_label", "date_controle", "date_mouvement_initial", "type_controle", "alerte",
          "description", "montant_initial", "beneficiaire", "total_somme", "statut"]
H_1_10 = ["tenant_label", "date_controle", "date_calculee", "type_controle", "alerte",
           "description", "description_detail", "montant_variation", "solde_fdr", "flag"]

H_2_1 = ["tenant_label", "date_controle", "last_created", "type_controle", "severite",
          "description", "impacted_element", "missing_element",
          "missing_element_external_code", "count", "montant", "numeraire_bancaire"]
H_2_2 = ["tenant_label", "date_controle", "last_created", "type_controle", "severite",
          "description", "impacted_element", "missing_element",
          "label", "count", "montant", "numeraire_bancaire"]

H_3_1 = ["tenant_label", "date_controle", "date_max", "type_controle", "severite",
          "description", "contract", "bank_contract", "count", "sum"]

H_4_1 = ["tenant_label", "date_controle", "dernier_cas", "type_controle", "alerte",
          "description", "detail1", "detail2", "detail3", "nb_anomalies", "montant"]
H_4_2 = ["tenant_label", "date_controle", "dernier_cas", "type_controle", "alerte",
          "description", "detail1", "detail2", "detail3", "nb_anomalies", "montant"]
H_4_3 = ["tenant_label", "date_controle", "dernier_cas", "type_controle", "alerte",
          "description", "detail1", "detail2", "detail3", "nb_anomalies"]
H_4_4 = ["tenant_label", "date_controle", "dernier_cas", "type_controle", "alerte",
          "description", "detail1", "detail2", "detail3", "nb_anomalies"]
H_4_5 = ["tenant_label", "date_controle", "dernier_cas", "type_controle", "alerte",
          "description", "detail1", "detail2", "detail3", "nb_anomalies"]
H_4_6 = ["tenant_label", "date_controle", "dernier_cas", "type_controle", "alerte",
          "description", "detail1", "detail2", "detail3", "nb_anomalies", "montant"]

H_5_1 = ["tenant_label", "date_controle", "date_max", "type_controle", "alerte",
          "description", "bank_contract", "verif_integration", "verif_ventilation",
          "nb_remboursements", "montant"]


def run(connection):
    cursor = connection.cursor()
    try:

        # ===================
        # 0. Etat des comptes
        # ===================
        print("START 0_1")
        cursor.execute(load_query("0_comptes.sql", "0_1_etat_des_comptes"))
        save0_0 = cursor.fetchall()

        print("START 0_2")
        cursor.execute(load_query("0_comptes.sql", "0_2_etat_des_comptes"))
        save0_1 = cursor.fetchall()


        # ==================================
        # 1. CHECK EZYNESS ET MOUVEMENTS :
        # ==================================

        # ===
        # 1.1 CONTRÔLE Solde eZyness
        # ===

        # Vérifier que les comptes bénéficiaires de versements journaliers sont à zéro.

        # cursor.execute(load_query("1_ezyness.sql", "1_1_solde_ezyness"))
        # TODO : Décommenter lorsque la requête sera prête et ajoutée au script sql.

        # save1_1 = cursor.fetchall()



        # ===
        # 1.2 CONTRÔLE Cohérence Mouvements Internes - eZyness
        # ===
        # Vérifie que le montant eZyness correspond aux mouvements internes.

        cursor.execute(load_query("1_ezyness.sql", "1_2_coherence_mouvements_internes"))
        save1_2 = cursor.fetchall()



        # ===
        # 1.3 CONTRÔLE Cohérence Mouvements Externes - eZyness
        # ===
        # Vérifie que le montant eZyness correspond aux mouvements externes.

        cursor.execute(load_query("1_ezyness.sql", "1_3_coherence_mouvements_externes"))
        save1_3 = cursor.fetchall()



        # ===
        # 1.4 CONTRÔLE Somme Mouvements Internes - Externes
        # ===
        # Vérifie que la somme totale des mouvements internes correspond à la somme totale
        # des mouvements externes du jour, sans prendre en compte les versements mensuels.

        cursor.execute(load_query("1_ezyness.sql", "1_4_somme_mouvements_internes_externes"))
        save1_4 = cursor.fetchall()



        # ===
        # 1.5 CONTRÔLE Somme Ordered Products - Mouvements Internes
        # ===

        # Vérifie que la somme des produits commandés correspond au montant des mouvements internes.

        # cursor.execute(load_query("1_ezyness.sql", "1_5_controle_somme_ordered_products"))
        # TODO : Décommenter lorsque la requête sera prête et ajoutée au script sql.

        # save1_5 = cursor.fetchall()



        # ===
        # 1.6 CONTROLE Inversion Comptes Mouvements Négatifs (et Positifs)
        # ===
        # Vérifie que lorsqu'un mouvement est "négatif", le mouvement se fait bien en inversant
        # les comptes à créditer-débiter, mais qu'en revanche l'inversion ne se fait pas lorsqu'il est positif.

        cursor.execute(load_query("1_ezyness.sql", "1_6_inversion_comptes_mouvements"))
        save1_6 = cursor.fetchall()



        # ===
        # 1.7 CONTROLE Régularisation des compensations
        # ===
        # Vérifie qu'une compensation est faite (fonds sortis du fond de roulement),
        # la régularisation (récupération des fonds) se fait bien.

        cursor.execute(load_query("1_ezyness.sql", "1_7_regularisation_compensations"))
        save1_7 = cursor.fetchall()



        # ===
        # 1.8 CONTROLE RRN en double dans eZyness
        # ===
        # Vérifie si des paiements sont remontés avec le même RRN sur un même tenant.

        cursor.execute(load_query("1_ezyness.sql", "1_8_rrn_en_double"))
        save1_8 = cursor.fetchall()



        # ===
        # 1.9 CONTROLE Reversals
        # ===
        # Vérifie s'il y a eu des reversals et s'ils ont été régularisés.

        cursor.execute(load_query("1_ezyness.sql", "1_9_reversals"))
        save1_9 = cursor.fetchall()



        # ===
        # 1.10. CONTROLE Fond de roulement
        # ===
        # Vérifie si le fond de roulement a été utilisé.

        cursor.execute(load_query("1_ezyness.sql", "1_10_fond_de_roulement"))
        save1_10 = cursor.fetchall()




        # ==================================
        # 2. CHECK CCH ET OPERATIONS INVALIDES
        # ==================================

        # ===
        # 2.1 CONTRÔLE Opérations Invalides Référentiel
        # ===

        # Vérifie les opérations invalides dont le motif contient "n'est pas"

        cursor.execute(load_query("2_operations_invalides.sql", "2_1_operations_invalides_referentiel"))
        save2_1 = cursor.fetchall()




        # ===
        # 2.2 CONTRÔLE Opérations Invalides Autres
        # ===

        # Vérifie les opérations invalides dont le motif ne contient pas "n'est pas".

        cursor.execute(load_query("2_operations_invalides.sql", "2_2_operations_invalides_autres"))
        save2_2 = cursor.fetchall()




        # ===============================
        # 3 CHECK PAIEMENTS SANS COMMANDE
        # ===============================

        # =====
        # 3.1 CONTRÔLE Paiements sans commande
        # =====

        # Repère les paiements Ezyness CASHIN_BY_CARD qui ne sont liés à aucune commande existante.

        cursor.execute(load_query("3_paiements_sans_commande.sql", "3_1_paiements_sans_commande"))
        save3_1 = cursor.fetchall()



        # ===============================
        # 4 CHECK COMMANDES NON REPARTIES
        # ===============================

        # =====
        # 4.1 CONTRÔLE Produit à l'usage mais règle distribution incorrecte
        # =====

        # Vérifie les produits commandés en attente de validation mais dont la règle est à la distribution.

        cursor.execute(load_query("4_commandes_non_reparties.sql", "4_1_produit_a_l_usage_mais_regle_distribution_incorrecte"))
        save4_1 = cursor.fetchall()


        # =====
        # 4.2 CONTRÔLE Validations trouvées mais ne répartissent pas (usage_state = 0)
        # =====

        # Vérifie le cas où les validations existent mais la commande n'a pas été répartie.

        cursor.execute(load_query("4_commandes_non_reparties.sql", "4_2_validations_trouvées_mais_ne_repartissent_pas"))
        save4_2 = cursor.fetchall()


        # =====
        # 4.3 CONTRÔLE Validations manquantes
        # =====

        # Vérifie le cas où la validation est simplement manquante.

        cursor.execute(load_query("4_commandes_non_reparties.sql", "4_3_validations_manquantes"))
        save4_3 = cursor.fetchall()


        # =====
        # 4.4 CONTRÔLE Incohérence nombre d'unités
        # =====

        # Vérifie le cas où le nombre d'unités de la validation ne correspond pas au nombre d'unités commandées.

        cursor.execute(load_query("4_commandes_non_reparties.sql", "4_4_incoherence_nombre_unites"))
        save4_4 = cursor.fetchall()


        # =====
        # 4.5 CONTRÔLE Délai max dépassé mais pas ventilé
        # =====

        # Vérifie le cas où les produits dépassent le délai max de répartition mais n'ont pas été ventilés correctement.

        cursor.execute(load_query("4_commandes_non_reparties.sql", "4_5_delai_max_depasse_mais_pas_ventile"))
        save4_5 = cursor.fetchall()  # -> TODO : Discuter du bug sur cette requête, à voir si on la corrige ou si on la retire du PoC.


        # =====
        # 4.6 CONTRÔLE Produit commandé à la distribution ne répartit pas
        # =====

        # Vérifie si des produits avec une règle de répartition à la distribution ne répartissent pas.

        cursor.execute(load_query("4_commandes_non_reparties.sql", "4_6_commande_distribution_ne_repartit_pas"))
        save4_6 = cursor.fetchall()



        # ===============================
        # 5 CHECK REMBOURSEMENTS
        # ===============================

        # Vérifie que les commandes inverses liées aux remboursements émis ont bien été intégrées et traitées.

        cursor.execute(load_query("5_remboursements.sql", "5_1_remboursements"))
        save5_1 = cursor.fetchall()



        # # ===============================
        # # 6 CHECK RAPPORTS QUICKSIGHT
        # # ===============================

        # # ======
        # # 6.1 CONTRÔLE Égalité entre des tableaux Versements et Calculs de Répartition
        # # ======

        # # Vérifie en base Redshift que le montant d'un versement est bien égal à la somme des commandes réparties ventilées dans ce mouvement.

        # cursor.execute(load_query("6_rapports_quicksight.sql", "6_1_egalite_entre_tableaux_versements_et_calculs_de_repartition"))

        # save6_1 = cursor.fetchall() -> TODO : Besoin de la connexion à Redshift pour exécuter cette requête, à voir comment faire dans le PoC.



        # # ======
        # # 6.2 CONTRÔLE Données manquantes entre Répartition des recettes bancaires et Visualisation des ventes
        # # ======

        # # Compare les données entre la base Redshift analytics et cch_reporting et retourne les ventes manquantes dans cch_reporting

        # cursor.execute(load_query("6_rapports_quicksight.sql", "6_2_donnees_manquantes_entre_repartitions_recettes_banquaires_et_visualisation_ventes"))

        # save6_2 = cursor.fetchall() -> TODO : Besoin de la connexion à Redshift pour exécuter cette requête, à voir comment faire dans le PoC.


        # save6_1_by_tenant = {}  -> TODO : Décommenter quand prêt
        # for row in save6_1:
        #     tenant_label = row[2]  # colonne tenant_name
        #     save6_1_by_tenant.setdefault(tenant_label, []).append(row)

        # save6_2_by_tenant = {} -> TODO : Décommenter quand prêt
        # for row in save6_2:
        #     tenant_label = row[0]  # colonne tenant_id
        #     save6_2_by_tenant.setdefault(tenant_label, []).append(row)



        save0_0_by_tenant = {}
        for row in save0_0:
            tenant_label = row[0]
            save0_0_by_tenant.setdefault(tenant_label, []).append(row)

        save0_1_by_tenant = {}
        for row in save0_1:
            tenant_label = row[0]
            save0_1_by_tenant.setdefault(tenant_label, []).append(row)


        # ================================================================
        # Boucle par tenant
        # ================================================================
        tenants = ["NAM", "RGE", "BZH"]
        for tenant in tenants:

            # ===================
            # 0. État des comptes
            # ===================
            upload_to_s3(f"exports/{today}/{tenant}/0_1_solde.csv",    save0_0_by_tenant.get(tenant, []), H_0_1)
            upload_to_s3(f"exports/{today}/{tenant}/0_2_paiements.csv", save0_1_by_tenant.get(tenant, []), H_0_2)

            # ==============================
            # 6. CHECK RAPPORTS QUICKSIGHT -> TODO : FIX
            # ==============================
            # upload_to_s3(
            #     f"exports/{today}/{tenant}/6_1_controle_egalite_versements_calculs_repartition.csv",
            #     save6_1_by_tenant.get(tenant, [])
            # )
            # upload_to_s3(
            #     f"exports/{today}/{tenant}/6_2_controle_donnees_manquantes_repartition_recettes_ventes.csv",
            #     save6_2_by_tenant.get(tenant, [])
            # )

        # ================================================================
        # En dehors de la boucle — résultats multi-tenant
        # ================================================================

        # ==================================
        # 1. CHECK EZYNESS ET MOUVEMENTS
        # ==================================
        # upload_to_s3(f"exports/{today}/global/controle_solde_eZyness.csv", save1_1, H_1_1)  # en cours de rédaction
        upload_to_s3(f"exports/{today}/global/1_1_coherence_mouvements_internes.csv",   save1_2,  H_1_2)
        upload_to_s3(f"exports/{today}/global/1_2_coherence_mouvements_externes.csv",   save1_3,  H_1_3)
        upload_to_s3(f"exports/{today}/global/1_3_controle_somme_mouvements_internes.csv", save1_4, H_1_4)
        # upload_to_s3(f"exports/{today}/global/1_4_controle_somme_ordered_products.csv", save1_5, H_1_5)  # en cours de rédaction
        upload_to_s3(f"exports/{today}/global/1_5_controle_inversion_comptes_mouvements.csv", save1_6, H_1_6)
        upload_to_s3(f"exports/{today}/global/1_6_controle_regularisation_compensations.csv", save1_7, H_1_7)
        upload_to_s3(f"exports/{today}/global/1_7_controle_RRN_en_double_eZyness.csv",  save1_8,  H_1_8)
        upload_to_s3(f"exports/{today}/global/1_8_controle_reversals.csv",              save1_9,  H_1_9)
        upload_to_s3(f"exports/{today}/global/1_9_controle_fond_de_roulement.csv",      save1_10, H_1_10)

        # ==================================
        # 2. CHECK CCH ET OPERATIONS INVALIDES
        # ==================================
        upload_to_s3(f"exports/{today}/global/2_1_controle_operations_invalides_referentiel.csv", save2_1, H_2_1)
        upload_to_s3(f"exports/{today}/global/2_2_controle_operations_invalides_autres.csv",      save2_2, H_2_2)

        # ===============================
        # 3. CHECK PAIEMENTS SANS COMMANDE
        # ===============================
        upload_to_s3(f"exports/{today}/global/3_1_controle_paiements_sans_commande.csv", save3_1, H_3_1)

        # ===============================
        # 4. CHECK COMMANDES NON REPARTIES
        # ===============================
        upload_to_s3(f"exports/{today}/global/4_1_controle_produit_usage_regle_distribution_incorrecte.csv", save4_1, H_4_1)
        upload_to_s3(f"exports/{today}/global/4_2_controle_validations_trouvees_ne_repartissent_pas.csv",    save4_2, H_4_2)
        upload_to_s3(f"exports/{today}/global/4_3_controle_validations_manquantes.csv",                      save4_3, H_4_3)
        upload_to_s3(f"exports/{today}/global/4_4_controle_incoherence_nombre_unites.csv",                   save4_4, H_4_4)
        upload_to_s3(f"exports/{today}/global/4_5_controle_delai_max_depasse_pas_ventile.csv",               save4_5, H_4_5)  # -> TODO : FIX
        upload_to_s3(f"exports/{today}/global/4_6_controle_commande_distribution_ne_repartit_pas.csv",       save4_6, H_4_6)

        # ===============================
        # 5. CHECK REMBOURSEMENTS
        # ===============================
        upload_to_s3(f"exports/{today}/global/5_1_controle_remboursements_non_regularises.csv", save5_1, H_5_1)

    except psycopg2.Error as e:
        print(f"[ERREUR DB] {e}")
    except Exception as e:
        print(f"[ERREUR] {e}")