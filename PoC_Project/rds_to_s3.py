import psycopg2
from db import load_query
from exporter import upload_stream_to_s3
from datetime import datetime

today = datetime.today().strftime("%Y-%m-%d")

# ================================================================
# Headers
# ================================================================

H_0_1 = ["tenant_label", "date_controle", "date_calcul", "solde_compte_agent"]
H_0_2 = ["tenant", "date", "nb_encaissements"]

H_1_2 = [
    "tenant_label",
    "date_controle",
    "date_mouvement",
    "type_controle",
    "alerte",
    "description",
    "internal_movement_sequence",
    "amounts",
    "cch_amount",
    "beneficiaire",
]
H_1_3 = [
    "tenant_label",
    "date_controle",
    "date_mouvement",
    "type_controle",
    "alerte",
    "description",
    "external_movement_sequence",
    "amounts",
    "difference",
    "beneficiaire",
]
H_1_4 = [
    "tenant",
    "date_controle",
    "date_mouvement",
    "type_controle",
    "alerte",
    "description",
    "mouvement_interne",
    "mouvement_externe",
    "difference",
    "beneficiary",
]
H_1_6 = [
    "tenant_label",
    "date_controle",
    "date_mouvement",
    "type_controle",
    "alerte",
    "description_controle",
    "internal_movement_sequence",
    "details_mouvement",
]
H_1_7 = [
    "tenant_label",
    "date_controle",
    "date_mouvement",
    "type_controle",
    "alerte",
    "description",
    "compensation_sequence",
    "compensation_amount",
    "regularisation_details",
    "beneficiary",
    "flag",
]
H_1_8 = [
    "tenant_label",
    "date_controle",
    "date_transaction_min",
    "type_controle",
    "alerte",
    "description",
    "date",
    "rrn",
    "montant",
    "count",
]
H_1_9 = [
    "tenant_label",
    "date_controle",
    "date_mouvement_initial",
    "type_controle",
    "alerte",
    "description",
    "montant_initial",
    "beneficiaire",
    "total_somme",
    "statut",
]
H_1_10 = [
    "tenant_label",
    "date_controle",
    "date_calculee",
    "type_controle",
    "alerte",
    "description",
    "description_detail",
    "montant_variation",
    "solde_fdr",
    "flag",
]

H_2_1 = [
    "tenant_label",
    "date_controle",
    "last_created",
    "type_controle",
    "severite",
    "description",
    "impacted_element",
    "missing_element",
    "missing_element_external_code",
    "count",
    "montant",
    "numeraire_bancaire",
]
H_2_2 = [
    "tenant_label",
    "date_controle",
    "last_created",
    "type_controle",
    "severite",
    "description",
    "impacted_element",
    "missing_element",
    "label",
    "count",
    "montant",
    "numeraire_bancaire",
]

H_3_1 = [
    "tenant_label",
    "date_controle",
    "date_max",
    "type_controle",
    "severite",
    "description",
    "contract",
    "bank_contract",
    "count",
    "sum",
]

H_4_1 = [
    "tenant_label",
    "date_controle",
    "dernier_cas",
    "type_controle",
    "alerte",
    "description",
    "detail1",
    "detail2",
    "detail3",
    "nb_anomalies",
    "montant",
]
H_4_2 = H_4_1
H_4_3 = [
    "tenant_label",
    "date_controle",
    "dernier_cas",
    "type_controle",
    "alerte",
    "description",
    "detail1",
    "detail2",
    "detail3",
    "nb_anomalies",
]
H_4_4 = H_4_3
H_4_5 = H_4_3
H_4_6 = H_4_1

H_5_1 = [
    "tenant_label",
    "date_controle",
    "date_max",
    "type_controle",
    "alerte",
    "description",
    "bank_contract",
    "verif_integration",
    "verif_ventilation",
    "nb_remboursements",
    "montant",
]

# ================================================================
# Fonction générique streaming
# ================================================================

def stream_query_to_s3(connection, query, key, headers, batch_size=5000):
    cursor = connection.cursor(name=f"cursor_{abs(hash(key))}")
    cursor.execute(query)
    upload_stream_to_s3(f"{key}.csv", cursor, headers, batch_size)
    cursor.close()



# ================================================================
# RUN
# ================================================================


def run(connection):
    try:

        # ===================
        # 0. Etat des comptes
        # ===================
        stream_query_to_s3(
            connection,
            load_query("0_comptes.sql", "0_1_etat_des_comptes"),
            f"exports/{today}/0_1_etat_des_comptes",
            H_0_1,
        )

        stream_query_to_s3(
            connection,
            load_query("0_comptes.sql", "0_2_etat_des_comptes"),
            f"exports/{today}/0_2_etat_des_comptes",
            H_0_2,
        )

        # ==================================
        # 1. CHECK EZYNESS ET MOUVEMENTS :
        # ==================================

        # ===
        # 1.1 CONTRÔLE Solde eZyness
        # ===

        # Vérifier que les comptes bénéficiaires de versements journaliers sont à zéro.

        # stream_query_to_s3(
        #     connection,
        #     load_query("1_ezyness.sql", "1_1_solde_ezyness"),
        #     f"exports/{today}/global/1_1",
        #     H_1_1,
        # )
        # TODO : Décommenter lorsque la requête sera prête et ajoutée au script sql + ajouter les headers.

        # ===
        # 1.2 CONTRÔLE Cohérence Mouvements Internes - eZyness
        # ===
        # Vérifie que le montant eZyness correspond aux mouvements internes.
        stream_query_to_s3(
            connection,
            load_query("1_ezyness.sql", "1_2_coherence_mouvements_internes"),
            f"exports/{today}/global/1_2_coherence_mouvements_internes",
            H_1_2,
        )

        # ===
        # 1.3 CONTRÔLE Cohérence Mouvements Externes - eZyness
        # ===
        # Vérifie que le montant eZyness correspond aux mouvements externes.
        stream_query_to_s3(
            connection,
            load_query("1_ezyness.sql", "1_3_coherence_mouvements_externes"),
            f"exports/{today}/global/1_3_coherence_mouvements_externes",
            H_1_3,
        )

        # ===
        # 1.4 CONTRÔLE Somme Mouvements Internes - Externes
        # ===
        # Vérifie que la somme totale des mouvements internes correspond à la somme totale
        # des mouvements externes du jour, sans prendre en compte les versements mensuels.
        stream_query_to_s3(
            connection,
            load_query("1_ezyness.sql", "1_4_somme_mouvements_internes_externes"),
            f"exports/{today}/global/1_4_somme_mouvements_internes_externes",
            H_1_4,
        )

        # ===
        # 1.5 CONTRÔLE Somme Ordered Products - Mouvements Internes
        # ===

        # Vérifie que la somme des produits commandés correspond au montant des mouvements internes.
        # stream_query_to_s3(
        #     connection,
        #     load_query("1_ezyness.sql", "1_5_controle_somme_ordered_products"),
        #     f"exports/{today}/global/1_5",
        #     H_1_5,
        # )
        # TODO : Décommenter lorsque la requête sera prête et ajoutée au script sql + ajouter les headers.

        # ===
        # 1.6 CONTROLE Inversion Comptes Mouvements Négatifs (et Positifs)
        # ===
        # Vérifie que lorsqu'un mouvement est "négatif", le mouvement se fait bien en inversant
        # les comptes à créditer-débiter, mais qu'en revanche l'inversion ne se fait pas lorsqu'il est positif.
        stream_query_to_s3(
            connection,
            load_query("1_ezyness.sql", "1_6_inversion_comptes_mouvements"),
            f"exports/{today}/global/1_6_inversion_comptes_mouvements",
            H_1_6,
        )

        # ===
        # 1.7 CONTROLE Régularisation des compensations
        # ===
        # Vérifie qu'une compensation est faite (fonds sortis du fond de roulement),
        # la régularisation (récupération des fonds) se fait bien.
        stream_query_to_s3(
            connection,
            load_query("1_ezyness.sql", "1_7_regularisation_compensations"),
            f"exports/{today}/global/1_7_regularisation_compensations",
            H_1_7,
        )

        # ===
        # 1.8 CONTROLE RRN en double dans eZyness
        # ===
        # Vérifie si des paiements sont remontés avec le même RRN sur un même tenant.
        stream_query_to_s3(
            connection,
            load_query("1_ezyness.sql", "1_8_rrn_en_double"),
            f"exports/{today}/global/1_8_rrn_en_double",
            H_1_8,
        )

        # ===
        # 1.9 CONTROLE Reversals
        # ===
        # Vérifie s'il y a eu des reversals et s'ils ont été régularisés.
        stream_query_to_s3(
            connection,
            load_query("1_ezyness.sql", "1_9_reversals"),
            f"exports/{today}/global/1_9_reversals",
            H_1_9,
        )

        # ===
        # 1.10. CONTROLE Fond de roulement
        # ===
        # Vérifie si le fond de roulement a été utilisé.
        stream_query_to_s3(
            connection,
            load_query("1_ezyness.sql", "1_10_fond_de_roulement"),
            f"exports/{today}/global/1_10_fond_de_roulement",
            H_1_10,
        )

        # ==================================
        # 2. CHECK CCH ET OPERATIONS INVALIDES
        # ==================================

        # ===
        # 2.1 CONTRÔLE Opérations Invalides Référentiel
        # ===

        # Vérifie les opérations invalides dont le motif contient "n'est pas"
        stream_query_to_s3(
            connection,
            load_query(
                "2_operations_invalides.sql", "2_1_operations_invalides_referentiel"
            ),
            f"exports/{today}/global/2_1_operations_invalides_referentiel",
            H_2_1,
        )

        # ===
        # 2.2 CONTRÔLE Opérations Invalides Autres
        # ===

        # Vérifie les opérations invalides dont le motif ne contient pas "n'est pas".
        stream_query_to_s3(
            connection,
            load_query("2_operations_invalides.sql", "2_2_operations_invalides_autres"),
            f"exports/{today}/global/2_2_operations_invalides_autres",
            H_2_2,
        )

        # ===============================
        # 3 CHECK PAIEMENTS SANS COMMANDE
        # ===============================

        # =====
        # 3.1 CONTRÔLE Paiements sans commande
        # =====

        # Repère les paiements Ezyness CASHIN_BY_CARD qui ne sont liés à aucune commande existante.
        stream_query_to_s3(
            connection,
            load_query("3_paiements_sans_commande.sql", "3_1_paiements_sans_commande"),
            f"exports/{today}/global/3_1_paiements_sans_commande",
            H_3_1,
        )

        # ===============================
        # 4 CHECK COMMANDES NON REPARTIES
        # ===============================

        # =====
        # 4.1 CONTRÔLE Produit à l'usage mais règle distribution incorrecte
        # =====

        # Vérifie les produits commandés en attente de validation mais dont la règle est à la distribution.
        stream_query_to_s3(
            connection,
            load_query(
                "4_commandes_non_reparties.sql",
                "4_1_produit_a_l_usage_mais_regle_distribution_incorrecte",
            ),
            f"exports/{today}/global/4_1_produit_a_l_usage_mais_regle_distribution_incorrecte",
            H_4_1,
        )

        # =====
        # 4.2 CONTRÔLE Validations trouvées mais ne répartissent pas (usage_state = 0)
        # =====

        # Vérifie le cas où les validations existent mais la commande n'a pas été répartie.
        stream_query_to_s3(
            connection,
            load_query(
                "4_commandes_non_reparties.sql",
                "4_2_validations_trouvées_mais_ne_repartissent_pas",
            ),
            f"exports/{today}/global/4_2_validations_trouvées_mais_ne_repartissent_pas",
            H_4_2,
        )

        # =====
        # 4.3 CONTRÔLE Validations manquantes
        # =====

        # Vérifie le cas où la validation est simplement manquante.
        stream_query_to_s3(
            connection,
            load_query("4_commandes_non_reparties.sql", "4_3_validations_manquantes"),
            f"exports/{today}/global/4_3_validations_manquantes",
            H_4_3,
        )

        # =====
        # 4.4 CONTRÔLE Incohérence nombre d'unités
        # =====

        # Vérifie le cas où le nombre d'unités de la validation ne correspond pas au nombre d'unités commandées.
        stream_query_to_s3(
            connection,
            load_query(
                "4_commandes_non_reparties.sql", "4_4_incoherence_nombre_unites"
            ),
            f"exports/{today}/global/4_4_incoherence_nombre_unites",
            H_4_4,
        )

        # =====
        # 4.5 CONTRÔLE Délai max dépassé mais pas ventilé
        # =====

        # Vérifie le cas où les produits dépassent le délai max de répartition mais n'ont pas été ventilés correctement.
        stream_query_to_s3(
            connection,
            load_query(
                "4_commandes_non_reparties.sql",
                "4_5_delai_max_depasse_mais_pas_ventile",
            ),
            f"exports/{today}/global/4_5_delai_max_depasse_mais_pas_ventile",  # -> TODO : Discuter du bug sur cette requête, à voir si on la corrige.
            H_4_5,
        )

        # =====
        # 4.6 CONTRÔLE Produit commandé à la distribution ne répartit pas
        # =====

        # Vérifie si des produits avec une règle de répartition à la distribution ne répartissent pas.
        stream_query_to_s3(
            connection,
            load_query(
                "4_commandes_non_reparties.sql",
                "4_6_commande_distribution_ne_repartit_pas",
            ),
            f"exports/{today}/global/4_6_commande_distribution_ne_repartit_pas",
            H_4_6,
        )

        # ===============================
        # 5 CHECK REMBOURSEMENTS
        # ===============================

        # Vérifie que les commandes inverses liées aux remboursements émis ont bien été intégrées et traitées.
        stream_query_to_s3(
            connection,
            load_query("5_remboursements.sql", "5_1_remboursements"),
            f"exports/{today}/global/5_1_remboursements",
            H_5_1,
        )
        
    except psycopg2.Error as e:
        print(f"[ERREUR DB] {e}")
    except Exception as e:
        print(f"[ERREUR] {e}")