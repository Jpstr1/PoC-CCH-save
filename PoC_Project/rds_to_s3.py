import csv
import io
import re
import unicodedata

import psycopg2
from db import load_query
from exporter import upload_reader_to_s3, upload_stream_to_s3
from datetime import datetime

today = datetime.today().strftime("%Y-%m-%d")

# ================================================================
# Headers
# ================================================================

H_0_1 = ["Tenant", "Date contrôle", "Solde"]
H_0_2 = ["Tenant", "Nombre"]

# HEADERS_MOUVEMENTS = [
#     "Tenant",
#     "Date du contrôle",
#     "Date du mouvement",
#     # "Type de contrôle",
#     "Alerte",
#     # "Description",
#     "Numéro séquence",
#     "Montants",
#     "Différence",
#     "Bénéficiaire",
#     "Notes",
#     "Statut",
#     "Jira",
# ]

# 1_2_coherence_mouvements_internes
HEADERS_1_2 = [
    "Tenant",
    "Date contrôle",
    "Date du mouvement",
    "Alerte",
    "Numéro séquence",
    "Montant Ezyness",
    "Montant CCH",
    "Différence",
    "Bénéficiaire",
    "Statut",
]

# 1_3_coherence_mouvements_externes
HEADERS_1_3 = [
    "Tenant",
    "Date contrôle",
    "Date du mouvement",
    "Alerte",
    "Numéro séquence",
    "Montant Ezyness",
    "Montant CCH",
    "Différence",
    "Bénéficiaire",
    "Statut",
]

# 1_4_somme_mouvements_internes_externes
HEADERS_1_4 = [
    "Tenant",
    "Date contrôle",
    "Date du mouvement",
    "Type de contrôle",
    "Alerte",
    "Mouvement interne",
    "Mouvement externe",
    "Différence",
    "Bénéficiaire",
    "Statut",
]

# 1_6_inversion_comptes_mouvements
HEADERS_1_6 = [
    "Tenant",
    "Date contrôle",
    "Date du mouvement",
    "Type de contrôle",
    "Alerte",
    "Séquence / Bénéficiaire",
    "Détails mouvement",
    "Statut",
]

# 1_7_regularisation_compensations
HEADERS_1_7 = [
    "Tenant",
    "Date contrôle",
    "Date du mouvement",
    "Alerte",
    "Séquence compensation",
    "Montant compensation",
    "Séquence régularisation",
    "Montant régularisation",
    "Bénéficiaire",
    "Flag",
    "Statut",
]

# 1_8_rrn_en_double
HEADERS_1_8 = [
    "Tenant",
    "Date contrôle",
    "Date transaction min",
    "Type de contrôle",
    "Alerte",
    "Date min",
    "Date max",
    "RRN",
    "Montant",
    "Nombre d'occurrences",
    "Statut",
]

# 1_9_reversals
HEADERS_1_9 = [
    "Tenant",
    "Date contrôle",
    "Date mouvement initial",
    "Type de contrôle",
    "Alerte",
    "Description",
    "Montant initial",
    "Bénéficiaire",
    "Somme totale",
    "Statut",
]

# 1_10_fond_de_roulement
HEADERS_1_10 = [
    "Tenant",
    "Date contrôle",
    "Date calcul",
    "Alerte",
    "Description",
    "Détail description",
    "Montant variation",
    "Solde FDR",
    "Flag",
    "Statut",
]


H_2_1 = [
    "Tenant",
    "Date contrôle",
    "Date Dernière OI",
    "Type de contrôle",
    "Alerte",
    "Description",
    "Élément impacté",
    "Missing Element",
    "Status / MissingElementExternalCode",
    "Nombre",
    "Montant",
    "Numéraire / Bancaire",
]
H_2_2 = [
    "Tenant",
    "Date contrôle",
    "Date Dernière OI",
    "Type de contrôle",
    "Alerte",
    "Description",
    "Élément impacté",
    "Missing Element",
    "Status / MissingElementExternalCode",
    "Nombre",
    "Montant",
    "Numéraire / Bancaire",
]

H_3_1 = [
    "Tenant",
    "Date contrôle",
    "Date Dernière Transac",
    "Type de contrôle",
    "Alerte",
    "Description",
    "Contrat",
    "Contrat bancaire",
    "Nb de Ventes",
    "Montant Total",
]

HEADERS_COMMANDES_NON_REPARTIES = [
    "Tenant",
    "Date contrôle",
    "Dernier cas",
    "Type de contrôle",
    "Alerte",
    "Description",
    "Fournisseur",
    "Point of Sale",
    "Nb Anomalies",
    "Montant",
]

HEADERS_COMMANDES_NON_REPARTIES_SANS_MONTANT = [
    "Tenant",
    "Date contrôle",
    "Dernier cas",
    "Type de contrôle",
    "Alerte",
    "Description",
    "Fournisseur",
    "Point of Sale",
    "Nb Anomalies",
]

H_5_1 = [
    "Tenant",
    "Date contrôle",
    "Dernier cas",
    "Type de contrôle",
    "Alerte",
    "Description",
    "Contrat Bancaire",
    "État Intégration",
    "État Ventilation",
    "Nb remboursements",
    "Montant",
]

# ================================================================
# Fonction générique streaming
# ================================================================

def stream_query_to_s3(connection, query, key, headers, batch_size=5000):
    cursor = connection.cursor(name=f"cursor_{abs(hash(key))}")
    cursor.execute(query)
    upload_stream_to_s3(f"{key}.csv", cursor, headers, batch_size)
    cursor.close()


QUERY_JOBS = [
    # Liste centralisée des contrôles à exécuter.
    # Chaque entrée décrit :
    # - le fichier SQL source,
    # - le nom de la requête (balise -- name: ...),
    # - les en-têtes métier attendus pour ce contrôle.
    {
        "sql_file": "0_comptes.sql",
        "query_name": "0_1_etat_des_comptes",
        "headers": H_0_1,
    },
    {
        "sql_file": "0_comptes.sql",
        "query_name": "0_2_etat_des_comptes",
        "headers": H_0_2,
    },
    {
        "sql_file": "1_ezyness.sql",
        "query_name": "1_2_coherence_mouvements_internes",
        "headers": HEADERS_1_2,
    },
    {
        "sql_file": "1_ezyness.sql",
        "query_name": "1_3_coherence_mouvements_externes",
        "headers": HEADERS_1_3,
    },
    {
        "sql_file": "1_ezyness.sql",
        "query_name": "1_4_somme_mouvements_internes_externes",
        "headers": HEADERS_1_4,
    },
    {
        "sql_file": "1_ezyness.sql",
        "query_name": "1_6_inversion_comptes_mouvements",
        "headers": HEADERS_1_6,
    },
    {
        "sql_file": "1_ezyness.sql",
        "query_name": "1_7_regularisation_compensations",
        "headers": HEADERS_1_7,
    },
    {
        "sql_file": "1_ezyness.sql",
        "query_name": "1_8_rrn_en_double",
        "headers": HEADERS_1_8,
    },
    {
        "sql_file": "1_ezyness.sql",
        "query_name": "1_9_reversals",
        "headers": HEADERS_1_9,
    },
    {
        "sql_file": "1_ezyness.sql",
        "query_name": "1_10_fond_de_roulement",
        "headers": HEADERS_1_10,
    },
    {
        "sql_file": "2_operations_invalides.sql",
        "query_name": "2_1_operations_invalides_referentiel",
        "headers": H_2_1,
    },
    {
        "sql_file": "2_operations_invalides.sql",
        "query_name": "2_2_operations_invalides_autres",
        "headers": H_2_2,
    },
    {
        "sql_file": "3_paiements_sans_commande.sql",
        "query_name": "3_1_paiements_sans_commande",
        "headers": H_3_1,
    },
    {
        "sql_file": "4_commandes_non_reparties.sql",
        "query_name": "4_1_produit_a_l_usage_mais_regle_distribution_incorrecte",
        "headers": HEADERS_COMMANDES_NON_REPARTIES,
    },
    {
        "sql_file": "4_commandes_non_reparties.sql",
        "query_name": "4_2_validations_trouvées_mais_ne_repartissent_pas",
        "headers": HEADERS_COMMANDES_NON_REPARTIES,
    },
    {
        "sql_file": "4_commandes_non_reparties.sql",
        "query_name": "4_3_validations_manquantes",
        "headers": HEADERS_COMMANDES_NON_REPARTIES_SANS_MONTANT,
    },
    {
        "sql_file": "4_commandes_non_reparties.sql",
        "query_name": "4_4_incoherence_nombre_unites",
        "headers": HEADERS_COMMANDES_NON_REPARTIES_SANS_MONTANT,
    },
    {
        "sql_file": "4_commandes_non_reparties.sql",
        "query_name": "4_5_delai_max_depasse_mais_pas_ventile",
        "headers": HEADERS_COMMANDES_NON_REPARTIES_SANS_MONTANT,
    },
    {
        "sql_file": "4_commandes_non_reparties.sql",
        "query_name": "4_6_commande_distribution_ne_repartit_pas",
        "headers": HEADERS_COMMANDES_NON_REPARTIES,
    },
    {
        "sql_file": "5_remboursements.sql",
        "query_name": "5_1_remboursements",
        "headers": H_5_1,
    },
]

COMMON_COLUMNS = [
    # Schéma consolidé compact:
    # - contexte commun,
    # - mesures QuickSight stables,
    # - quelques champs d'information génériques.
    "controle_id",
    "tenant",
    "date_controle",
    "date_premiere_occurrence",
    "date_derniere_occurrence",
    "severite",
    "count_value",
    "amount_value",
    "diff_value",
    "info1",
    "info2",
    "info3",
    "info4",
    "info5",
    "info6",
]

CONTEXT_COLUMN_ALIASES = {
    "tenant": "tenant",
    "tenant_label": "tenant",
    "date_controle": "date_controle",
    "alerte": "severite",
    "severite": "severite",
}

FIRST_OCCURRENCE_CANDIDATES = [
    "date_min",
    "date_transaction_min",
    "date_mouvement_initial",
    "date_mouvement",
    "date_du_mouvement",
    "date_calcul",
    "date",
    "dernier_cas",
    "date",
]

LAST_OCCURRENCE_CANDIDATES = [
    # Priorité aux bornes "max" réelles quand elles existent.
    "date_max",
    "dernier_cas",
    "date_derniere_transac",
    "date_derniere_oi",
    "date_mouvement",
    "date_du_mouvement",
    "date_calcul",
    "date",
    "date_max_sans_commande",
    "date_max_validations_manquantes",
]



def _normalize_sql_column_name(name):
    # Compatibilité psycopg2: description peut exposer .name (v3)
    # ou un tuple dont l'index 0 contient le nom de colonne (v2).
    if hasattr(name, "name"):
        raw_name = name.name
    elif isinstance(name, tuple):
        raw_name = name[0]
    else:
        raw_name = name
    return _normalize_column_name(str(raw_name))


def _strip_trailing_semicolon(query):
    stripped = query.strip()
    return stripped[:-1] if stripped.endswith(";") else stripped
def _get_sql_columns(connection, query):
    # Sur certains curseurs nommés PostgreSQL, description est vide.
    # On récupère donc les noms via un curseur standard en LIMIT 0.
    wrapped = f"SELECT * FROM ({_strip_trailing_semicolon(query)}) _q LIMIT 0"
    cursor = connection.cursor()
    try:
        cursor.execute(wrapped)
        return [_normalize_sql_column_name(col) for col in (cursor.description or [])]
    finally:
        cursor.close()

COUNT_CANDIDATES = [
    "nombre",
    "count"
    "nb_anomalies",
    "nb_de_ventes",
    "nb_remboursements",
    "nombre_d_occurrences",
    "nombre_encaissements",
]

AMOUNT_CANDIDATES = [
    "montant",
    "montant_total",
    "montant_ezyness",
    "montant_cch",
    "montant_initial",
    "somme_totale",
    "solde",
    "solde_compte_agent",
    "solde_fdr",
    "mouvement_interne",
    "mouvement_externe",
]

DIFF_CANDIDATES = [
    "difference",
    "cch_amount",
    "montant_variation",
]


def _normalize_column_name(name):
    # Objectif : transformer un label métier (avec accents/espaces) en nom stable.
    # Exemple : "Date du contrôle" -> "date_du_controle"
    # Pourquoi ?
    # - éviter les caractères spéciaux fragiles dans certains outils BI,
    # - obtenir une convention homogène (snake_case).
    normalized = unicodedata.normalize("NFKD", name)
    ascii_name = normalized.encode("ascii", "ignore").decode("ascii")
    snake_case = re.sub(r"[^a-zA-Z0-9]+", "_", ascii_name).strip("_").lower()
    return snake_case or "colonne"


def _build_consolidated_schema(jobs):
    # Schéma fixe pour stabiliser la consommation QuickSight.
    return COMMON_COLUMNS.copy()


def _prepare_jobs(jobs, schema):
    # Prépare un mapping "rapide" entre :
    # - les colonnes de sortie d'une requête,
    # - leur position dans le schéma global.
    #
    # On fait ce calcul UNE FOIS ici (pré-calcul),
    # plutôt que de recalculer à chaque ligne exportée.
    prepared = []
    column_index = {column: idx for idx, column in enumerate(schema)}
    for job in jobs:
        headers = job["headers"]
        normalized_headers = [_normalize_column_name(header) for header in headers]
        label_by_header = {
            normalized: header for normalized, header in zip(normalized_headers, headers)
        }
        prepared.append(
            {
                "sql_file": job["sql_file"],
                "query_name": job["query_name"],
                "normalized_headers": normalized_headers,
                "label_by_header": label_by_header,
                "column_index": column_index,
            }
        )
    return prepared


class ConsolidatedQueryCSVReader(io.IOBase):
    # Ce reader génère le CSV consolidé "à la volée".
    #
    # Idée clé :
    # - on n'écrit pas de fichier temporaire local,
    # - on produit les lignes en streaming,
    # - boto3 les lit progressivement via upload_fileobj(...).
    #
    # Avantage : faible empreinte mémoire + moins d'I/O disque.
    def __init__(self, connection, jobs, schema, batch_size=5000):
        self.connection = connection
        self.jobs = jobs
        self.schema = schema
        self.batch_size = batch_size
        self.job_index = 0            # index du contrôle actuellement en cours
        self.current_cursor = None    # curseur DB actif (une requête à la fois)
        self.buffer = bytearray()     # buffer binaire retourné à boto3
        self.header_written = False   # l'entête CSV ne doit être écrite qu'une fois
        self.text_buf = io.StringIO() # buffer texte intermédiaire pour csv.writer
        self.writer = csv.writer(self.text_buf, delimiter=";")

    def readable(self):
        # Permet à boto3/io de savoir que cet objet supporte la lecture.
        return True

    def _flush_text_buffer(self):
        # Convertit le texte CSV accumulé en bytes et l'ajoute au buffer binaire.
        # Ensuite on vide le buffer texte pour le réutiliser sans réallouer.
        self.buffer.extend(self.text_buf.getvalue().encode("utf-8"))
        self.text_buf.seek(0)
        self.text_buf.truncate(0)

    def _open_next_cursor(self):
        # Ouvre la requête suivante dans QUERY_JOBS.
        # On traite les contrôles séquentiellement (un seul curseur actif à la fois).
        while self.job_index < len(self.jobs):
            job = self.jobs[self.job_index]
            self.job_index += 1
            query = load_query(job["sql_file"], job["query_name"])
            sql_columns = _get_sql_columns(self.connection, query)
            cursor = self.connection.cursor(name=f"cursor_{abs(hash(job['query_name']))}")
            cursor.execute(query)
            self.current_cursor = (job, cursor, sql_columns)
            return True
        return False

    def _write_current_batch(self):
        # Produit un batch de lignes CSV pour le contrôle courant.
        # Si le contrôle est terminé, on ferme son curseur et on passe au suivant.
        if self.current_cursor is None and not self._open_next_cursor():
            return False

        job, cursor, sql_columns = self.current_cursor
        rows = cursor.fetchmany(self.batch_size)
        if not rows:
            cursor.close()
            self.current_cursor = None
            return self._write_current_batch()

        row_size = len(self.schema)
        for row in rows:
            # Chaque ligne du CSV final a la taille du schéma global.
            # Par défaut on met vide partout.
            out_row = [""] * row_size
            # Colonnes techniques communes
            out_row[0] = job["query_name"]

            source_values = {}
            # Mapping Option A: association par NOM de colonne SQL,
            # et non plus par position vis-a-vis des headers métier.
            max_len = min(len(row), len(sql_columns))
            for source_idx in range(max_len):
                source_values[sql_columns[source_idx]] = row[source_idx]

            ci = job["column_index"]

            # Contexte fixe
            for source_name, target_name in CONTEXT_COLUMN_ALIASES.items():
                if source_name in source_values:
                    out_row[ci[target_name]] = source_values[source_name]

            # Dates de première/dernière occurrence (si disponibles)
            for candidate in FIRST_OCCURRENCE_CANDIDATES:
                value = source_values.get(candidate)
                if value not in (None, ""):
                    out_row[ci["date_premiere_occurrence"]] = value
                    break
            for candidate in LAST_OCCURRENCE_CANDIDATES:
                value = source_values.get(candidate)
                if value not in (None, ""):
                    out_row[ci["date_derniere_occurrence"]] = value
                    break

            # Mesures (QuickSight)
            for candidate in COUNT_CANDIDATES:
                value = source_values.get(candidate)
                if value not in (None, ""):
                    out_row[ci["count_value"]] = value
                    break
            for candidate in AMOUNT_CANDIDATES:
                value = source_values.get(candidate)
                if value not in (None, ""):
                    out_row[ci["amount_value"]] = value
                    break
            for candidate in DIFF_CANDIDATES:
                value = source_values.get(candidate)
                if value not in (None, ""):
                    out_row[ci["diff_value"]] = value
                    break

            # Infos génériques: "Label: valeur"
            excluded = set(CONTEXT_COLUMN_ALIASES.keys())
            excluded.update(COUNT_CANDIDATES)
            excluded.update(AMOUNT_CANDIDATES)
            excluded.update(DIFF_CANDIDATES)

            info_values = []
            for source_name in sql_columns:
                if source_name in excluded:
                    continue
                value = source_values.get(source_name)
                if value in (None, ""):
                    continue
                label = job["label_by_header"].get(source_name, source_name)
                info_values.append(f"{label}: {value}")
                if len(info_values) == 6:
                    break

            for idx, info_value in enumerate(info_values, start=1):
                out_row[ci[f"info{idx}"]] = info_value
            self.writer.writerow(out_row)
        self._flush_text_buffer()
        return True

    def read(self, size=-1):
        # Méthode standard appelée par boto3 pour lire le flux.
        # size = nombre max de bytes attendus.
        if not self.header_written:
            # On écrit l'entête CSV au tout début.
            self.writer.writerow(self.schema)
            self._flush_text_buffer()
            self.header_written = True

        # On continue à produire des batches tant que le buffer est trop petit.
        while size == -1 or len(self.buffer) < size:
            if not self._write_current_batch():
                break

        if size == -1 or size >= len(self.buffer):
            # Retour total du buffer restant.
            result = bytes(self.buffer)
            self.buffer.clear()
            return result

        # Retour partiel si boto3 ne demande qu'un morceau.
        result = bytes(self.buffer[:size])
        del self.buffer[:size]
        return result

    def close(self):
        # Nettoyage explicite : fermer le curseur courant si nécessaire.
        if self.current_cursor is not None:
            _, cursor, _ = self.current_cursor
            cursor.close()
            self.current_cursor = None
        super().close()


def _export_consolidated_csv(connection, jobs, key, batch_size=5000):
    # Pipeline complet d'export consolidé :
    # 1) construire le schéma global,
    # 2) préparer le mapping colonnes,
    # 3) créer un reader streamé,
    # 4) uploader le flux directement vers S3/MinIO.
    schema = _build_consolidated_schema(jobs)
    prepared_jobs = _prepare_jobs(jobs, schema)
    reader = ConsolidatedQueryCSVReader(connection, prepared_jobs, schema, batch_size=batch_size)
    upload_reader_to_s3(f"{key}.csv", reader)
    reader.close()



# ================================================================
# RUN
# ================================================================


def run(connection):
    try:
        _export_consolidated_csv(
            connection,
            QUERY_JOBS,
            f"exports/{today}/global/controles_consolides",
        )
        
    except psycopg2.Error as e:
        print(f"[ERREUR DB] {e}")
    except Exception as e:
        print(f"[ERREUR] {e}")